import { generateKeyPairSync } from 'node:crypto';
import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

// Tests use a real PostGIS. Run `pnpm db:migrate` against it first.
const DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? 'postgres://postgres:local@127.0.0.1:5432/postgres';

// A throwaway key made for this run, so push messages can be signed. Google is faked.
const FCM_SERVICE_ACCOUNT_JSON = JSON.stringify({
  project_id: 'test',
  client_email: 'test@test.invalid',
  private_key: generateKeyPairSync('rsa', { modulusLength: 2048 })
    .privateKey.export({ type: 'pkcs8', format: 'pem' }),
});

export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: './wrangler.jsonc' },
      miniflare: {
        bindings: {
          DATABASE_URL, FCM_SERVICE_ACCOUNT_JSON, JWT_SECRET: 'test-only-secret', SMS_DEV_LOG: 'true',
        },
      },
    }),
  ],
});
