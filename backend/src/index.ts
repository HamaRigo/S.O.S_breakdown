import { Hono } from 'hono';

export { JobRoom } from './durable/JobRoom';
export { SosInbox } from './durable/SosInbox';
export { ZoneIndex } from './durable/ZoneIndex';

const app = new Hono<{ Bindings: Env }>();

app.get('/health', (c) => c.json({ ok: true }));
app.notFound((c) => c.json({ error: 'NOT_FOUND' }, 404));

export default app;
