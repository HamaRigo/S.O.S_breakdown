import { DurableObject } from 'cloudflare:workers';
import type { AppEnv } from '../env';
import { connect } from '../lib/db';
import { sendSms } from '../lib/sms';

export type ContactCopy = {
  firstName: string | null;
  contacts: { name: string; phone: string }[];
};

export type AlertKind = 'button' | 'request_flag';
export type AlertStatus = 'open' | 'acknowledged' | 'resolved';

/** A share link works for this long, or until ops resolves the alert. */
export const SHARE_MS = 24 * 60 * 60 * 1000;
const NOTIFY_TIMEOUT_MS = 4_000;
const RETRY_BASE_MS = 5_000;
const RETRY_MAX_MS = 5 * 60_000;
const RETENTION_MS = 30 * 24 * 60 * 60 * 1000;
const MAX_OPS_SOCKETS = 50;

type Row = {
  id: string; user_id: string; job_id: string | null; kind: AlertKind; first_name: string | null;
  lat: number; lng: number; created_at: number; status: AlertStatus; handled_by: string | null;
  token: string; last_lat: number; last_lng: number; last_at: number;
  contacts_notified: number; version: number; synced_version: number;
};

/** What ops sees. The share token stays inside this object. */
export type OpsAlert = {
  id: string; userId: string; jobId: string | null; kind: AlertKind; firstName: string | null;
  lat: number; lng: number; lastLat: number; lastLng: number; lastAt: number;
  status: AlertStatus; handledBy: string | null; createdAt: number; contactsNotified: number;
};

export type RaiseInput = { userId: string; kind: AlertKind; lat: number; lng: number; baseUrl: string };
export type Raised = {
  id: string; shareUrl: string; expiresAt: number; contactsNotified: number; repeated: boolean;
};
export type SharedView = {
  state: 'live' | 'resolved' | 'expired';
  firstName: string | null; lat: number; lng: number; at: number;
};

const ops = (r: Row): OpsAlert => ({
  id: r.id, userId: r.user_id, jobId: r.job_id, kind: r.kind, firstName: r.first_name,
  lat: r.lat, lng: r.lng, lastLat: r.last_lat, lastLng: r.last_lng, lastAt: r.last_at,
  status: r.status, handledBy: r.handled_by, createdAt: r.created_at,
  contactsNotified: r.contacts_notified,
});

/** Resolves to `fallback` instead of waiting longer than `ms`. */
function within<T>(work: Promise<T>, ms: number, fallback: T): Promise<T> {
  let timer: ReturnType<typeof setTimeout>;
  const late = new Promise<T>((resolve) => { timer = setTimeout(() => resolve(fallback), ms); });
  return Promise.race([work, late]).finally(() => clearTimeout(timer));
}

function newToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/**
 * One per city. SOS must work while Postgres is down (golden rule 5), so this object never
 * reads Postgres to raise an alert: it logs first, then alarms ops and texts the contacts.
 * Postgres gets a copy afterwards, retried until it succeeds.
 */
export class SosInbox extends DurableObject<AppEnv> {
  constructor(ctx: DurableObjectState, env: AppEnv) {
    super(ctx, env);
    ctx.storage.sql.exec(`
      create table if not exists alerts (
        id text primary key, user_id text not null, job_id text, kind text not null,
        first_name text, lat real not null, lng real not null, created_at integer not null,
        status text not null, handled_by text, token text not null unique,
        last_lat real not null, last_lng real not null, last_at integer not null,
        contacts_notified integer not null default 0,
        version integer not null default 1, synced_version integer not null default 0);
      create index if not exists alerts_user on alerts (user_id, created_at)`);
  }

  private get sql() {
    return this.ctx.storage.sql;
  }

  // --- Emergency contact copies, written by the API whenever they change ---

  async setContacts(userId: string, copy: ContactCopy): Promise<void> {
    await this.ctx.storage.put(`contacts:${userId}`, copy);
  }

  async getContacts(userId: string): Promise<ContactCopy | null> {
    return (await this.ctx.storage.get<ContactCopy>(`contacts:${userId}`)) ?? null;
  }

  // --- Raising an alert (AGENTS.md §8, steps 1-3 and the start of 5) ---

