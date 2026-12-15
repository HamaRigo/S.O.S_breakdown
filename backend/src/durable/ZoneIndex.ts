import { DurableObject } from 'cloudflare:workers';
import type { AppEnv } from '../env';
import { distanceM, type Point } from '../lib/geo';

export const FRESH_MS = 150_000;
export const OFFLINE_MS = 180_000;
const RADII_M = [5_000, 10_000, 20_000];

export type ProviderInfo = { services: string[]; truckType: string };
export type Candidate = Point & { id: string };
export type CandidateQuery = {
  pickup: Point;
  service: string;
  needsFlatbed: boolean;
  exclude: string[];
};
export type Position = Point & { seenAt: number };

type Row = {
  id: string; lat: number; lng: number; services: string; truck_type: string;
};

/**
 * One per city: live positions and job claims of providers. Every method runs its SQL
 * without awaiting in between, so each call is a single atomic step.
 */
export class ZoneIndex extends DurableObject<AppEnv> {
  constructor(ctx: DurableObjectState, env: AppEnv) {
    super(ctx, env);
    ctx.storage.sql.exec(`create table if not exists providers (
      id text primary key, services text not null, truck_type text not null,
      online integer not null default 0, job_id text, lat real, lng real, seen_at integer)`);
  }

  private get sql() {
    return this.ctx.storage.sql;
  }

  /** The caller has checked that this provider is verified and not suspended. */
  goOnline(id: string, info: ProviderInfo, at: Point): void {
    this.sql.exec(
      `insert into providers (id, services, truck_type, online, lat, lng, seen_at)
       values (?, ?, ?, 1, ?, ?, ?)
       on conflict (id) do update set services = excluded.services,
         truck_type = excluded.truck_type, online = 1, lat = excluded.lat,
         lng = excluded.lng, seen_at = excluded.seen_at`,
      id, JSON.stringify(info.services), info.truckType, at.lat, at.lng, Date.now());
  }

  /** Returns false while the provider is on a job: they cannot drop it by going offline. */
  goOffline(id: string): boolean {
    if (this.jobOf(id)) return false;
    this.remove(id);
    return true;
  }

  /** Stops new offers, for example when approval is withdrawn. Keeps any job claim. */
  remove(id: string): void {
    this.sql.exec('update providers set online = 0 where id = ?', id);
  }

  /**
   * A location post or heartbeat. `online` false means the provider has to go online
   * again; `jobId` is the job this position belongs to, if any.
   */
  seen(id: string, at: Point): { online: boolean; jobId: string | null } {
    this.expire();
    this.sql.exec(
      'update providers set lat = ?, lng = ?, seen_at = ? where id = ? and (online = 1 or job_id is not null)',
      at.lat, at.lng, Date.now(), id);
    return { online: this.isOnline(id), jobId: this.jobOf(id) };
  }

  isOnline(id: string): boolean {
    this.expire();
    return this.sql.exec('select 1 from providers where id = ? and online = 1', id).toArray().length > 0;
  }

  position(id: string): Position | null {
    const [row] = this.sql.exec<{ lat: number; lng: number; seen_at: number }>(
      'select lat, lng, seen_at from providers where id = ? and lat is not null', id).toArray();
    return row ? { lat: row.lat, lng: row.lng, seenAt: row.seen_at } : null;
  }

  private expire(): void {
    this.sql.exec('update providers set online = 0 where seen_at < ?', Date.now() - OFFLINE_MS);
  }

  /** Up to ten providers in the smallest radius that has any, nearest first. */
  candidates(q: CandidateQuery): Candidate[] {
    this.expire();
    const rows = this.sql.exec<Row>(
      `select id, lat, lng, services, truck_type from providers
       where online = 1 and job_id is null and seen_at >= ?`, Date.now() - FRESH_MS).toArray();
    const exclude = new Set(q.exclude);
    const able = rows
      .filter((r) => !exclude.has(r.id))
      .filter((r) => (JSON.parse(r.services) as string[]).includes(q.service))
      .filter((r) => !(q.needsFlatbed && q.service === 'tow') || r.truck_type === 'flatbed')
      .map((r) => ({ id: r.id, lat: r.lat, lng: r.lng, m: distanceM(r, q.pickup) }))
      .sort((a, b) => a.m - b.m);
    for (const radius of RADII_M) {
      const inside = able.filter((c) => c.m <= radius);
      if (inside.length) return inside.slice(0, 10).map(({ id, lat, lng }) => ({ id, lat, lng }));
    }
    return [];
  }

  private jobOf(id: string): string | null {
    const [row] = this.sql.exec<{ job_id: string | null }>(
      'select job_id from providers where id = ?', id).toArray();
    return row?.job_id ?? null;
  }

  /** Golden rule 2: a provider holds one job at a time. Safe to repeat. */
  claim(id: string, jobId: string): boolean {
    this.expire();
    this.sql.exec(
      'update providers set job_id = ? where id = ? and online = 1 and job_id is null', jobId, id);
    return this.jobOf(id) === jobId;
  }

  /** Safe to repeat, and ignores a claim held by another job. */
  release(id: string, jobId: string): void {
    this.sql.exec('update providers set job_id = null where id = ? and job_id = ?', id, jobId);
  }
}
