import { Hono } from 'hono';
import type { AppContext } from '../env';
import { requireRole, requireUser } from '../lib/auth';
import { zoneIndex } from '../lib/city';
import { balance } from '../lib/commission';
import { body, coordinate, invalid, oneOf, page, paged, text } from '../lib/input';

export const SERVICES = ['tow', 'battery', 'flat_tyre', 'fuel', 'lockout', 'mechanic'] as const;
export const TRUCK_TYPES = ['flatbed', 'wheel_lift', 'service_van'] as const;

export const providers = new Hono<AppContext>();
providers.use(requireUser);

providers.get('/me', async (c) => {
  const [row] = await c.var.sql`
    select services, truck_type as "truckType", truck_plate as "truckPlate", verified, suspended
    from providers where user_id = ${c.var.user.id}`;
  return c.json({ provider: row ?? null });
});

/**
 * What the provider app should show: the job in hand, else an open offer, else a job from
 * the last day whose cash is not confirmed. Polled until the app receives push.
 */
providers.get('/me/current', async (c) => {
  const { sql, user } = c.var;
  const [row] = await sql<{ id: string }[]>`
    select id from (
      select id, 1 as priority from jobs where provider_id = ${user.id}
        and status in ('on_the_way', 'arrived', 'in_service', 'in_transit')
      union all
      select j.id, 2 from job_offers o join jobs j on j.id = o.job_id
      where o.provider_id = ${user.id} and o.response is null and j.status = 'offered'
        and o.sent_at > now() - interval '20 seconds'
      union all
      select id, 3 from jobs j where provider_id = ${user.id} and status = 'completed'
        and completed_at > now() - interval '1 day'
        and not exists (select 1 from payments where job_id = j.id)
    ) as found order by priority limit 1`;
  return c.json({ jobId: row?.id ?? null, online: await zoneIndex(c.env).isOnline(user.id) });
});

/** Applies to be a provider, or changes the application. Changes need approval again. */
providers.put('/me', async (c) => {
  const input = await body(c);
  const name = text(input.name, 'name');
  if (!Array.isArray(input.services) || input.services.length === 0) invalid('services');
  const services = [...new Set(input.services.map((s) => oneOf(s, SERVICES, 'services')))].sort();
  const truckType = oneOf(input.truckType, TRUCK_TYPES, 'truckType');
  const truckPlate = text(input.truckPlate, 'truckPlate', 20);
  const { sql, user } = c.var;

  const row = await sql.begin(async (tx) => {
    await tx`
      update users set name = ${name},
        roles = case when 'provider' = any(roles) then roles else array_append(roles, 'provider') end
      where id = ${user.id}`;
    const [saved] = await tx`
      insert into providers as p (user_id, services, truck_type, truck_plate)
      values (${user.id}, ${services}, ${truckType}, ${truckPlate})
      on conflict (user_id) do update set
        services = excluded.services, truck_type = excluded.truck_type,
        truck_plate = excluded.truck_plate,
        verified = p.verified and p.services = excluded.services
          and p.truck_type = excluded.truck_type and p.truck_plate = excluded.truck_plate
      returning services, truck_type as "truckType", truck_plate as "truckPlate", verified, suspended`;
    return saved;
  });
  // A changed application must be approved again before any new offers.
  if (!row!.verified) await zoneIndex(c.env).remove(user.id);
  return c.json({ provider: row });
});

function point(value: unknown) {
  const { lat, lng } = (value ?? {}) as Record<string, unknown>;
  return { lat: coordinate(lat, 90, 'lat'), lng: coordinate(lng, 180, 'lng') };
}

providers.post('/me/online', async (c) => {
  const input = await body(c);
  if (typeof input.online !== 'boolean') invalid('online');
  const zone = zoneIndex(c.env);
  if (!input.online) {
    return (await zone.goOffline(c.var.user.id))
      ? c.json({ online: false })
      : c.json({ error: 'ON_A_JOB' }, 409);
  }
  const at = point(input);
  const [p] = await c.var.sql<{ services: string[]; truck_type: string }[]>`
    select services, truck_type from providers
    where user_id = ${c.var.user.id} and verified and not suspended`;
  if (!p) return c.json({ error: 'NOT_APPROVED' }, 403);
  await zone.goOnline(c.var.user.id, { services: p.services, truckType: p.truck_type }, at);
  return c.json({ online: true });
});

/** A batch of positions, newest last. A heartbeat repeats the last one (AGENTS.md §9). */
providers.post('/me/location', requireRole('provider'), async (c) => {
  const batch: unknown = await c.req.json().catch(() => null);
  if (!Array.isArray(batch) || batch.length === 0 || batch.length > 100) invalid('body');
  const last = batch.at(-1);
  const at = point(last);
  const { online, jobId } = await zoneIndex(c.env).seen(c.var.user.id, at);
  if (jobId) {
    const { h, v, ts } = last as Record<string, unknown>;
    const number = (x: unknown) => (typeof x === 'number' && Number.isFinite(x) ? x : undefined);
    await c.env.JOB_ROOM.getByName(jobId).position(c.var.user.id, {
      ...at, h: number(h), v: number(v), ts: number(ts) ?? Date.now(),
    });
  }
  if (jobId) await savePings(c.var.sql, c.var.user.id, jobId, batch);
  return c.json({ online });
});

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * History for disputes and analytics, kept only while on a job. Points that do not parse are
 * skipped, and a failure never fails the post: the live position has already been handled.
 */
async function savePings(sql: AppContext['Variables']['sql'], providerId: string, jobId: string, batch: unknown[]) {
  const now = Date.now();
  const rows = batch.flatMap((raw) => {
    const p = raw as Record<string, unknown>;
    const lat = p?.lat, lng = p?.lng;
    if (typeof lat !== 'number' || typeof lng !== 'number' || !(Math.abs(lat) <= 90) || !(Math.abs(lng) <= 180)) return [];
    const ts = typeof p.ts === 'number' && p.ts > now - DAY_MS && p.ts < now + 60_000 ? p.ts : now;
    const h = typeof p.h === 'number' && Number.isFinite(p.h) ? Math.round(p.h) % 360 : null;
    const v = typeof p.v === 'number' && Number.isFinite(p.v) ? p.v : null;
    return [{ lat, lng, h: h === null ? null : (h + 360) % 360, v, at: new Date(ts) }];
  });
  if (!rows.length) return;
  try {
    await sql`
      insert into location_pings (provider_id, job_id, point, heading, speed, recorded_at)
      select ${providerId}::uuid, ${jobId}::uuid, st_setsrid(st_makepoint(r.lng, r.lat), 4326)::geography,
             r.h, r.v, r.at
      from json_to_recordset(${JSON.stringify(rows)}::json)
        as r(lat float8, lng float8, h int, v real, at timestamptz)`;
  } catch (e) {
    console.error('Could not save location pings', e);
  }
}

/** What the provider owes ops, and the history behind it (paged). */
providers.get('/me/balance', requireRole('provider'), async (c) => {
  const p = page(c);
  const id = c.var.user.id;
  const rows = await c.var.sql`
    select id, type, amount, job_id as "jobId", created_at as "at" from commission_ledger
    where provider_id = ${id} order by id desc limit ${p.limit + 1} offset ${p.offset}`;
  return c.json({ owed: await balance(c.var.sql, id), ...paged(rows, p) });
});
