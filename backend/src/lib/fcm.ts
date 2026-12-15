/** Sending through Firebase Cloud Messaging's HTTP v1 API, signed with WebCrypto. */

export type ServiceAccount = { project_id: string; client_email: string; private_key: string };

/** The parts of an FCM message this app uses. The device token is added when sending. */
export type PushMessage = {
  data: Record<string, string>;
  notification?: { title: string; body: string };
  android: { priority: 'HIGH' | 'NORMAL'; ttl?: string };
  apns: { headers: Record<string, string>; payload: { aps: Record<string, unknown> } };
};

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

const cached = new Map<string, { token: string; expires: number }>();

const base64url = (data: ArrayBuffer | string) =>
  Buffer.from(typeof data === 'string' ? data : new Uint8Array(data)).toString('base64url');

async function signedJwt(account: ServiceAccount, now: number): Promise<string> {
  const der = Buffer.from(account.private_key.replace(/-----[^-]+-----|\s/g, ''), 'base64');
  const key = await crypto.subtle.importKey(
    'pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const unsigned = `${base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${base64url(
    JSON.stringify({ iss: account.client_email, scope: SCOPE, aud: TOKEN_URL, iat: now, exp: now + 3600 }),
  )}`;
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned));
  return `${unsigned}.${base64url(signature)}`;
}

async function accessToken(account: ServiceAccount, fetcher: typeof fetch): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const known = cached.get(account.client_email);
  if (known && known.expires > now + 60) return known.token;
  const res = await fetcher(TOKEN_URL, {
    method: 'POST',
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: await signedJwt(account, now),
    }),
    signal: AbortSignal.timeout(5000),
  });
  if (!res.ok) throw new Error(`FCM token ${res.status}`);
  const json = await res.json<{ access_token: string; expires_in: number }>();
  cached.set(account.client_email, { token: json.access_token, expires: now + json.expires_in });
  return json.access_token;
}

/** `gone` means the device no longer exists, so its token should be forgotten. */
export async function sendPush(
  account: ServiceAccount,
  deviceToken: string,
  message: PushMessage,
  fetcher: typeof fetch = fetch,
): Promise<'sent' | 'gone' | 'failed'> {
  const res = await fetcher(
    `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${await accessToken(account, fetcher)}`,
      },
      body: JSON.stringify({ message: { token: deviceToken, ...message } }),
      signal: AbortSignal.timeout(5000),
    },
  );
  if (res.ok) return 'sent';
  if (res.status === 404) return 'gone';
  console.error(`FCM send ${res.status}: ${await res.text()}`);
  return 'failed';
}
