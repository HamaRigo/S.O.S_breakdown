// Applies src/db/migrations/*.sql in order, once each. Usage: DATABASE_URL=... pnpm db:migrate
import { readdir, readFile } from 'node:fs/promises';
import postgres from 'postgres';

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is not set');
  process.exit(1);
}

const dir = new URL('../src/db/migrations/', import.meta.url);
const sql = postgres(url, { max: 1, onnotice: () => {} });

try {
  // Stops two deployments from migrating at the same time.
  await sql`select pg_advisory_lock(727274)`;
  await sql`create table if not exists schema_migrations (
    name text primary key, applied_at timestamptz not null default now())`;
  const done = new Set((await sql`select name from schema_migrations`).map((r) => r.name));

  for (const name of (await readdir(dir)).filter((f) => f.endsWith('.sql')).sort()) {
    if (done.has(name)) continue;
    const body = await readFile(new URL(name, dir), 'utf8');
    await sql.begin(async (tx) => {
      await tx.unsafe(body);
      await tx`insert into schema_migrations (name) values (${name})`;
    });
    console.log(`applied ${name}`);
  }
} finally {
  await sql.end();
}
