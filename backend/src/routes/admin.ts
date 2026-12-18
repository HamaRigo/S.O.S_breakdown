import { Hono } from 'hono';
import type { AppContext } from '../env';
import { requireRole, requireUser } from '../lib/auth';
import { sosInbox, zoneIndex } from '../lib/city';
import { balance, enforce } from '../lib/commission';
import { body, invalid, page, paged, uuid } from '../lib/input';

/** Ops only. The role is granted directly in the database. */
export const admin = new Hono<AppContext>();
admin.use(requireUser, requireRole('ops'));

admin.get('/providers', async (c) => {
  const p = page(c);
  const verified = c.req.query('status') !== 'pending';
  const rows = await c.var.sql`
    select p.user_id as id, u.name, u.phone, p.services, p.truck_type as "truckType",
           p.truck_plate as "truckPlate", p.verified
    from providers p join users u on u.id = p.user_id
    where p.verified = ${verified} order by p.created_at, p.user_id
    limit ${p.limit + 1} offset ${p.offset}`;
  return c.json(paged(rows, p));
});

admin.post('/providers/:id/approval', async (c) => {
  const id = uuid(c.req.param('id'));
  const { approved } = await body(c);
  if (typeof approved !== 'boolean') invalid('approved');
  const rows = await c.var.sql`
    update providers set verified = ${approved} where user_id = ${id} returning user_id`;
  if (!rows.length) return c.json({ error: 'NOT_FOUND' }, 404);
  if (!approved) await zoneIndex(c.env).remove(id);
  return c.json({ ok: true });
});

// --- SOS. Held by SosInbox, which keeps working when Postgres is down. ---

const SOS_STATUSES = ['open', 'acknowledged', 'resolved'] as const;

admin.get('/sos', async (c) => {
  const p = page(c);
  const status = c.req.query('status');
  if (status !== undefined && !SOS_STATUSES.includes(status as never)) invalid('status');
  const rows = await sosInbox(c.env).list(status as (typeof SOS_STATUSES)[number] | undefined, p.limit + 1, p.offset);
  return c.json(paged(rows, p));
});

/** Alarms as they happen. Each new connection starts with the open alerts. */
admin.get('/sos/socket', (c) => sosInbox(c.env).fetch(c.req.raw));

admin.post('/sos/:id/status', async (c) => {
  const id = uuid(c.req.param('id'));
  const { status } = await body(c);
  if (status !== 'acknowledged' && status !== 'resolved') invalid('status');
  const result = await sosInbox(c.env).setStatus(id, status, c.var.user.id);
  if (result === 'not_found') return c.json({ error: 'NOT_FOUND' }, 404);
  if (result === 'conflict') return c.json({ error: 'INVALID_STATUS' }, 409);
  return c.json({ ok: true });
});

// --- Commission. Providers pay outside the app; ops records it here. ---

admin.get('/providers/:id/balance', async (c) => {
  const id = uuid(c.req.param('id'));
  return c.json({ owed: await balance(c.var.sql, id) });
});

admin.post('/providers/:id/settlements', async (c) => {
  const id = uuid(c.req.param('id'));
  const { amount } = await body(c);
  if (!Number.isInteger(amount) || (amount as number) <= 0 || (amount as number) > 2_000_000_000) invalid('amount');
  const { sql, user } = c.var;
  const [known] = await sql`select 1 from providers where user_id = ${id}`;
  if (!known) return c.json({ error: 'NOT_FOUND' }, 404);
  await sql`
    insert into commission_ledger (provider_id, type, amount, recorded_by)
    values (${id}, 'settlement', ${amount as number}, ${user.id})`;
  await enforce(sql, c.env, id);
  return c.json({ owed: await balance(sql, id) }, 201);
});
