import { Hono } from 'hono';
import type { AppContext } from '../env';
import { requireRole, requireUser } from '../lib/auth';
import { zoneIndex } from '../lib/city';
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
