import { Hono } from 'hono';
import type { AppContext } from '../env';
import { requireUser } from '../lib/auth';
import { body, invalid, oneOf, text } from '../lib/input';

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
  return c.json({ provider: row });
});
