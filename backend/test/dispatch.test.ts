import { runDurableObjectAlarm, runInDurableObject } from 'cloudflare:test';
import { env, exports } from 'cloudflare:workers';
import postgres from 'postgres';
import { afterAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { signToken } from '../src/lib/auth';

const bindings = env as unknown as import('../src/env').AppEnv;
const sql = postgres(bindings.DATABASE_URL!, { max: 4 });
afterAll(() => sql.end());

const zone = () => bindings.ZONE_INDEX.getByName('doha');
const room = (id: string) => bindings.JOB_ROOM.getByName(id);
beforeEach(() => runInDurableObject(zone(), (_, ctx) => void ctx.storage.sql.exec('delete from providers')));

const PICKUP = { lat: 25.2854, lng: 51.531 };
/** A point this many metres north of the pickup. */
const north = (m: number) => ({ lat: PICKUP.lat + m / 111_195, lng: PICKUP.lng });

let counter = 0;
type Person = { id: string; token: string };

async function person(roles = ['client']): Promise<Person> {
  const phone = `+8${Date.now().toString().slice(-9)}${Math.floor(Math.random() * 1000)}${counter++}`;
  const [u] = await sql`insert into users (phone, roles) values (${phone}, ${roles}) returning id`;
  return { id: u!.id, token: await signToken(u!.id, bindings.JWT_SECRET) };
}

async function call(method: string, path: string, who: Person, payload?: unknown) {
  const res = await exports.default.fetch(`https://api.test${path}`, {
    method,
    headers: { Authorization: `Bearer ${who.token}` },
    body: payload === undefined ? undefined : JSON.stringify(payload),
  });
  return { status: res.status, json: await res.json<any>() };
}

async function driver(metres: number, { services = ['tow', 'battery'], truckType = 'flatbed' } = {}) {
  const p = await person(['client', 'provider']);
  await sql`insert into providers (user_id, services, truck_type, truck_plate, verified)
    values (${p.id}, ${services}, ${truckType}, '1', true)`;
  const res = await call('POST', '/v1/providers/me/online', p, { online: true, ...north(metres) });
  expect(res.status).toBe(200);
  return p;
}

async function request(client: Person, extra: Record<string, unknown> = {}) {
  const [v] = await sql`insert into vehicles (client_id, make, model, colour, plate)
    values (${client.id}, 'a', 'b', 'c', 'd') returning id`;
  const res = await call('POST', '/v1/jobs', client, {
    service: 'battery', vehicleId: v!.id, pickup: PICKUP, ...extra,
  });
  return res;
}

async function newJob(extra: Record<string, unknown> = {}) {
  const client = await person();
  const res = await request(client, extra);
  expect(res.status).toBe(201);
  return { client, id: res.json.job.id as string, status: res.json.job.status as string };
}

const act = (who: Person, id: string, action: string, more: object = {}) =>
  call('POST', `/v1/jobs/${id}/actions`, who, { action, ...more });

const dbJob = async (id: string) => (await sql`select status, provider_id from jobs where id = ${id}`)[0]!;
const offered = async (id: string) =>
  (await sql`select provider_id from job_offers where job_id = ${id} and response is null`)
    .map((r) => r.provider_id as string).sort();

/** Makes one kind of timer due now, then runs the alarm. */
async function elapse(id: string, kind: string) {
  await runInDurableObject(room(id), async (_, ctx) => {
    ctx.storage.sql.exec('update timers set due_at = 0 where kind = ?', kind);
    await ctx.storage.setAlarm(Date.now() + 60_000);
  });
  await runDurableObjectAlarm(room(id));
}

describe('offers', () => {
  it('goes to the nearest, then the next after a timeout or a decline', async () => {
    const [far, near, mid] = [await driver(3000), await driver(500), await driver(1500)];
    const job = await newJob();
    expect(job.status).toBe('offered');
    expect(await offered(job.id)).toEqual([near.id]);

    await elapse(job.id, 'offer');
    expect(await offered(job.id)).toEqual([mid.id]);
    expect((await act(near, job.id, 'accept')).json.error).toBe('JOB_TAKEN');

    await act(mid, job.id, 'decline');
    expect(await offered(job.id)).toEqual([far.id]);
    const [first] = await sql`select response from job_offers where provider_id = ${near.id}`;
    expect(first!.response).toBe('expired');
  });

  it('skips providers who are too far, unable or stale, and widens the radius', async () => {
    await driver(500, { services: ['fuel'] });
    await driver(30_000);
    const stale = await driver(600);
    await runInDurableObject(zone(), (_, ctx) => void ctx.storage.sql.exec(
      'update providers set seen_at = ? where id = ?', Date.now() - 151_000, stale.id));
    const outer = await driver(12_000);
    const job = await newJob();
    expect(await offered(job.id)).toEqual([outer.id]);
  });

  it('sends a tow that needs a flatbed only to a flatbed', async () => {
    await driver(500, { truckType: 'wheel_lift' });
    const flatbed = await driver(2000);
    const job = await newJob({ service: 'tow', dropoff: north(9000), needsFlatbed: true });
    expect(await offered(job.id)).toEqual([flatbed.id]);
  });

  it('offers an SOS job to three at once', async () => {
    const all = [await driver(100), await driver(200), await driver(300), await driver(400)];
    const job = await newJob({ sos: true });
    expect(await offered(job.id)).toEqual(all.slice(0, 3).map((d) => d.id).sort());
  });

  it('keeps searching, then finds a provider who comes online', async () => {
    const job = await newJob();
    expect(job.status).toBe('searching');
    const late = await driver(500);
    await elapse(job.id, 'dispatch');
    expect(await offered(job.id)).toEqual([late.id]);
  });

  it('retries a search that failed', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {});
    const job = await newJob();
    const d = await driver(500);
    await runInDurableObject(zone(), (_, ctx) =>
      void ctx.storage.sql.exec("update providers set services = 'broken'"));
    await elapse(job.id, 'dispatch');
    expect(await offered(job.id)).toEqual([]);
    expect(error).toHaveBeenCalled();
    error.mockRestore();

    await runInDurableObject(zone(), (_, ctx) =>
      void ctx.storage.sql.exec(`update providers set services = '["battery"]'`));
    await elapse(job.id, 'dispatch');
    expect(await offered(job.id)).toEqual([d.id]);
  });

  it('gives up after the time limit', async () => {
    const d = await driver(500);
    const job = await newJob();
    await elapse(job.id, 'deadline');
    expect((await dbJob(job.id)).status).toBe('no_provider_found');
    expect((await act(d, job.id, 'accept')).status).toBe(409);
  });
});

