import { createMiddleware } from 'hono/factory';
import postgres from 'postgres';
import type { AppContext } from '../env';

/** Opens a connection for this request and closes it afterwards. */
export const database = createMiddleware<AppContext>(async (c, next) => {
  const url = c.env.HYPERDRIVE?.connectionString ?? c.env.DATABASE_URL;
  if (!url) return c.json({ error: 'DATABASE_NOT_CONFIGURED' }, 503);
  const sql = postgres(url, { max: 1, onnotice: () => {} });
  c.set('sql', sql);
  try {
    await next();
  } finally {
    await sql.end({ timeout: 1 });
  }
});
