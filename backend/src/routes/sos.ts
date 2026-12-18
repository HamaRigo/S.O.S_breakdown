import { Hono } from 'hono';
import type { AppContext } from '../env';
import { requireToken } from '../lib/auth';
import { sosInbox } from '../lib/city';
import { body, coordinate, oneOf, uuid } from '../lib/input';
import { renderSharePage } from '../lib/sos-page';

const KINDS = ['button', 'request_flag'] as const;
const JOB_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
/** A phone's clock can be wrong. A position cannot come from the future. */
const MAX_AHEAD_MS = 60_000;

/** Never reads Postgres, and never rejects a request for anything but unusable input. */
export const sos = new Hono<AppContext>();
sos.use(requireToken);

sos.post('/', async (c) => {
  const input = await body(c);
  const lat = coordinate(input.lat, 90, 'lat');
  const lng = coordinate(input.lng, 180, 'lng');
  const kind = oneOf(input.kind, KINDS, 'kind');
  // A bad or foreign job id must not block the alarm: the alert is logged without it.
  const jobId = typeof input.jobId === 'string' && JOB_ID.test(input.jobId) ? input.jobId.toLowerCase() : null;
  const userId = c.var.userId;
  const inbox = sosInbox(c.env);

  const baseUrl = (c.env.PUBLIC_URL ?? new URL(c.req.url).origin).replace(/\/+$/, '');
  const raised = await inbox.raise({ userId, kind, lat, lng, baseUrl });

  if (jobId) {
    try {
      if (await c.env.JOB_ROOM.getByName(jobId).flagSos(userId)) await inbox.attachJob(raised.id, jobId);
    } catch (e) {
      console.error(`Could not flag job ${jobId} for SOS`, e);
    }
  }
  const { id, shareUrl, expiresAt, contactsNotified, repeated } = raised;
  return c.json({ id, shareUrl, expiresAt, contactsNotified }, repeated ? 200 : 201);
});

sos.post('/:id/location', async (c) => {
  const id = uuid(c.req.param('id'));
  const input = await body(c);
  const lat = coordinate(input.lat, 90, 'lat');
  const lng = coordinate(input.lng, 180, 'lng');
  const now = Date.now();
  const ts = typeof input.ts === 'number' && Number.isFinite(input.ts)
    ? Math.min(input.ts, now + MAX_AHEAD_MS) : now;
  const result = await sosInbox(c.env).updateLocation(c.var.userId, id, lat, lng, ts);
  if (result === 'not_found') return c.json({ error: 'NOT_FOUND' }, 404);
  // The app stops posting when it sees this.
  if (result === 'closed') return c.json({ error: 'ALERT_CLOSED' }, 409);
  return c.json({ ok: true });
});

/** Public and read-only. The token is long and random, so it cannot be guessed. */
export const share = new Hono<AppContext>();

share.get('/:token', async (c) => {
  const token = c.req.param('token');
  const view = /^[A-Za-z0-9_-]{20,64}$/.test(token) ? await sosInbox(c.env).share(token) : null;
  const headers = {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'no-store',
    'X-Robots-Tag': 'noindex, nofollow',
    'Referrer-Policy': 'no-referrer',
    'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'",
  };
  if (!view) return new Response('Not found', { status: 404, headers: { ...headers, 'Content-Type': 'text/plain' } });
  return new Response(renderSharePage(view, Date.now()), { status: view.state === 'live' ? 200 : 410, headers });
});
