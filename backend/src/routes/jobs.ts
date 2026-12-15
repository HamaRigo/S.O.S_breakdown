import { type Context, Hono } from 'hono';
import type { Job } from '../durable/JobRoom';
import { ACTIONS, type JobActor } from '../durable/transitions';
import type { AppContext } from '../env';
import { requireUser } from '../lib/auth';
import { body, coordinate, invalid, oneOf, text, uuid } from '../lib/input';
import { SERVICES } from './providers';

export const jobs = new Hono<AppContext>();
jobs.use(requireUser);

const optionalText = (value: unknown, field: string, max: number) =>
  value === undefined || value === null || value === '' ? null : text(value, field, max);

function point(value: unknown, field: string) {
  if (typeof value !== 'object' || value === null) invalid(field);
  const { lat, lng } = value as Record<string, unknown>;
  return { lat: coordinate(lat, 90, field), lng: coordinate(lng, 180, field) };
}

jobs.post('/', async (c) => {
  const input = await body(c);
  const service = oneOf(input.service, SERVICES, 'service');
  const vehicleId = uuid(typeof input.vehicleId === 'string' ? input.vehicleId : undefined);
  const pickup = point(input.pickup, 'pickup');
  // Optional until the apps have a map to pick it on; the destination goes in the notes.
  const dropoff = input.dropoff === undefined ? null : point(input.dropoff, 'dropoff');
  const issues = input.issues ?? [];
  if (!Array.isArray(issues) || issues.length > 10) invalid('issues');
  const issueList = issues.map((i) => text(i, 'issues', 40));
  const notes = optionalText(input.notes, 'notes', 500);
  const pickupNote = optionalText(input.pickupNote, 'pickupNote', 200);
  const travelDirection = optionalText(input.travelDirection, 'travelDirection', 100);
  const sos = input.sos === true;
  const { sql, user } = c.var;

  const [vehicle] = await sql<{ is_ev: boolean }[]>`
    select is_ev from vehicles where id = ${vehicleId} and client_id = ${user.id}`;
  if (!vehicle) invalid('vehicleId');

  const geography = (p: { lat: number; lng: number } | null) =>
    p ? sql`st_point(${p.lng}, ${p.lat}, 4326)::geography` : null;
  let id: string;
  try {
    const [row] = await sql<{ id: string }[]>`
      insert into jobs (client_id, vehicle_id, service, issues, notes, pickup, pickup_note,
        travel_direction, dropoff, sos_flag, payment_method)
      values (${user.id}, ${vehicleId}, ${service}, ${issueList}, ${notes}, ${geography(pickup)},
        ${pickupNote}, ${travelDirection}, ${geography(dropoff)}, ${sos}, 'cash')
      returning id`;
    id = row!.id;
  } catch (e) {
    if ((e as { code?: string }).code === '23505') return c.json({ error: 'JOB_ALREADY_OPEN' }, 409);
    throw e;
  }

  try {
    const job = await c.env.JOB_ROOM.getByName(id).create({
      id, clientId: user.id, service, sos, pickup,
      needsFlatbed: vehicle.is_ev || input.needsFlatbed === true,
    });
    return c.json({ job: publicJob(job) }, 201);
  } catch (e) {
    // Without its room the job can never progress, so do not leave it blocking the client.
    await sql`update jobs set status = 'no_provider_found' where id = ${id} and status = 'searching'`;
    throw e;
  }
});

function publicJob(job: Job) {
  const { id, status, service, sos, pickup, providerId, finalPrice, at } = job;
  return { id, status, service, sos, pickup, providerId, finalPrice, at };
}

/** The client's open job. The app polls this until push messages arrive (M3). */
jobs.get('/current', async (c) => {
  const [row] = await c.var.sql<{ id: string }[]>`
    select id from jobs where client_id = ${c.var.user.id}
      and status in ('searching', 'offered', 'on_the_way', 'arrived', 'in_service', 'in_transit')`;
  return c.json({ jobId: row?.id ?? null });
});

/** Live updates for the client and the assigned provider. The job room checks who asks. */
jobs.get('/:id/socket', (c) => {
  const id = uuid(c.req.param('id'));
  const headers = new Headers(c.req.raw.headers);
  headers.set('X-User-Id', c.var.user.id);
  return c.env.JOB_ROOM.getByName(id).fetch(new Request(c.req.raw, { headers }));
});

jobs.get('/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  const { sql, user } = c.var;
  const view = await c.env.JOB_ROOM.getByName(id).view(user.id);
  if (!view) return c.json({ error: 'NOT_FOUND' }, 404);

  const [details] = await sql`
    select j.issues, j.notes, j.pickup_note as "pickupNote", j.travel_direction as "travelDirection",
      st_y(j.dropoff::geometry) as "dropoffLat", st_x(j.dropoff::geometry) as "dropoffLng",
      json_build_object('make', v.make, 'model', v.model, 'colour', v.colour, 'plate', v.plate) as vehicle,
      exists (select 1 from payments where job_id = j.id) as paid,
      (select stars from ratings where job_id = j.id and from_user = ${user.id}) as "myStars"
    from jobs j left join vehicles v on v.id = j.vehicle_id where j.id = ${id}`;

  // Names and phone numbers are shared only once a provider has accepted.
  const isClient = user.id === view.clientId;
  const otherId = isClient ? view.providerId : user.id === view.providerId ? view.clientId : null;
  const [other] = otherId
    ? await sql`
        select u.name, u.phone, p.truck_plate as "truckPlate", p.rating::float as rating
        from users u left join providers p on p.user_id = u.id where u.id = ${otherId}`
    : [];

  // An offered provider does not need the plate to decide.
  if (!isClient && !otherId && details?.vehicle) delete details.vehicle.plate;

  return c.json({
    job: { ...publicJob(view), offerExpiresAt: view.offerExpiresAt, ...details },
    other: other ?? null,
  });
});

