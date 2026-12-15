import { describe, expect, it } from 'vitest';
import { act, call, driver, newJob, north, type Person, sql } from './helpers';

async function completed(d: Person, client?: Person) {
  const job = await newJob({}, client);
  await act(d, job.id, 'accept');
  await call('POST', '/v1/providers/me/location', d, [north(20)]);
  await act(d, job.id, 'arrived');
  await act(d, job.id, 'start');
  await act(d, job.id, 'complete', { finalPrice: 15000 });
  return job;
}

const pay = (who: Person, id: string, amount: number) =>
  call('POST', `/v1/jobs/${id}/payment`, who, { amount });
const rate = (who: Person, id: string, stars: number) =>
  call('POST', `/v1/jobs/${id}/rating`, who, { stars });
const view = async (who: Person, id: string) => (await call('GET', `/v1/jobs/${id}`, who)).json;
const current = async (who: Person) =>
  (await call('GET', '/v1/providers/me/current', who)).json.jobId;

describe('cash payment', () => {
  it('is confirmed once, by the assigned provider, after completion', async () => {
    const d = await driver(100);
    const open = await newJob();
    await act(d, open.id, 'accept');
    expect((await pay(d, open.id, 1)).json.error).toBe('NOT_COMPLETED');
    await act(open.client, open.id, 'cancel');

    const job = await completed(d);
    expect(await current(d)).toBe(job.id);
    expect((await view(job.client, job.id)).job.paid).toBe(false);
    expect((await pay(job.client, job.id, 15000)).status).toBe(403);
    expect((await pay(await driver(9000), job.id, 15000)).status).toBe(404);

    expect((await pay(d, job.id, 15000)).status).toBe(200);
    expect((await pay(d, job.id, 15000)).status).toBe(200);
    expect((await pay(d, job.id, 100)).json.error).toBe('ALREADY_PAID');
    expect((await view(job.client, job.id)).job.paid).toBe(true);
    expect(await current(d)).toBeNull();
  });

  it('shows a new offer ahead of an unpaid job', async () => {
    const d = await driver(100);
    await completed(d);
    const next = await newJob();
    expect(await current(d)).toBe(next.id);
  });
});

describe('ratings', () => {
  it('lets each side rate the other once, and averages the provider', async () => {
    const d = await driver(100);
    const first = await completed(d);
    await pay(d, first.id, 15000);

    expect((await rate(first.client, first.id, 5)).status).toBe(200);
    expect((await rate(first.client, first.id, 5)).status).toBe(200);
    expect((await rate(first.client, first.id, 1)).json.error).toBe('ALREADY_RATED');
    // The provider's rating of a client must not count towards the provider.
    expect((await rate(d, first.id, 1)).status).toBe(200);
    expect((await view(first.client, first.id)).job.myStars).toBe(5);
    expect((await view(d, first.id)).job.myStars).toBe(1);

    const second = await completed(d);
    await rate(second.client, second.id, 4);
    const [p] = await sql`select rating::float as rating from providers where user_id = ${d.id}`;
    expect(p!.rating).toBe(4.5);
    expect((await view(second.client, second.id)).other.rating).toBe(4.5);
  });

  it('refuses strangers, unfinished jobs and impossible stars', async () => {
    const d = await driver(100);
    const job = await newJob();
    expect((await rate(job.client, job.id, 5)).json.error).toBe('NOT_COMPLETED');
    await act(job.client, job.id, 'cancel');
    const done = await completed(d);
    expect((await rate(job.client, done.id, 5)).status).toBe(404);
    expect((await rate(done.client, done.id, 6)).status).toBe(400);
  });
});

describe('history', () => {
  it('pages through only your own jobs, newest first', async () => {
    const d = await driver(100);
    const first = await completed(d);
    await pay(d, first.id, 15000);
    await rate(first.client, first.id, 3);
    const second = await newJob({}, first.client);

    const list = async (who: Person, query = '') =>
      (await call('GET', `/v1/me/jobs${query}`, who)).json;
    const page = await list(first.client, '?limit=1');
    expect(page.items.map((j: any) => j.id)).toEqual([second.id]);
    expect(page.nextOffset).toBe(1);
    const rest = await list(first.client, '?limit=1&offset=1');
    expect(rest.items).toMatchObject([
      { id: first.id, status: 'completed', finalPrice: 15000, myStars: 3 },
    ]);
    expect(rest.nextOffset).toBeNull();
    expect((await list(d)).items).toEqual([]);
  });
});
