import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { AppContext } from './env';
import { database } from './lib/db';
import { admin } from './routes/admin';
import { auth } from './routes/auth';
import { jobs } from './routes/jobs';
import { me } from './routes/me';
import { providers } from './routes/providers';
import { share, sos } from './routes/sos';

export { JobRoom } from './durable/JobRoom';
export { SosInbox } from './durable/SosInbox';
export { ZoneIndex } from './durable/ZoneIndex';

const app = new Hono<AppContext>();

app.get('/health', (c) => c.json({ ok: true }));

// SOS and its public page come before the database middleware: they must work without Postgres.
app.route('/v1/sos', sos);
app.route('/s', share);

app.use('/v1/*', database);
app.use('/admin/*', database);
app.route('/v1/auth', auth);
app.route('/v1/me', me);
app.route('/v1/jobs', jobs);
app.route('/v1/providers', providers);
app.route('/admin', admin);

app.notFound((c) => c.json({ error: 'NOT_FOUND' }, 404));
app.onError((err, c) => {
  if (err instanceof HTTPException) return err.getResponse();
  console.error(err);
  return c.json({ error: 'INTERNAL' }, 500);
});

export default app;