  /**
   * Step 1 is synchronous: finding an open alert and inserting a new one happen with no
   * `await` between, so two taps at once make one alert. A repeat from the same user only
   * refreshes the position. It does not text the contacts a second time.
   */
  async raise(input: RaiseInput): Promise<Raised> {
    const now = Date.now();
    const open = this.sql.exec<Row>(
      `select * from alerts where user_id = ? and status != 'resolved' and created_at > ?
       order by created_at desc limit 1`, input.userId, now - SHARE_MS).toArray()[0];

    if (open) {
      this.sql.exec(
        'update alerts set last_lat = ?, last_lng = ?, last_at = ?, version = version + 1 where id = ?',
        input.lat, input.lng, now, open.id);
      this.afterChange(open.id, 'updated');
      return {
        id: open.id, shareUrl: `${input.baseUrl}/s/${open.token}`,
        expiresAt: open.created_at + SHARE_MS, contactsNotified: open.contacts_notified, repeated: true,
      };
    }

    const copy = this.ctx.storage.kv.get<ContactCopy>(`contacts:${input.userId}`);
    const id = crypto.randomUUID();
    const token = newToken();
    this.sql.exec(
      `insert into alerts (id, user_id, kind, first_name, lat, lng, created_at, status, token,
         last_lat, last_lng, last_at)
       values (?, ?, ?, ?, ?, ?, ?, 'open', ?, ?, ?, ?)`,
      id, input.userId, input.kind, copy?.firstName ?? null, input.lat, input.lng, now, token,
      input.lat, input.lng, now);
    const shareUrl = `${input.baseUrl}/s/${token}`;

    // Steps 2 and 3. Each is isolated, so one failing cannot stop the other.
    const [, notified] = await Promise.all([
      this.afterChange(id, 'raised'),
      within(this.textContacts(copy, shareUrl), NOTIFY_TIMEOUT_MS, 0),
    ]);
    if (notified) {
      this.sql.exec('update alerts set contacts_notified = ?, version = version + 1 where id = ?', notified, id);
      this.afterChange(id, 'updated');
    }
    this.purge(now);
    return { id, shareUrl, expiresAt: now + SHARE_MS, contactsNotified: notified, repeated: false };
  }

  /** Both languages in one message: the contact's language is not known. */
  private async textContacts(copy: ContactCopy | undefined, url: string): Promise<number> {
    if (!copy?.contacts.length) return 0;
    const who = copy.firstName;
    const text =
      `${who ?? 'Someone'} sent an SOS from the Breakdown app. Live location: ${url}\n` +
      `${who ?? 'شخص ما'} أرسل نداء استغاثة. الموقع: ${url}`;
    const sent = await Promise.allSettled(copy.contacts.map((c) => sendSms(this.env, c.phone, text)));
    return sent.filter((r) => r.status === 'fulfilled' && r.value).length;
  }

  /** Links the alert to its job once the job room has confirmed the user is part of it. */
  attachJob(id: string, jobId: string): void {
    const changed = this.sql.exec(
      'update alerts set job_id = ?, version = version + 1 where id = ? and (job_id is null or job_id != ?)',
      jobId, id, jobId).rowsWritten;
    if (changed) this.afterChange(id, 'updated');
  }

  /** The app posts here while the alert is open. Only the user who raised it may. */
  updateLocation(userId: string, id: string, lat: number, lng: number, ts: number): 'ok' | 'closed' | 'not_found' {
    const row = this.sql.exec<Row>('select * from alerts where id = ? and user_id = ?', id, userId).toArray()[0];
    if (!row) return 'not_found';
    if (row.status === 'resolved' || Date.now() > row.created_at + SHARE_MS) return 'closed';
    // A late batch from a weak connection must not move the dot backwards.
    if (ts > row.last_at) {
      this.sql.exec('update alerts set last_lat = ?, last_lng = ?, last_at = ?, version = version + 1 where id = ?',
        lat, lng, ts, id);
      this.afterChange(id, 'updated');
    }
    return 'ok';
  }

  // --- Ops ---

  list(status: AlertStatus | undefined, limit: number, offset: number): OpsAlert[] {
    const rows = status
      ? this.sql.exec<Row>('select * from alerts where status = ? order by created_at desc limit ? offset ?',
        status, limit, offset)
      : this.sql.exec<Row>('select * from alerts order by created_at desc limit ? offset ?', limit, offset);
    return rows.toArray().map(ops);
  }

  /** open → acknowledged → resolved. Resolving also ends the share link. Safe to repeat. */
  setStatus(id: string, status: 'acknowledged' | 'resolved', opsUserId: string): 'ok' | 'not_found' | 'conflict' {
    const row = this.sql.exec<Row>('select * from alerts where id = ?', id).toArray()[0];
    if (!row) return 'not_found';
    if (row.status === status) return 'ok';
    if (row.status === 'resolved' || (status === 'acknowledged' && row.status !== 'open')) return 'conflict';
    this.sql.exec('update alerts set status = ?, handled_by = ?, version = version + 1 where id = ?',
      status, opsUserId, id);
    this.afterChange(id, 'updated');
    return 'ok';
  }

