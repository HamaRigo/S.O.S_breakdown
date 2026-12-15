import { type Context, Hono } from 'hono';
import type { AppContext } from '../env';
import { requireUser } from '../lib/auth';
import { sosInbox } from '../lib/city';
import { body, invalid, oneOf, page, paged, phone, text, uuid } from '../lib/input';

const MAX_CONTACTS = 5;

/** SOS must work without Postgres, so SosInbox keeps its own copy (AGENTS.md §8). */
export async function copyContactsToSosInbox(c: Context<AppContext>): Promise<void> {
  const { sql, user } = c.var;
  const [row] = await sql<{ name: string | null }[]>`select name from users where id = ${user.id}`;
  const contacts = await sql<{ name: string; phone: string }[]>`
    select name, phone from emergency_contacts where user_id = ${user.id} order by id`;
  await sosInbox(c.env).setContacts(user.id, {
    firstName: row?.name?.split(/\s+/)[0] ?? null,
    contacts: contacts.map(({ name, phone }) => ({ name, phone })),
  });
}

export const me = new Hono<AppContext>();
me.use(requireUser);

me.get('/', (c) => c.json({ user: c.var.user }));

me.patch('/', async (c) => {
  const input = await body(c);
  const { sql, user } = c.var;
  const name = input.name === undefined ? user.name : text(input.name, 'name');
  const lang = input.lang === undefined ? user.lang : oneOf(input.lang, ['ar', 'en'], 'lang');
  const [updated] = await sql`
    update users set name = ${name}, lang = ${lang} where id = ${user.id}
    returning id, phone, name, lang, roles`;
  await copyContactsToSosInbox(c);
  return c.json({ user: updated });
});

// --- Vehicles ---

function vehicle(input: Record<string, unknown>) {
  if (input.isEv !== undefined && typeof input.isEv !== 'boolean') invalid('isEv');
  return {
    make: text(input.make, 'make'),
    model: text(input.model, 'model'),
    colour: text(input.colour, 'colour'),
    plate: text(input.plate, 'plate', 20),
    is_ev: input.isEv === true,
  };
}

me.get('/vehicles', async (c) => {
  const p = page(c);
  const rows = await c.var.sql`
    select id, make, model, colour, plate, is_ev as "isEv" from vehicles
    where client_id = ${c.var.user.id} order by make, model, id
    limit ${p.limit + 1} offset ${p.offset}`;
  return c.json(paged(rows, p));
});

me.post('/vehicles', async (c) => {
  const v = vehicle(await body(c));
  const [row] = await c.var.sql`
    insert into vehicles ${c.var.sql({ ...v, client_id: c.var.user.id })}
    returning id, make, model, colour, plate, is_ev as "isEv"`;
  return c.json(row, 201);
});

me.patch('/vehicles/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  const v = vehicle(await body(c));
  const [row] = await c.var.sql`
    update vehicles set ${c.var.sql(v)} where id = ${id} and client_id = ${c.var.user.id}
    returning id, make, model, colour, plate, is_ev as "isEv"`;
  return row ? c.json(row) : c.json({ error: 'NOT_FOUND' }, 404);
});

me.delete('/vehicles/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  const { sql, user } = c.var;
  try {
    const rows = await sql`delete from vehicles where id = ${id} and client_id = ${user.id} returning id`;
    return rows.length ? c.body(null, 204) : c.json({ error: 'NOT_FOUND' }, 404);
  } catch (e) {
    // Past jobs keep a reference to the car they were for.
    if ((e as { code?: string }).code === '23503') return c.json({ error: 'IN_USE' }, 409);
    throw e;
  }
});

// --- Emergency contacts ---

me.get('/emergency-contacts', async (c) => {
  const p = page(c);
  const rows = await c.var.sql`
    select id, name, phone from emergency_contacts where user_id = ${c.var.user.id}
    order by name, id limit ${p.limit + 1} offset ${p.offset}`;
  return c.json(paged(rows, p));
});

me.post('/emergency-contacts', async (c) => {
  const input = await body(c);
  const name = text(input.name, 'name');
  const number = phone(input.phone);
  const { sql, user } = c.var;
  // Lock the user row so parallel requests cannot exceed the cap (each contact costs an SMS).
  const row = await sql.begin(async (tx) => {
    await tx`select 1 from users where id = ${user.id} for update`;
    const [count] = await tx<{ n: number }[]>`
      select count(*)::int as n from emergency_contacts where user_id = ${user.id}`;
    if (count!.n >= MAX_CONTACTS) return null;
    const [inserted] = await tx`
      insert into emergency_contacts (user_id, name, phone) values (${user.id}, ${name}, ${number})
      returning id, name, phone`;
    return inserted;
  });
  if (!row) return c.json({ error: 'TOO_MANY_CONTACTS' }, 409);
  await copyContactsToSosInbox(c);
  return c.json(row, 201);
});

me.patch('/emergency-contacts/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  const input = await body(c);
  const [row] = await c.var.sql`
    update emergency_contacts set name = ${text(input.name, 'name')}, phone = ${phone(input.phone)}
    where id = ${id} and user_id = ${c.var.user.id} returning id, name, phone`;
  if (!row) return c.json({ error: 'NOT_FOUND' }, 404);
  await copyContactsToSosInbox(c);
  return c.json(row);
});

me.delete('/emergency-contacts/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  const rows = await c.var.sql`
    delete from emergency_contacts where id = ${id} and user_id = ${c.var.user.id} returning id`;
  if (!rows.length) return c.json({ error: 'NOT_FOUND' }, 404);
  await copyContactsToSosInbox(c);
  return c.body(null, 204);
});

// --- Push tokens ---

me.post('/devices', async (c) => {
  const input = await body(c);
  const app = oneOf(input.app, ['client', 'provider'], 'app');
  const platform = oneOf(input.platform, ['android', 'ios'], 'platform');
  const token = text(input.fcmToken, 'fcmToken', 4096);
  // A token identifies one phone, so it moves to whoever is logged in there now.
  const [row] = await c.var.sql`
    insert into devices (user_id, app, platform, fcm_token)
    values (${c.var.user.id}, ${app}, ${platform}, ${token})
    on conflict (fcm_token) do update set
      user_id = excluded.user_id, app = excluded.app, platform = excluded.platform, updated_at = now()
    returning id`;
  return c.json(row, 201);
});

me.delete('/devices/:id', async (c) => {
  const id = uuid(c.req.param('id'));
  await c.var.sql`delete from devices where id = ${id} and user_id = ${c.var.user.id}`;
  return c.body(null, 204);
});

/** The client's past and present jobs, newest first. */
me.get('/jobs', async (c) => {
  const p = page(c);
  const { sql, user } = c.var;
  const rows = await sql`
    select j.id, j.service, j.status, j.final_price as "finalPrice", j.created_at as "createdAt",
      r.stars as "myStars"
    from jobs j left join ratings r on r.job_id = j.id and r.from_user = ${user.id}
    where j.client_id = ${user.id}
    order by j.created_at desc, j.id
    limit ${p.limit + 1} offset ${p.offset}`;
  return c.json(paged(rows, p));
});
