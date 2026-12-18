import { createMiddleware } from 'hono/factory';
import postgres from 'postgres';
import type { AppContext, AppEnv } from '../env';

export function connect(env: AppEnv): postgres.Sql {
  const url = env.HYPERDRIVE?.connectionString ?? env.DATABASE_URL;
  if (!url) throw new Error('DATABASE_NOT_CONFIGURED');
  return postgres(url, { max: 1, onnotice: () => {}, connect_timeout: 10 });
}

/** Opens a connection for this request and closes it afterwards. */
export const database = createMiddleware<AppContext>(async (c, next) => {
  if (!c.env.HYPERDRIVE && !c.env.DATABASE_URL) {
    return c.json({ error: 'DATABASE_NOT_CONFIGURED' }, 503);
  }
  const sql = connect(c.env);
  c.set('sql', sql);
  try {
    await next();
  } finally {
    await sql.end({ timeout: 1 });
  }
});