const STATUS_FOR: Record<string, 403 | 404> = { FORBIDDEN: 403, NOT_FOUND: 404 };

jobs.post('/:id/actions', async (c) => {
  const id = uuid(c.req.param('id'));
  const input = await body(c);
  const action = oneOf(input.action, ACTIONS, 'action');
  const reason = optionalText(input.reason, 'reason', 200) ?? undefined;
  let finalPrice: number | undefined;
  if (action === 'complete') {
    if (!Number.isInteger(input.finalPrice) || (input.finalPrice as number) < 0 ||
      (input.finalPrice as number) > 2_000_000_000) invalid('finalPrice');
    finalPrice = input.finalPrice as number;
  }
  const { sql, user } = c.var;

  const [job] = await sql<{ client_id: string }[]>`select client_id from jobs where id = ${id}`;
  if (!job) return c.json({ error: 'NOT_FOUND' }, 404);
  const actor: JobActor = job.client_id === user.id ? 'client' : 'provider';
  if (actor === 'provider') {
    // Golden rule 3. A suspended provider can still finish the job in hand.
    const [p] = await sql`select 1 from providers where user_id = ${user.id} and verified`;
    if (!p) return c.json({ error: 'FORBIDDEN' }, 403);
  }

  const result = await c.env.JOB_ROOM.getByName(id).act(user.id, actor, action, { finalPrice, reason });
  if (!result.ok) return c.json({ error: result.error }, STATUS_FOR[result.error] ?? 409);
  return c.json({ job: publicJob(result.job) });
});

/**
 * The job, if it is finished and this user was on it. A provider must still be approved
 * to write anything (golden rule 3).
 */
async function finishedJob(c: Context<AppContext>, id: string) {
  const { sql, user } = c.var;
  const view = await c.env.JOB_ROOM.getByName(id).view(user.id);
  if (!view || (user.id !== view.clientId && user.id !== view.providerId)) {
    return { error: c.json({ error: 'NOT_FOUND' }, 404) };
  }
  if (view.status !== 'completed') return { error: c.json({ error: 'NOT_COMPLETED' }, 409) };
  const isProvider = user.id === view.providerId;
  if (isProvider) {
    const [p] = await sql`select 1 from providers where user_id = ${user.id} and verified`;
    if (!p) return { error: c.json({ error: 'FORBIDDEN' }, 403) };
  }
  return { job: view, isProvider };
}

/** The assigned provider confirms the cash they were handed. */
jobs.post('/:id/payment', async (c) => {
  const id = uuid(c.req.param('id'));
  const { amount } = await body(c);
  if (!Number.isInteger(amount) || (amount as number) < 0 || (amount as number) > 2_000_000_000) {
    invalid('amount');
  }
  const found = await finishedJob(c, id);
  if (found.error) return found.error;
  if (!found.isProvider) return c.json({ error: 'FORBIDDEN' }, 403);

  const { sql, user } = c.var;
  await sql`
    insert into payments (job_id, amount, method, confirmed_by, confirmed_at)
    values (${id}, ${amount as number}, 'cash', ${user.id}, now())
    on conflict (job_id) do nothing`;
  // Repeating a confirmation is fine. Changing the amount is for ops.
  const [saved] = await sql<{ amount: number }[]>`select amount from payments where job_id = ${id}`;
  return saved!.amount === amount
    ? c.json({ paid: true, amount })
    : c.json({ error: 'ALREADY_PAID' }, 409);
});

/** Each side rates the other once. */
jobs.post('/:id/rating', async (c) => {
  const id = uuid(c.req.param('id'));
  const input = await body(c);
  const stars = input.stars as number;
  if (!Number.isInteger(stars) || stars < 1 || stars > 5) invalid('stars');
  const comment = optionalText(input.comment, 'comment', 500);
  const found = await finishedJob(c, id);
  if (found.error) return found.error;

  const { sql, user } = c.var;
  const to = found.isProvider ? found.job.clientId : found.job.providerId!;
  const kept = await sql.begin(async (tx) => {
    // One rating at a time per provider, so the average never misses one.
    if (!found.isProvider) await tx`select 1 from providers where user_id = ${to} for update`;
    await tx`
      insert into ratings (job_id, from_user, to_user, stars, comment)
      values (${id}, ${user.id}, ${to}, ${stars}, ${comment})
      on conflict (job_id, from_user) do nothing`;
    if (!found.isProvider) {
      await tx`
        update providers set rating = (
          select round(avg(r.stars), 2) from ratings r join jobs j on j.id = r.job_id
          where r.to_user = ${to} and j.provider_id = ${to})
        where user_id = ${to}`;
    }
    const [row] = await tx<{ stars: number }[]>`
      select stars from ratings where job_id = ${id} and from_user = ${user.id}`;
    return row!.stars;
  });
  return kept === stars ? c.json({ stars }) : c.json({ error: 'ALREADY_RATED' }, 409);
});