describe('accepting', () => {
  it('lets exactly one of two simultaneous accepts win', async () => {
    const [a, b] = [await driver(100), await driver(200)];
    const job = await newJob({ sos: true });
    const results = await Promise.all([act(a, job.id, 'accept'), act(b, job.id, 'accept')]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
    const winner = results[0]!.status === 200 ? a : b;
    expect(await dbJob(job.id)).toEqual({ status: 'on_the_way', provider_id: winner.id });

    // The loser is free for the next job.
    const loser = winner === a ? b : a;
    const next = await newJob();
    expect(await offered(next.id)).toEqual([loser.id]);
  });

  it('gives a provider only one of two jobs accepted at once', async () => {
    const d = await driver(100);
    const [first, second] = [await newJob(), await newJob()];
    const results = await Promise.all([act(d, first.id, 'accept'), act(d, second.id, 'accept')]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
    const jobs = [await dbJob(first.id), await dbJob(second.id)];
    expect(jobs.filter((j) => j.provider_id === d.id)).toHaveLength(1);
  });

  it('survives a double tap without losing the claim', async () => {
    const d = await driver(100);
    const job = await newJob();
    const results = await Promise.all([act(d, job.id, 'accept'), act(d, job.id, 'accept')]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    expect(await zone().claim(d.id, crypto.randomUUID())).toBe(false);
    const off = await call('POST', '/v1/providers/me/online', d, { online: false });
    expect(off.json.error).toBe('ON_A_JOB');
  });
});

describe('a job from start to finish', () => {
  it('runs a tow, checking the arrival distance, then frees the provider', async () => {
    const d = await driver(1000);
    const job = await newJob({ service: 'tow', dropoff: north(9000) });
    await act(d, job.id, 'accept');
    expect((await act(d, job.id, 'arrived')).json.error).toBe('TOO_FAR');

    await call('POST', '/v1/providers/me/location', d, [north(50)]);
    expect((await act(d, job.id, 'arrived')).status).toBe(200);
    expect((await act(d, job.id, 'arrived')).status).toBe(200);
    await act(d, job.id, 'start');
    expect((await act(d, job.id, 'complete', { finalPrice: 1 })).status).toBe(409);
    await act(d, job.id, 'loaded');
    expect((await act(job.client, job.id, 'cancel')).status).toBe(409);
    expect((await act(d, job.id, 'complete', { finalPrice: 15000 })).status).toBe(200);
    expect((await dbJob(job.id)).status).toBe('completed');

    expect(await offered((await newJob()).id)).toEqual([d.id]);
  });

  it('searches again when the provider cancels', async () => {
    const [a, b] = [await driver(100), await driver(200)];
    const job = await newJob();
    await act(a, job.id, 'accept');
    const res = await act(a, job.id, 'cancel', { reason: 'flat tyre' });
    expect(res.json.job).toMatchObject({ status: 'offered', providerId: null });
    expect(await offered(job.id)).toEqual([b.id]);
    const events = await sql`select type from job_events where job_id = ${job.id} order by seq`;
    expect(events.map((e) => e.type)).toContain('cancelled_by_provider');
  });

  it('lets only the people on the job see it or act on it', async () => {
    const d = await driver(100);
    const stranger = await driver(5000);
    const job = await newJob();
    expect((await call('GET', `/v1/jobs/${job.id}`, stranger)).status).toBe(404);
    expect(job.status).toBe('offered');
    const asOffered = await call('GET', `/v1/jobs/${job.id}`, d);
    expect(asOffered).toMatchObject({ status: 200, json: { other: null } });
    expect(asOffered.json.job.vehicle).not.toHaveProperty('plate');
    expect(await act(d, job.id, 'accept')).toMatchObject({ status: 200 });
    expect((await act(stranger, job.id, 'cancel')).status).toBe(403);
    expect((await call('GET', `/v1/jobs/${job.id}`, job.client)).json.other.truckPlate).toBe('1');
  });

  it('tells each app which job to show', async () => {
    const d = await driver(100);
    const current = () => call('GET', '/v1/providers/me/current', d);
    expect((await current()).json).toEqual({ jobId: null, online: true });
    const job = await newJob();
    expect((await current()).json.jobId).toBe(job.id);
    expect((await call('GET', '/v1/jobs/current', job.client)).json.jobId).toBe(job.id);
    await act(d, job.id, 'accept');
    expect((await current()).json.jobId).toBe(job.id);
    await act(job.client, job.id, 'cancel');
    expect((await current()).json.jobId).toBeNull();
    expect((await call('GET', '/v1/jobs/current', job.client)).json.jobId).toBeNull();
  });

  it('allows a client one open job at a time', async () => {
    const job = await newJob();
    expect((await request(job.client)).json.error).toBe('JOB_ALREADY_OPEN');
    await act(job.client, job.id, 'cancel');
    expect((await request(job.client)).status).toBe(201);
  });
});