  /** The ops alarm socket. The route has already checked the user is ops. */
  override async fetch(request: Request): Promise<Response> {
    if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return Response.json({ error: 'UPGRADE_REQUIRED' }, { status: 426 });
    }
    for (const old of this.ctx.getWebSockets('ops').slice(MAX_OPS_SOCKETS - 1)) old.close(1000, 'replaced');
    const [mine, theirs] = Object.values(new WebSocketPair()) as [WebSocket, WebSocket];
    this.ctx.acceptWebSocket(theirs, ['ops']);
    // Every new connection starts from the current open alarms, so ops just reconnect.
    theirs.send(JSON.stringify({ t: 'sos', event: 'snapshot', alerts: this.list('open', 100, 0) }));
    return new Response(null, { status: 101, webSocket: mine });
  }

  // --- The public page ---

  share(token: string): SharedView | null {
    const row = this.sql.exec<Row>('select * from alerts where token = ?', token).toArray()[0];
    if (!row) return null;
    const state = row.status === 'resolved' ? 'resolved'
      : Date.now() > row.created_at + SHARE_MS ? 'expired' : 'live';
    // An ended link shows nothing about where the person was.
    if (state !== 'live') return { state, firstName: null, lat: 0, lng: 0, at: row.last_at };
    return { state, firstName: row.first_name, lat: row.last_lat, lng: row.last_lng, at: row.last_at };
  }

  // --- Telling ops, and copying to Postgres ---

  private afterChange(id: string, event: 'raised' | 'updated'): void {
    const row = this.sql.exec<Row>('select * from alerts where id = ?', id).toArray()[0];
    if (row) {
      const message = JSON.stringify({ t: 'sos', event, alert: ops(row) });
      for (const ws of this.ctx.getWebSockets('ops')) {
        try { ws.send(message); } catch { /* closing: ops reconnect and get a snapshot */ }
      }
    }
    // Step 5 runs from the alarm, so it never delays or breaks the steps before it.
    this.ctx.waitUntil(this.scheduleSync(0));
  }

  private async scheduleSync(delayMs: number): Promise<void> {
    const due = Date.now() + delayMs;
    const current = await this.ctx.storage.getAlarm();
    if (current === null || current > due) await this.ctx.storage.setAlarm(due);
  }

  override async alarm(): Promise<void> {
    const failed = await this.copyToPostgres();
    if (failed) {
      const attempts = (this.ctx.storage.kv.get<number>('attempts') ?? 0) + 1;
      this.ctx.storage.kv.put('attempts', attempts);
      await this.scheduleSync(Math.min(RETRY_BASE_MS * 2 ** (attempts - 1), RETRY_MAX_MS));
    } else {
      this.ctx.storage.kv.delete('attempts');
    }
  }

  /** Returns true when something still needs another try. */
  private async copyToPostgres(): Promise<boolean> {
    const rows = this.sql.exec<Row>('select * from alerts where version > synced_version').toArray();
    if (!rows.length) return false;
    let failed = false;
    let db: ReturnType<typeof connect> | undefined;
    try {
      db = connect(this.env);
      for (const r of rows) {
        // One bad row must not hold back the others.
        try {
          await db`
            insert into sos_alerts (id, job_id, raised_by, location, status, handled_by, created_at)
            values (${r.id}, ${r.job_id}, ${r.user_id},
              st_setsrid(st_makepoint(${r.lng}, ${r.lat}), 4326)::geography,
              ${r.status}, ${r.handled_by}, ${new Date(r.created_at)})
            on conflict (id) do update set
              job_id = excluded.job_id, status = excluded.status, handled_by = excluded.handled_by`;
          // Recorded as the version we sent: a change made meanwhile stays unsynced.
          this.sql.exec('update alerts set synced_version = ? where id = ?', r.version, r.id);
        } catch (e) {
          failed = true;
          console.error(`Could not copy SOS alert ${r.id} to Postgres`, e);
        }
      }
    } catch (e) {
      failed = true;
      console.error('Could not reach Postgres for SOS copies', e);
    } finally {
      await db?.end({ timeout: 1 }).catch(() => {});
    }
    return failed;
  }

  /** Alerts that are over and safely copied do not need to stay here. */
  private purge(now: number): void {
    this.sql.exec(
      "delete from alerts where status = 'resolved' and version = synced_version and created_at < ?",
      now - RETENTION_MS);
  }
}
