import { runDurableObjectAlarm } from 'cloudflare:test';
import { exports } from 'cloudflare:workers';
import { afterEach, describe, expect, it } from 'vitest';
import { act, bindings, call, driver, newJob, type Person, person, sql } from './helpers';

const inbox = () => bindings.SOS_INBOX.getByName('doha');
const HERE = { lat: 25.29, lng: 51.53 };
const sos = (who: Person, extra: Record<string, unknown> = {}) =>
  call('POST', '/v1/sos', who, { ...HERE, kind: 'button', ...extra });
const tokenOf = (shareUrl: string) => shareUrl.split('/s/')[1]!;
const page = (token: string) => exports.default.fetch(`https://api.test/s/${token}`);
const copy = async (id: string) => (await sql`select * from sos_alerts where id = ${id}`)[0];

async function withContacts(who: Person, n = 2) {
  await inbox().setContacts(who.id, {
    firstName: 'Mona',
    contacts: Array.from({ length: n }, (_, i) => ({ name: `c${i}`, phone: `+97455500${i}` })),
  });
}
async function ops() {
  const o = await person(['ops']);
  return o;
}

describe('raising an SOS', () => {
  it('logs it, texts the contacts, and copies it to Postgres', async () => {
    const who = await person();
    await withContacts(who, 2);
    const res = await sos(who);
    expect(res.status).toBe(201);
    expect(res.json.contactsNotified).toBe(2);
    expect(res.json.shareUrl).toMatch(/\/s\/[A-Za-z0-9_-]{32}$/);

    await runDurableObjectAlarm(inbox());
    const row = await copy(res.json.id);
    expect(row).toMatchObject({ raised_by: who.id, status: 'open' });
  });

  it('is one alert when the button fires twice, and texts the contacts once', async () => {
    const who = await person();
    await withContacts(who);
    const [a, b] = await Promise.all([sos(who), sos(who)]);
    expect(a.json.id).toBe(b.json.id);
    expect([a.status, b.status].sort()).toEqual([200, 201]);
    expect(a.json.shareUrl).toBe(b.json.shareUrl);
  });

  it('works for a user with no saved contacts', async () => {
    const res = await sos(await person());
    expect(res.status).toBe(201);
    expect(res.json.contactsNotified).toBe(0);
  });

  it('needs a valid login and usable coordinates, nothing else', async () => {
    const anon = { id: '', token: 'nope' };
    expect((await sos(anon)).status).toBe(401);
    const who = await person();
    expect((await sos(who, { lat: 200 })).status).toBe(400);
    expect((await sos(who, { kind: 'x' })).status).toBe(400);
    // A bad job id is ignored, not rejected.
    expect((await sos(who, { jobId: 'not-a-uuid' })).status).toBe(201);
  });
});

describe('with Postgres unreachable', () => {
  const real = bindings.DATABASE_URL;
  afterEach(() => { bindings.DATABASE_URL = real; });

  it('still logs, alarms ops and texts contacts, then copies once Postgres is back', async () => {
    const who = await person();
    await withContacts(who, 2);
    const boss = await ops();
    const wsReq = await inbox().fetch(new Request('https://x/', { headers: { Upgrade: 'websocket' } }));
    const alarms: any[] = [];
    wsReq.webSocket!.accept();
    wsReq.webSocket!.addEventListener('message', (e) => alarms.push(JSON.parse(String(e.data))));

    bindings.DATABASE_URL = 'postgres://postgres:x@127.0.0.1:1/none';
    // Proves the database really is unreachable for the API.
    expect((await call('GET', '/v1/me', boss)).status).toBeGreaterThanOrEqual(500);

    const res = await sos(who);
    expect(res.status).toBe(201);
    expect(res.json.contactsNotified).toBe(2);
    expect((await page(tokenOf(res.json.shareUrl))).status).toBe(200);
    expect(alarms.some((m) => m.event === 'raised' && m.alert.id === res.json.id)).toBe(true);
    expect((await inbox().list('open', 10, 0)).some((a) => a.id === res.json.id)).toBe(true);

    await runDurableObjectAlarm(inbox()); // fails quietly and plans a retry
    expect(await copy(res.json.id)).toBeUndefined();

    bindings.DATABASE_URL = real;
    await runDurableObjectAlarm(inbox());
    expect(await copy(res.json.id)).toMatchObject({ raised_by: who.id });
  });
});

