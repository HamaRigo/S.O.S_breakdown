import { DurableObject } from 'cloudflare:workers';
import type { AppEnv } from '../env';
import { zoneIndex } from '../lib/city';
import { charge } from '../lib/commission';
import { connect } from '../lib/db';
import { distanceM, type Point } from '../lib/geo';
import {
  type App, type Notice, offerClosedMessage, offerMessage, pushTo, statusMessage,
} from '../lib/push';
import { drivingSeconds, rankByDrivingTime } from '../lib/routes-api';
import { Timers } from './timers';
import { FINAL, type JobAction, type JobActor, type JobStatus, nextStatus } from './transitions';
import { FRESH_MS } from './ZoneIndex';

export const OFFER_MS = 20_000;
export const NO_PROVIDER_MS = 4 * 60_000;
const RETRY_MS = 10_000;
export const ETA_MS = 45_000;
const MAX_SOCKETS = 3;
/** Status changes worth telling the client about when the app is in the background. */
const CLIENT_NOTICES: Partial<Record<JobStatus, Notice>> = {
  on_the_way: 'on_the_way', arrived: 'arrived', completed: 'completed',
  no_provider_found: 'no_provider_found',
};
const ARRIVAL_RADIUS_M = 200;

export type NewJob = {
  id: string;
  clientId: string;
  service: string;
  needsFlatbed: boolean;
  sos: boolean;
  pickup: Point;
};

export type Job = NewJob & {
  status: JobStatus;
  providerId: string | null;
  finalPrice: number | null;
  cancelledBy: JobActor | null;
  cancelReason: string | null;
  /** Times of the latest change into each state, in ms. */
  at: Partial<Record<JobStatus, number>>;
  round: number;
  version: number;
};

export type ProviderPosition = Point & { h?: number; v?: number; ts: number };
type Eta = { sec: number; at: number };
export type ActionInput = { finalPrice?: number; reason?: string };
export type Result = { ok: true; job: Job } | { ok: false; error: string };

type Offer = {
  provider_id: string; wave: number; sent_at: number; expires_at: number;
  response: string | null; responded_at: number | null;
};

const fail = (error: string): Result => ({ ok: false, error });

/**
 * One per job, and the only place its status changes (golden rules 1 and 2). Other
 * requests can run while a method awaits, so every status check is repeated after the
 * last `await`, right before the write. Postgres is a copy, brought up to date after.
 */
export class JobRoom extends DurableObject<AppEnv> {
  private readonly timers: Timers;
  private dispatching = false;
  private syncing: Promise<void> = Promise.resolve();

  constructor(ctx: DurableObjectState, env: AppEnv) {
    super(ctx, env);
    this.timers = new Timers(ctx.storage);
    ctx.storage.sql.exec(`
      create table if not exists offers (
        provider_id text not null, wave integer not null, sent_at integer not null,
        expires_at integer not null, response text, responded_at integer,
        primary key (provider_id, wave));
      create table if not exists events (
        seq integer primary key, type text not null, actor text, at integer not null)`);
  }

  private get sql() {
    return this.ctx.storage.sql;
  }

  private load(): Job | null {
    return this.ctx.storage.kv.get<Job>('job') ?? null;
  }

  private save(job: Job, event?: { type: string; actor: string | null }): void {
    job.version += 1;
    this.ctx.storage.kv.put('job', job);
    if (event) {
      this.sql.exec('insert into events (type, actor, at) values (?, ?, ?)',
        event.type, event.actor, Date.now());
    }
  }

  private move(job: Job, status: JobStatus, actor: string | null, type: string = status): void {
    job.status = status;
    job.at[status] = Date.now();
    this.save(job, { type, actor });
    this.announce(job);
  }

  /** Tells open apps about the new status at once, and the others by push. */
  private announce(job: Job): void {
    const { id, status, clientId, providerId } = job;
    const message = { t: 'status', s: status, at: job.at[status] };
    this.broadcast([clientId, providerId], message);
    if (FINAL.includes(status)) {
      for (const ws of this.ctx.getWebSockets()) ws.close(1000, 'job over');
    }
    const notice = CLIENT_NOTICES[status];
    if (notice) this.push(clientId, 'client', statusMessage(id, status, notice));
    if (status === 'cancelled_by_client' && providerId) {
      this.push(providerId, 'provider', statusMessage(id, status, 'cancelled_by_client'));
    }
  }

