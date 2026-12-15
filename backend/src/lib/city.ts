import type { AppEnv } from '../env';

/** One launch city for now (AGENTS.md §14). */
const city = (env: AppEnv) => env.CITY ?? 'doha';

export const zoneIndex = (env: AppEnv) => env.ZONE_INDEX.getByName(city(env));
export const sosInbox = (env: AppEnv) => env.SOS_INBOX.getByName(city(env));