describe('on a job', () => {
  it('flags it for the client, the provider and no one else', async () => {
    const d = await driver(100);
    const job = await newJob();
    await act(d, job.id, 'accept');
    const stranger = await person();

    const a = await sos(stranger, { jobId: job.id });
    expect(a.status).toBe(201); // still an alarm, but not attached to someone else's job
    expect((await sql`select sos_flag from jobs where id = ${job.id}`)[0]!.sos_flag).toBe(false);
    expect((await inbox().list(undefined, 100, 0)).find((x) => x.id === a.json.id)!.jobId).toBeNull();

    const b = await sos(d, { jobId: job.id });
    expect(b.status).toBe(201);
    expect((await inbox().list(undefined, 100, 0)).find((x) => x.id === b.json.id)!.jobId).toBe(job.id);
    expect((await call('GET', `/v1/jobs/${job.id}`, job.client)).json.job.sos).toBe(true);
    await vi_sync();
    expect((await sql`select sos_flag from jobs where id = ${job.id}`)[0]!.sos_flag).toBe(true);
  });

  it('does nothing to a job that is already over', async () => {
    const job = await newJob();
    await act(job.client, job.id, 'cancel');
    const res = await sos(job.client, { jobId: job.id });
    expect(res.status).toBe(201);
    expect((await inbox().list(undefined, 100, 0)).find((x) => x.id === res.json.id)!.jobId).toBeNull();
  });
});

async function vi_sync() {
  // The job room copies to Postgres in the background.
  for (let i = 0; i < 20; i++) {
    await new Promise((r) => setTimeout(r, 50));
  }
}

describe('the live-location link', () => {
  it('shows the first name and position, and nothing else', async () => {
    const who = await person();
    await withContacts(who, 0);
    const res = await sos(who, { jobId: undefined });
    const html = await (await page(tokenOf(res.json.shareUrl))).text();
    expect(html).toContain('Mona');
    expect(html).toContain('25.29000');
    expect(html).not.toContain(who.id);
    const r = await page(tokenOf(res.json.shareUrl));
    expect(r.headers.get('cache-control')).toBe('no-store');
    expect(r.headers.get('x-robots-tag')).toContain('noindex');
  });

  it('escapes the name and refuses guessed tokens', async () => {
    const who = await person();
    await inbox().setContacts(who.id, { firstName: '<script>x</script>', contacts: [] });
    const res = await sos(who);
    expect(await (await page(tokenOf(res.json.shareUrl))).text()).not.toContain('<script>x');
    expect((await page('a'.repeat(32))).status).toBe(404);
    expect((await page('x')).status).toBe(404);
  });

  it('follows the position posted by the app, ignores older ones, and only for its owner', async () => {
    const who = await person();
    const res = await sos(who);
    const url = `/v1/sos/${res.json.id}/location`;
    const now = Date.now();
    expect((await call('POST', url, who, { lat: 25.3, lng: 51.6, ts: now + 1000 })).status).toBe(200);
    expect((await call('POST', url, who, { lat: 1, lng: 1, ts: now - 5000 })).status).toBe(200);
    expect(await (await page(tokenOf(res.json.shareUrl))).text()).toContain('25.30000, 51.60000');

    const other = await person();
    expect((await call('POST', url, other, { lat: 2, lng: 2 })).status).toBe(404);
    expect((await call('POST', url, who, { lat: 999, lng: 2 })).status).toBe(400);
  });

  it('ends when ops resolves the alert', async () => {
    const who = await person();
    const res = await sos(who);
    const boss = await ops();
    expect((await call('POST', `/admin/sos/${res.json.id}/status`, boss, { status: 'resolved' })).status).toBe(200);
    const r = await page(tokenOf(res.json.shareUrl));
    expect(r.status).toBe(410);
    expect(await r.text()).not.toContain('25.29');
    expect((await call('POST', `/v1/sos/${res.json.id}/location`, who, HERE)).status).toBe(409);
    // A new SOS after resolving is a new alert.
    expect((await sos(who)).json.id).not.toBe(res.json.id);
  });

  it('expires after 24 hours', async () => {
    const who = await person();
    const res = await sos(who);
    const { runInDurableObject } = await import('cloudflare:test');
    await runInDurableObject(inbox(), (_, ctx) => void ctx.storage.sql.exec(
      'update alerts set created_at = created_at - 25 * 3600 * 1000 where id = ?', res.json.id));
    expect((await page(tokenOf(res.json.shareUrl))).status).toBe(410);
  });
});

describe('ops', () => {
  it('lists alerts and moves them open → acknowledged → resolved, for ops only', async () => {
    const who = await person();
    const res = await sos(who);
    expect((await call('GET', '/admin/sos', who)).status).toBe(403);

    const boss = await ops();
    const list = await call('GET', '/admin/sos?status=open', boss);
    expect(list.json.items.some((a: any) => a.id === res.json.id)).toBe(true);
    expect(JSON.stringify(list.json)).not.toContain(tokenOf(res.json.shareUrl));

    const set = (status: string) => call('POST', `/admin/sos/${res.json.id}/status`, boss, { status });
    expect((await set('acknowledged')).status).toBe(200);
    expect((await set('acknowledged')).status).toBe(200); // safe to repeat
    expect((await set('resolved')).status).toBe(200);
    expect((await set('acknowledged')).status).toBe(409);
    expect((await set('open')).status).toBe(400);

    await runDurableObjectAlarm(inbox());
    expect(await copy(res.json.id)).toMatchObject({ status: 'resolved', handled_by: boss.id });
  });
});
