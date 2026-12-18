/** Bindings and secrets that `wrangler types` cannot see. */
export interface AppEnv extends Env {
  /** Set by `wrangler secret put`, or `.dev.vars` locally. */
  JWT_SECRET: string;
  /** Local development and tests. Production uses the HYPERDRIVE binding. */
  DATABASE_URL?: string;
  HYPERDRIVE?: { connectionString: string };
  /** "true" prints login codes to the log instead of sending an SMS. Never set in production. */
  SMS_DEV_LOG?: string;
  /** Without it, candidates are ranked by straight-line distance. */
  GOOGLE_ROUTES_API_KEY?: string;
  /** Without it, no push messages are sent. */
  FCM_SERVICE_ACCOUNT_JSON?: string;
  CITY?: string;
  /** Base of SOS share links. Defaults to the address the request came to. */
  PUBLIC_URL?: string;
}

export type User = {
  id: string;
  phone: string;
  name: string | null;
  lang: string;
  roles: string[];
};

export type AppContext = {
  Bindings: AppEnv;
  Variables: { sql: import('postgres').Sql; user: User; userId: string };
};