  private push(userId: string, app: App, build: Parameters<typeof pushTo>[3]): void {
    // Not awaited: dispatch never waits for Firebase or for the token lookup.
    this.ctx.waitUntil(pushTo(this.env, userId, app, build));
  }

  private transmit(ws: WebSocket, message: object): void {
    try {
      ws.send(JSON.stringify(message));
    } catch {
      // The socket is closing. The app reconnects and is brought up to date then.
    }
  }

  /** Recipients are named each time, so a provider removed from the job hears nothing more. */
  private broadcast(userIds: (string | null)[], message: object): void {
    for (const userId of userIds) {
      if (!userId) continue;
      for (const ws of this.ctx.getWebSockets(userId)) this.transmit(ws, message);
    }
  }

  /** The WebSocket upgrade. Hibernation means an idle room costs nothing. */
  override async fetch(request: Request): Promise<Response> {
    const userId = request.headers.get('X-User-Id');
    const isMember = (j: Job | null): j is Job =>
      !!j && !!userId && (userId === j.clientId || userId === j.providerId);
    const before = this.load();
    if (!isMember(before)) return Response.json({ error: 'NOT_FOUND' }, { status: 404 });
    if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return Response.json({ error: 'UPGRADE_REQUIRED' }, { status: 426 });
    }
    const position = before.providerId && !FINAL.includes(before.status)
      ? await zoneIndex(this.env).position(before.providerId) : null;

    // Read again: the job may have moved on while the position was looked up.
    const job = this.load();
    if (!isMember(job)) return Response.json({ error: 'NOT_FOUND' }, { status: 404 });
    for (const old of this.ctx.getWebSockets(userId!).slice(MAX_SOCKETS - 1)) old.close(1000, 'replaced');
    const [mine, theirs] = Object.values(new WebSocketPair()) as [WebSocket, WebSocket];
    this.ctx.acceptWebSocket(theirs, [userId!]);

