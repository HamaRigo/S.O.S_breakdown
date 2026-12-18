import { createMiddleware } from 'hono/factory';
import { sign, verify } from 'hono/jwt';
import type { AppContext, User } from '../env';

const TOKEN_LIFETIME_S = 30 * 24 * 60 * 60;

export function signToken(userId: string, secret: string): Promise<string> {
  const exp = Math.floor(Date.now() / 1000) + TOKEN_LIFETIME_S;
  return sign({ sub: userId, exp }, secret, 'HS256');
}

/** Loads the user on every request, so role changes apply immediately (golden rule 3). */
export const requireUser = createMiddleware<AppContext>(async (c, next) => {
  const token = c.req.header('Authorization')?.match(/^Bearer (.+)$/)?.[1];
  if (!token || !c.env.JWT_SECRET) return c.json({ error: 'UNAUTHORIZED' }, 401);

  let userId: unknown;
  try {
    userId = (await verify(token, c.env.JWT_SECRET, 'HS256')).sub;
  } catch {
    return c.json({ error: 'UNAUTHORIZED' }, 401);
  }

  const [user] = await c.var.sql<User[]>`
    select id, phone, name, lang, roles from users where id = ${String(userId)}`;
  if (!user) return c.json({ error: 'UNAUTHORIZED' }, 401);
  c.set('user', user);
  await next();
});

export const requireRole = (role: string) =>
  createMiddleware<AppContext>(async (c, next) => {
    if (!c.var.user.roles.includes(role)) return c.json({ error: 'FORBIDDEN' }, 403);
    await next();
  });

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Checks the token only and never reads Postgres, so SOS works when the database is down.
 * Use it only where that matters: everything else uses `requireUser` (golden rule 3).
 */
export const requireToken = createMiddleware<AppContext>(async (c, next) => {
  const token = c.req.header('Authorization')?.match(/^Bearer (.+)$/)?.[1];
  if (!token || !c.env.JWT_SECRET) return c.json({ error: 'UNAUTHORIZED' }, 401);
  try {
    const sub = (await verify(token, c.env.JWT_SECRET, 'HS256')).sub;
    if (typeof sub !== 'string' || !UUID.test(sub)) return c.json({ error: 'UNAUTHORIZED' }, 401);
    c.set('userId', sub);
  } catch {
    return c.json({ error: 'UNAUTHORIZED' }, 401);
  }
  await next();
});
