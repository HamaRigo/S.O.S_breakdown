import { Hono } from 'hono';
import type { AppContext, User } from '../env';
import { signToken } from '../lib/auth';
import { body, invalid, oneOf, phone } from '../lib/input';
import { sendSms } from '../lib/sms';

const CODE_TTL = '5 minutes';
const RESEND_AFTER = '60 seconds';
const MAX_PER_HOUR = 5;
const MAX_ATTEMPTS = 5;

async function hashCode(secret: string, phoneNumber: string, code: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = await crypto.subtle.sign('HMAC', key, enc.encode(`${phoneNumber}:${code}`));
  return btoa(String.fromCharCode(...new Uint8Array(mac)));
}

function newCode(): string {
  // Rejection sampling keeps every six-digit code equally likely.
  const buf = new Uint32Array(1);
  do crypto.getRandomValues(buf);
  while (buf[0]! >= 4_294_000_000);
  return String(buf[0]! % 1_000_000).padStart(6, '0');
}

export const auth = new Hono<AppContext>();

auth.post('/otp/request', async (c) => {
  const number = phone((await body(c)).phone);
  if (!c.env.JWT_SECRET) return c.json({ error: 'AUTH_NOT_CONFIGURED' }, 503);
  const code = newCode();
  const hash = await hashCode(c.env.JWT_SECRET, number, code);

  // One statement, so parallel requests cannot get past the limits.
  const rows = await c.var.sql`
    insert into otp_codes as o (phone, code_hash, expires_at)
    values (${number}, ${hash}, now() + ${CODE_TTL}::interval)
    on conflict (phone) do update set
      code_hash = excluded.code_hash,
      expires_at = excluded.expires_at,
      attempts = 0,
      sent_count = case when o.window_start < now() - interval '1 hour' then 1
                        else o.sent_count + 1 end,
      window_start = case when o.window_start < now() - interval '1 hour' then now()
                          else o.window_start end,
      last_sent_at = now()
    where o.last_sent_at < now() - ${RESEND_AFTER}::interval
      and (o.sent_count < ${MAX_PER_HOUR} or o.window_start < now() - interval '1 hour')
    returning phone`;
  if (rows.length === 0) return c.json({ error: 'TOO_MANY_REQUESTS' }, 429);

  if (!(await sendSms(c.env, number, `Your Breakdown code is ${code}`))) {
    return c.json({ error: 'SMS_NOT_CONFIGURED' }, 503);
  }
  return c.json({ ok: true });
});

auth.post('/otp/verify', async (c) => {
  const input = await body(c);
  const number = phone(input.phone);
  if (typeof input.code !== 'string' || !/^\d{6}$/.test(input.code)) invalid('code');
  const lang = input.lang === undefined ? 'ar' : oneOf(input.lang, ['ar', 'en'], 'lang');
  if (!c.env.JWT_SECRET) return c.json({ error: 'AUTH_NOT_CONFIGURED' }, 503);
  const sql = c.var.sql;

  // Count the attempt before comparing, so guesses cannot run in parallel.
  const [row] = await sql<{ code_hash: string }[]>`
    update otp_codes set attempts = attempts + 1
    where phone = ${number} and code_hash is not null
      and expires_at > now() and attempts < ${MAX_ATTEMPTS}
    returning code_hash`;
  const hash = await hashCode(c.env.JWT_SECRET, number, input.code);
  if (!row || row.code_hash !== hash) return c.json({ error: 'INVALID_CODE' }, 401);

  // A code works once. The row stays so the hourly send limit still applies.
  const used = await sql`
    update otp_codes set code_hash = null where phone = ${number} and code_hash = ${hash}
    returning phone`;
  if (used.length === 0) return c.json({ error: 'INVALID_CODE' }, 401);

  const [user] = await sql<User[]>`
    insert into users (phone, lang) values (${number}, ${lang})
    on conflict (phone) do update set lang = excluded.lang
    returning id, phone, name, lang, roles`;
  return c.json({ token: await signToken(user!.id, c.env.JWT_SECRET), user });
});