    this.transmit(theirs, { t: 'status', s: job.status, at: job.at[job.status] });
    if (position && userId === job.clientId && job.providerId === before.providerId) {
      this.transmit(theirs, { t: 'pos', lat: position.lat, lng: position.lng, ts: position.seenAt });
    }
    const eta = this.ctx.storage.kv.get<Eta>('eta');
    if (eta && job.status === 'on_the_way') {
      this.transmit(theirs, { t: 'eta', sec: Math.max(0, eta.sec - Math.round((Date.now() - eta.at) / 1000)) });
    }
    if (FINAL.includes(job.status)) theirs.close(1000, 'job over');
    return new Response(null, { status: 101, webSocket: mine });
  }

  /** A position from the assigned provider, passed on to the client. */
  position(providerId: string, at: ProviderPosition): void {
    const job = this.load();
    if (!job || job.providerId !== providerId || FINAL.includes(job.status)) return;
    this.broadcast([job.clientId], { t: 'pos', lat: at.lat, lng: at.lng, h: at.h, v: at.v, ts: at.ts });
  }

  /** Recalculated on a timer, not on every position (AGENTS.md §7). */
  private async refreshEta(): Promise<void> {
    const job = this.load()!;
    const key = this.env.GOOGLE_ROUTES_API_KEY;
    if (!key || job.status !== 'on_the_way' || !job.providerId) return;
    this.timers.set('eta', ETA_MS);
    const from = await zoneIndex(this.env).position(job.providerId);
    if (!from || Date.now() - from.seenAt > FRESH_MS) return;
    const sec = await drivingSeconds(key, from, job.pickup);

    const now = this.load()!;
    if (sec === null || now.status !== 'on_the_way' || now.providerId !== job.providerId) return;
    this.ctx.storage.kv.put('eta', { sec, at: Date.now() } satisfies Eta);
    this.broadcast([now.clientId, now.providerId], { t: 'eta', sec });
  }

  private liveOffer(providerId: string): Offer | null {
    return this.sql.exec<Offer>(
      'select * from offers where provider_id = ? and response is null and expires_at > ?',
      providerId, Date.now()).toArray()[0] ?? null;
  }

  private respond(providerId: string, response: string): void {
    this.sql.exec(
      'update offers set response = ?, responded_at = ? where provider_id = ? and response is null',
      response, Date.now(), providerId);
    this.timers.cancel('offer', providerId);
  }

  private closeOffers(): void {
    for (const o of this.sql.exec<Offer>('select * from offers where response is null').toArray()) {
      this.respond(o.provider_id, 'expired');
      this.push(o.provider_id, 'provider', offerClosedMessage(this.load()!.id));
    }
  }

  private get pendingOffers(): number {
    return this.sql.exec<{ n: number }>('select count(*) as n from offers where response is null').one().n;
  }

  async create(input: NewJob): Promise<Job> {
    let job = this.load();
    if (job) return job;
    job = {
      ...input, status: 'searching', providerId: null, finalPrice: null,
      cancelledBy: null, cancelReason: null, at: { searching: Date.now() }, round: 0, version: 0,
    };
    this.save(job, { type: 'created', actor: input.clientId });
    this.timers.set('deadline', NO_PROVIDER_MS);
    await this.timers.arm();
    await this.dispatch();
    await this.sync();
    return this.load()!;
  }

  /** What this user may see. Null for anyone who is not part of the job. */
  view(userId: string): (Job & { offerExpiresAt: number | null }) | null {
    const job = this.load();
    if (!job) return null;
    if (userId === job.clientId || userId === job.providerId) return { ...job, offerExpiresAt: null };
    const offer = job.status === 'offered' ? this.liveOffer(userId) : null;
    return offer ? { ...job, offerExpiresAt: offer.expires_at } : null;
  }

  /** Offers the job to the next provider, or to three at once for SOS. */
  private async dispatch(): Promise<void> {
    let job = this.load();
    if (!job || this.dispatching || this.pendingOffers > 0) return;
    if (job.status !== 'searching' && job.status !== 'offered') return;
    this.dispatching = true;
    try {
      // Set before the calls below, so a failure or restart halfway is always retried.
      this.timers.set('dispatch', RETRY_MS);
      await this.timers.arm();
      const offered = this.sql.exec<{ provider_id: string }>('select provider_id from offers')
        .toArray().map((r) => r.provider_id);
      const candidates = await zoneIndex(this.env).candidates({
        pickup: job.pickup, service: job.service, needsFlatbed: job.needsFlatbed,
        exclude: [...offered, job.clientId],
      });
      const ranked = await rankByDrivingTime(this.env.GOOGLE_ROUTES_API_KEY, candidates, job.pickup);

      // The job may have been cancelled or timed out during the calls above.
      job = this.load()!;
      if (job.status !== 'searching' && job.status !== 'offered') return;
      const chosen = ranked.slice(0, job.sos ? 3 : 1);
      if (!chosen.length) {
        if (job.status === 'offered') this.move(job, 'searching', null);
      } else {
        job.round += 1;
        for (const c of chosen) {
          this.sql.exec(
            'insert into offers (provider_id, wave, sent_at, expires_at) values (?, ?, ?, ?)',
            c.id, job.round, Date.now(), Date.now() + OFFER_MS);
          this.timers.set('offer', OFFER_MS, c.id);
          this.push(c.id, 'provider', offerMessage(job.id, Date.now() + OFFER_MS));
        }
        this.timers.cancel('dispatch');
        this.move(job, 'offered', null);
      }
      await this.timers.arm();
    } catch (e) {
      console.error(`Search for job ${job!.id} failed; it will be retried`, e);
    } finally {
      this.dispatching = false;
    }
  }

  private async accept(providerId: string): Promise<Result> {
    const before = this.load()!;
    // A repeated tap must succeed, and must not release the claim it already holds.
    if (before.providerId === providerId && before.status === 'on_the_way') {
      return { ok: true, job: before };
    }
    if (before.status !== 'offered' || !this.liveOffer(providerId)) return fail('JOB_TAKEN');

    // If this object dies between the claim and the write below, the timer frees the provider.
    this.timers.set('reconcile', 30_000, providerId);
    await this.timers.arm();
    if (!(await zoneIndex(this.env).claim(providerId, before.id))) return fail('PROVIDER_UNAVAILABLE');

    const job = this.load()!;
    if (job.status !== 'offered' || !this.liveOffer(providerId)) {
      if (job.providerId === providerId) return { ok: true, job };
      await zoneIndex(this.env).release(providerId, job.id);
      return fail('JOB_TAKEN');
    }
    job.providerId = providerId;
    this.respond(providerId, 'accepted');
    this.closeOffers();
    this.timers.cancel('deadline');
    this.timers.cancel('dispatch');
    this.timers.cancel('reconcile', providerId);
    if (this.env.GOOGLE_ROUTES_API_KEY) this.timers.set('eta', 0);
    this.move(job, 'on_the_way', providerId);
    await this.timers.arm();
    await this.sync();
    return { ok: true, job: this.load()! };
  }

  /** `userId` is already authenticated; this decides what they may do to this job. */
  async act(userId: string, actor: JobActor, action: JobAction, input: ActionInput = {}): Promise<Result> {
    const job = this.load();
    if (!job) return fail('NOT_FOUND');
    if (actor === 'client' && userId !== job.clientId) return fail('FORBIDDEN');
    const isTow = job.service === 'tow';

    if (action === 'accept') return actor === 'provider' ? this.accept(userId) : fail('FORBIDDEN');
    if (action === 'decline') {
      if (actor !== 'provider' || !this.liveOffer(userId)) return fail('NOT_ALLOWED');
      this.respond(userId, 'declined');
      this.save(job, { type: 'declined', actor: userId });
      await this.timers.arm();
      await this.dispatch();
      await this.sync();
      return { ok: true, job: this.load()! };
    }
    if (actor === 'provider' && userId !== job.providerId) return fail('FORBIDDEN');

    // Apps resend actions on weak signal, so reaching the same state twice is fine.
    const repeated: Partial<Record<JobAction, JobStatus>> = {
      arrived: 'arrived', start: 'in_service', loaded: 'in_transit', complete: 'completed',
      cancel: actor === 'client' ? 'cancelled_by_client' : undefined,
    };
    if (job.status === repeated[action]) return { ok: true, job };
    if (!nextStatus(action, job.status, actor, isTow)) return fail('NOT_ALLOWED');

    if (action === 'arrived') {
      // The server's own position for the provider, not one sent with the action.
      const at = await zoneIndex(this.env).position(userId);
      if (!at || Date.now() - at.seenAt > FRESH_MS) return fail('NO_RECENT_LOCATION');
      if (distanceM(at, job.pickup) > ARRIVAL_RADIUS_M) return fail('TOO_FAR');
    }
    return this.apply(userId, actor, action, input);
  }

  /** Reads and writes without awaiting, so the check and the change are one step. */
  private async apply(
    userId: string, actor: JobActor, action: JobAction, input: ActionInput,
  ): Promise<Result> {
    const job = this.load()!;
    const to = nextStatus(action, job.status, actor, job.service === 'tow');
    if (!to || (actor === 'provider' && job.providerId !== userId)) return fail('NOT_ALLOWED');
    const assigned = job.providerId;

    if (action === 'complete') job.finalPrice = input.finalPrice ?? null;
    if (action === 'cancel') {
      job.cancelledBy = actor;
      job.cancelReason = input.reason ?? null;
    }

    if (to === 'cancelled_by_provider') {
      // Recorded, then searched again with a fresh time limit.
      this.save(job, { type: to, actor: userId });
      job.providerId = null;
      this.timers.set('deadline', NO_PROVIDER_MS);
      this.timers.set('dispatch', RETRY_MS);
      this.move(job, 'searching', null);
      this.push(job.clientId, 'client', statusMessage(job.id, 'searching', 'searching_again'));
      for (const ws of this.ctx.getWebSockets(userId)) ws.close(1000, 'removed');
    } else {
      this.move(job, to, userId);
    }
    if (to !== 'on_the_way') {
      this.timers.cancel('eta');
      this.ctx.storage.kv.delete('eta');
    }

    if (assigned && (FINAL.includes(to) || to === 'cancelled_by_provider')) {
      this.timers.set('release', 0, assigned);
    }
    if (FINAL.includes(to)) {
      this.closeOffers();
      this.timers.cancel('deadline');
      this.timers.cancel('dispatch');
    }
    await this.timers.arm();
    if (assigned) await this.release(assigned);
    if (to === 'cancelled_by_provider') await this.dispatch();
    await this.sync();
    return { ok: true, job: this.load()! };
  }

  /** Frees a provider who no longer holds this job. */
  private async release(providerId: string): Promise<void> {
    const job = this.load()!;
    if (job.providerId === providerId && !FINAL.includes(job.status)) return;
    await zoneIndex(this.env).release(providerId, job.id);
    this.timers.cancel('release', providerId);
    await this.timers.arm();
  }

  override async alarm(): Promise<void> {
    await this.timers.run(async (kind, ref) => {
      const job = this.load();
      if (!job) return;
      switch (kind) {
        case 'offer':
          this.respond(ref, 'expired');
          this.save(job);
          await this.dispatch();
          await this.sync();
          break;
        case 'dispatch':
          await this.dispatch();
          // Still nobody: keep looking until the deadline.
          if (this.load()!.status === 'searching') this.timers.set('dispatch', RETRY_MS);
          await this.sync();
          break;
        case 'deadline':
          if (job.status === 'searching' || job.status === 'offered') {
            this.closeOffers();
            this.timers.cancel('dispatch');
            this.move(job, 'no_provider_found', null);
            // M6 alerts the ops dashboard.
            console.warn(`No provider found for job ${job.id}`);
            await this.sync();
          }
          break;
        case 'release':
        case 'reconcile':
          await this.release(ref);
          break;
        case 'sync':
          await this.sync();
          break;
        case 'eta':
          await this.refreshEta();
          break;
      }
    });
  }

  /**
   * Marks the job as an SOS job, for the client or the assigned provider only. Later offers go
   * to three providers at once. Safe to repeat. Returns whether this user is part of the job.
   */
  flagSos(userId: string): boolean {
    const job = this.load();
    if (!job || FINAL.includes(job.status)) return false;
    if (userId !== job.clientId && userId !== job.providerId) return false;
    if (!job.sos) {
      job.sos = true;
      this.save(job, { type: 'sos', actor: userId });
      this.ctx.waitUntil(this.sync());
    }
    this.broadcast([job.clientId, job.providerId], {
      t: 'sos', by: userId === job.clientId ? 'client' : 'provider',
    });
    return true;
  }

  /** Copies the latest state to Postgres. Failures are retried by a timer. */
  private sync(): Promise<void> {
    // Chained, so an older copy can never overwrite a newer one.
    this.syncing = this.syncing.then(() => this.copyToPostgres());
    return this.syncing;
  }

  private async copyToPostgres(): Promise<void> {
    const job = this.load();
    if (!job) return;
    const offers = this.sql.exec<Offer>('select * from offers').toArray();
    const events = this.sql.exec<{ seq: number; type: string; actor: string | null; at: number }>(
      'select * from events').toArray();
    const when = (s: JobStatus) => (job.at[s] ? new Date(job.at[s]) : null);
    let db: ReturnType<typeof connect> | undefined;
    try {
      db = connect(this.env);
      await db.begin(async (tx) => {
        await tx`
          update jobs set status = ${job.status}, sos_flag = ${job.sos}, provider_id = ${job.providerId},
            final_price = ${job.finalPrice}, cancelled_by = ${job.cancelledBy},
            cancel_reason = ${job.cancelReason}, offered_at = ${when('offered')},
            accepted_at = ${when('on_the_way')}, arrived_at = ${when('arrived')},
            started_at = ${when('in_service')}, loaded_at = ${when('in_transit')},
            completed_at = ${when('completed')}, cancelled_at = ${when('cancelled_by_client')}
          where id = ${job.id}`;
        for (const o of offers) {
          await tx`
            insert into job_offers (job_id, provider_id, wave, sent_at, response, responded_at)
            values (${job.id}, ${o.provider_id}, ${o.wave}, ${new Date(o.sent_at)}, ${o.response},
              ${o.responded_at ? new Date(o.responded_at) : null})
            on conflict (job_id, provider_id, wave) do update set
              response = excluded.response, responded_at = excluded.responded_at`;
        }
        for (const e of events) {
          await tx`
            insert into job_events (job_id, seq, type, actor, created_at)
            values (${job.id}, ${e.seq}, ${e.type}, ${e.actor}, ${new Date(e.at)})
            on conflict (job_id, seq) do nothing`;
        }
      });
      // After the copy, so the job row exists. Repeating it adds nothing (one charge per job).
      if (job.status === 'completed' && job.providerId && job.finalPrice !== null) {
        await charge(db, this.env, { id: job.id, providerId: job.providerId, finalPrice: job.finalPrice });
      }
      this.timers.cancel('sync');
    } catch (e) {
      console.error(`Could not copy job ${job.id} to Postgres`, e);
      this.timers.set('sync', 5_000);
    } finally {
      await db?.end({ timeout: 1 });
      await this.timers.arm();
    }
  }
}
