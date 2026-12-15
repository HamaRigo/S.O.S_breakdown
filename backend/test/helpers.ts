import { runDurableObjectAlarm, runInDurableObject } from 'cloudflare:test';
import { env, exports } from 'cloudflare:workers';
import postgres from 'postgres';
import { afterAll, beforeEach, expect } from 'vitest';
import { signToken } from '../src/lib/auth';

export const bindings = env as unknown as import('../src/env').AppEnv;
export const sql = postgres(bindings.DATABASE_URL!, { max: 4 });
afterAll(() => sql.end());

export const zone = () => bindings.ZONE_INDEX.getByName('doha');
export const room = (id: string) => bindings.JOB_ROOM.getByName(id);
beforeEach(() => runInDurableObject(zone(), (_, ctx) => void ctx.storage.sql.exec('delete from providers')));

export const PICKUP = { lat: 25.2854, lng: 51.531 };
/** A point this many metres north of the pickup. */
export const north = (m: number) => ({ lat: PICKUP.lat + m / 111_195, lng: PICKUP.lng });

let counter = 0;
export type Person = { id: string; token: string };

export async function person(roles = ['client']): Promise<Person> {
  const phone = `+8${Date.now().toString().slice(-9)}${Math.floor(Math.random() * 1000)}${counter++}`;
  const [u] = await sql`insert into users (phone, roles) values (${phone}, ${roles}) returning id`;
  return { id: u!.id, token: await signToken(u!.id, bindings.JWT_SECRET) };
}

export async function call(method: string, path: string, who: Person, payload?: unknown) {
  const res = await exports.default.fetch(`https://api.test${path}`, {
    method,
    headers: { Authorization: `Bearer ${who.token}` },
    body: payload === undefined ? undefined : JSON.stringify(payload),
  });
  return { status: res.status, json: await res.json<any>() };
}

export async function driver(metres: number, { services = ['tow', 'battery'], truckType = 'flatbed' } = {}) {
  const p = await person(['client', 'provider']);
  await sql`insert into providers (user_id, services, truck_type, truck_plate, verified)
    values (${p.id}, ${services}, ${truckType}, '1', true)`;
  const res = await call('POST', '/v1/providers/me/online', p, { online: true, ...north(metres) });
  expect(res.status).toBe(200);
  return p;
}

export async function request(client: Person, extra: Record<string, unknown> = {}) {
  const [v] = await sql`insert into vehicles (client_id, make, model, colour, plate)
    values (${client.id}, 'a', 'b', 'c', 'd') returning id`;
  const res = await call('POST', '/v1/jobs', client, {
    service: 'battery', vehicleId: v!.id, pickup: PICKUP, ...extra,
  });
  return res;
}

export async function newJob(extra: Record<string, unknown> = {}, as?: Person) {
  const client = as ?? (await person());
  const res = await request(client, extra);
  expect(res.status).toBe(201);
  return { client, id: res.json.job.id as string, status: res.json.job.status as string };
}

export const act = (who: Person, id: string, action: string, more: object = {}) =>
  call('POST', `/v1/jobs/${id}/actions`, who, { action, ...more });

export const dbJob = async (id: string) => (await sql`select status, provider_id from jobs where id = ${id}`)[0]!;
export const offered = async (id: string) =>
  (await sql`select provider_id from job_offers where job_id = ${id} and response is null`)
    .map((r) => r.provider_id as string).sort();

/** Makes one kind of timer due now, then runs the alarm. */
export async function elapse(id: string, kind: string) {
  await runInDurableObject(room(id), async (_, ctx) => {
    ctx.storage.sql.exec('update timers set due_at = 0 where kind = ?', kind);
    await ctx.storage.setAlarm(Date.now() + 60_000);
  });
  await runDurableObjectAlarm(room(id));
}
