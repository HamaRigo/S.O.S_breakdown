import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

// Tests use a real PostGIS. Run `pnpm db:migrate` against it first.
const DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? 'postgres://postgres:local@127.0.0.1:5432/postgres';

export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: './wrangler.jsonc' },
      miniflare: {
        bindings: { DATABASE_URL, JWT_SECRET: 'test-only-secret', SMS_DEV_LOG: 'true' },
      },
    }),
  ],
});
