import { runDurableObjectAlarm, runInDurableObject } from 'cloudflare:test';
import { env, exports } from 'cloudflare:workers';
import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  act, bindings, call, driver, elapse, newJob, north, person, type Person, room, sql,
} from './helpers';

async function connect(who: Person, jobId: string) {
  const res = await exports.default.fetch(`https://api.test/v1/jobs/${jobId}/socket`, {
    headers: { Authorization: `Bearer ${who.token}`, Upgrade: 'websocket' },
  });
  const messages: any[] = [];
  let closed = false;
  const ws = res.webSocket;
  if (ws) {
    ws.addEventListener('message', (e) => messages.push(JSON.parse(e.data as string)));
    ws.addEventListener('close', () => (closed = true));
    ws.accept();
  }
  const got = (match: object) =>
    vi.waitFor(() => expect(messages).toContainEqual(expect.objectContaining(match)));
  return { status: res.status, messages, got, closed: () => closed };
}

const position = (who: Person, metres: number, more: object = {}) =>
  call('POST', '/v1/providers/me/location', who, [{ ...north(metres), ...more }]);

afterEach(() => vi.restoreAllMocks());

describe('the job socket', () => {
  it('sends status changes and the provider position to the client', async () => {
    const d = await driver(900);
    const job = await newJob();
    const client = await connect(job.client, job.id);
    await client.got({ t: 'status', s: 'offered' });

    await act(d, job.id, 'accept');
    await client.got({ t: 'status', s: 'on_the_way' });

    await position(d, 100, { h: 180, v: 12, ts: 123 });
    await client.got({ t: 'pos', ...north(100), h: 180, v: 12, ts: 123 });

    await act(d, job.id, 'arrived');
    await act(d, job.id, 'start');
    await act(d, job.id, 'complete', { finalPrice: 500 });
    await client.got({ t: 'status', s: 'completed' });
    await vi.waitFor(() => expect(client.closed()).toBe(true));
  });

  it('brings a new connection up to date', async () => {
    const d = await driver(900);
    const job = await newJob();
    await act(d, job.id, 'accept');
    const client = await connect(job.client, job.id);
    await client.got({ t: 'status', s: 'on_the_way' });
    await client.got({ t: 'pos', ...north(900) });
  });

  it('is only for the client and the assigned provider', async () => {
    const d = await driver(100);
    const job = await newJob();
    expect((await connect(await person(), job.id)).status).toBe(404);
    // An offer is not yet a place on the job.
    expect((await connect(d, job.id)).status).toBe(404);
    await act(d, job.id, 'accept');
    expect((await connect(d, job.id)).status).toBe(101);
    expect((await call('GET', `/v1/jobs/${job.id}/socket`, job.client)).status).toBe(426);
  });

  it('cuts off a provider who cancels', async () => {
    const [a, b] = [await driver(100), await driver(200)];
    const job = await newJob();
    await act(a, job.id, 'accept');
    const [client, gone] = [await connect(job.client, job.id), await connect(a, job.id)];
    await act(a, job.id, 'cancel');
    await client.got({ t: 'status', s: 'offered' });
    await vi.waitFor(() => expect(gone.closed()).toBe(true));
    await act(b, job.id, 'accept');
    const seen = gone.messages.length;
    await position(a, 50);
    await client.got({ t: 'status', s: 'on_the_way' });
    expect(gone.messages).toHaveLength(seen);
    expect(client.messages.filter((m) => m.t === 'pos' && m.lat === north(50).lat)).toEqual([]);
  });
});

describe('arrival time', () => {
  it('is recalculated on its timer while the provider is on the way', async () => {
    const d = await driver(2000);
    const job = await newJob();
    let seconds = 400;
    const google = vi.spyOn(globalThis, 'fetch').mockImplementation(
      async () => Response.json([{ condition: 'ROUTE_EXISTS', duration: `${seconds}s` }]));
    await runInDurableObject(room(job.id), (instance) =>
      void ((instance as any).env.GOOGLE_ROUTES_API_KEY = 'test-key'));
    try {
      await act(d, job.id, 'accept');
      const client = await connect(job.client, job.id);
      await runDurableObjectAlarm(room(job.id));
      await vi.waitFor(() => expect(client.messages.some((m) => m.t === 'eta')).toBe(true));

      seconds = 300;
      await elapse(job.id, 'eta');
      await client.got({ t: 'eta', sec: 300 });

      await act(d, job.id, 'cancel');
      const calls = google.mock.calls.length;
      await elapse(job.id, 'eta');
      expect(google.mock.calls.length).toBe(calls);
    } finally {
      await runInDurableObject(room(job.id), (instance) =>
        void delete (instance as any).env.GOOGLE_ROUTES_API_KEY);
    }
  });
});

describe('push messages', () => {
  /** Stands in for Google, and records what would have gone to each phone. */
  function firebase(status: (token: string) => number = () => 200) {
    const sent: any[] = [];
    vi.spyOn(globalThis, 'fetch').mockImplementation(async (url, init) => {
      if (String(url).includes('oauth2')) {
        return Response.json({ access_token: 'access', expires_in: 3600 });
      }
      const { message } = JSON.parse(init!.body as string);
      sent.push(message);
      return new Response('{}', { status: status(message.token) });
    });
    return sent;
  }

  async function phone(who: Person, app: 'client' | 'provider') {
    const token = crypto.randomUUID();
    await call('POST', '/v1/me/devices', who, { app, platform: 'android', fcmToken: token });
    return token;
  }

  it('sends the offer as data, and status changes as notifications', async () => {
    expect(bindings.FCM_SERVICE_ACCOUNT_JSON).toBeTruthy();
    const sent = firebase();
    const d = await driver(100);
    const driverPhone = await phone(d, 'provider');
    const client = await person();
    const clientPhone = await phone(client, 'client');
    const job = await newJob({}, client);
    const to = (token: string) => sent.filter((m) => m.token === token);

    await vi.waitFor(() => expect(to(driverPhone)).toHaveLength(1));
    const [offer] = to(driverPhone);
    expect(offer.data).toMatchObject({ type: 'job_offer', jobId: job.id });
    expect(offer.notification).toBeUndefined();
    expect(offer.apns.payload.aps['interruption-level']).toBe('time-sensitive');

    await act(d, job.id, 'accept');
    await vi.waitFor(() => expect(to(clientPhone)).toHaveLength(1));
    expect(to(clientPhone)[0].notification.title).toBe('المساعدة في الطريق');

    await sql`update users set lang = 'en' where id = ${d.id}`;
    await act(client, job.id, 'cancel');
    await vi.waitFor(() => expect(to(driverPhone)).toHaveLength(2));
    expect(to(driverPhone)[1].notification.title).toBe('Job cancelled');
  });

  it('tells the others an offer has closed, and forgets phones that are gone', async () => {
    const [a, b] = [await driver(100), await driver(200)];
    const loser = await phone(b, 'provider');
    const old = await phone(b, 'provider');
    const sent = firebase((token) => (token === old ? 404 : 200));
    const job = await newJob({ sos: true });
    await vi.waitFor(() => expect(sent.filter((m) => m.token === old)).toHaveLength(1));
    await vi.waitFor(async () =>
      expect(await sql`select 1 from devices where fcm_token = ${old}`).toHaveLength(0));

    await act(a, job.id, 'accept');
    await vi.waitFor(() =>
      expect(sent.filter((m) => m.token === loser).map((m) => m.data.type))
        .toEqual(['job_offer', 'offer_closed']));
  });
});
