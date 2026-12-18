import type postgres from 'postgres';
import type { AppEnv } from '../env';
import { zoneIndex } from './city';

/** Set by the owner in KV `CONFIG` under "commission". Development default: 0% and no limit. */
type Settings = { rateBp: number; limit: number };

export async function settings(env: AppEnv): Promise<Settings> {
  const raw = await env.CONFIG.get<Partial<Settings>>('commission', 'json').catch(() => null);
  const ok = (n: unknown, max: number) => (Number.isInteger(n) && (n as number) >= 0 && (n as number) <= max);
  return {
    rateBp: ok(raw?.rateBp, 10_000) ? raw!.rateBp! : 0, // basis points: 1000 = 10%
    limit: ok(raw?.limit, 2_000_000_000) ? raw!.limit! : 0, // 0 = no limit
  };
}

export async function balance(sql: postgres.Sql, providerId: string): Promise<number> {
  const [row] = await sql<{ owed: number }[]>`
    select coalesce(sum(case type when 'charge' then amount else -amount end), 0)::int as owed
    from commission_ledger where provider_id = ${providerId}`;
  return row!.owed;
}

/**
 * Adds the charge for a completed cash job. Safe to repeat: one charge per job.
 * Returns the provider's balance afterwards.
 */
export async function charge(
  sql: postgres.Sql, env: AppEnv, job: { id: string; providerId: string; finalPrice: number },
): Promise<void> {
  const { rateBp } = await settings(env);
  const amount = Math.round((job.finalPrice * rateBp) / 10_000);
  await sql`
    insert into commission_ledger (provider_id, job_id, type, amount)
    values (${job.providerId}, ${job.id}, 'charge', ${amount})
    on conflict (job_id, type) do nothing`;
  await enforce(sql, env, job.providerId);
}

/**
 * Suspends a provider whose unpaid balance passes the limit, and lifts it once they are back
 * under. A job in progress is not affected: removing from ZoneIndex keeps the job claim.
 */
export async function enforce(sql: postgres.Sql, env: AppEnv, providerId: string): Promise<void> {
  const { limit } = await settings(env);
  const over = limit > 0 && (await balance(sql, providerId)) > limit;
  const [row] = await sql<{ suspended: boolean }[]>`
    update providers set suspended = ${over} where user_id = ${providerId} and suspended != ${over}
    returning suspended`;
  if (row?.suspended) await zoneIndex(env).remove(providerId);
}
