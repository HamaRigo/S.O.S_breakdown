import { env, exports } from 'cloudflare:workers';
import postgres from 'postgres';
import { afterAll, describe, expect, it, vi } from 'vitest';

const sql = postgres((env as unknown as { DATABASE_URL: string }).DATABASE_URL, { max: 1 });
afterAll(() => sql.end());

// Fresh numbers on every run, so reruns do not hit the send limits.
let counter = 0;
const newPhone = () => `+9${Date.now().toString().slice(-9)}${counter++}`;

async function call(method: string, path: string, token?: string, payload?: unknown) {
  const res = await exports.default.fetch(`https://api.test${path}`, {
    method,
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: payload === undefined ? undefined : JSON.stringify(payload),
  });
  const json = res.status === 204 ? null : await res.json<any>();
  return { status: res.status, json };
}

async function requestCode(phone: string): Promise<string> {
  const log = vi.spyOn(console, 'log').mockImplementation(() => {});
  const res = await call('POST', '/v1/auth/otp/request', undefined, { phone });
  const line = String(log.mock.calls.at(-1)?.[0] ?? '');
  log.mockRestore();
  expect(res.status).toBe(200);
  return line.match(/\d{6}$/)![0];
}

async function login(phone = newPhone()) {
  const code = await requestCode(phone);
  const res = await call('POST', '/v1/auth/otp/verify', undefined, { phone, code, lang: 'en' });
  expect(res.status).toBe(200);
  return { token: res.json.token as string, id: res.json.user.id as string, phone };
}

const car = { make: 'Toyota', model: 'Hilux', colour: 'white', plate: '12345' };
const application = { name: 'Sam Driver', services: ['tow'], truckType: 'flatbed', truckPlate: '9' };

describe('login', () => {
  it('creates a client and returns a working token', async () => {
    const user = await login();
    const res = await call('GET', '/v1/me', user.token);
    expect(res.json.user).toMatchObject({ phone: user.phone, roles: ['client'], lang: 'en' });
  });

  it('uses a code only once', async () => {
    const phone = newPhone();
    const code = await requestCode(phone);
    expect((await call('POST', '/v1/auth/otp/verify', undefined, { phone, code })).status).toBe(200);
    expect((await call('POST', '/v1/auth/otp/verify', undefined, { phone, code })).status).toBe(401);
  });

  it('locks a code after five wrong guesses', async () => {
    const phone = newPhone();
    const code = await requestCode(phone);
    const wrong = code === '000000' ? '111111' : '000000';
    for (let i = 0; i < 5; i++) {
      await call('POST', '/v1/auth/otp/verify', undefined, { phone, code: wrong });
    }
    expect((await call('POST', '/v1/auth/otp/verify', undefined, { phone, code })).status).toBe(401);
  });

  it('refuses a second code within a minute', async () => {
    const phone = newPhone();
    await requestCode(phone);
    const res = await call('POST', '/v1/auth/otp/request', undefined, { phone });
    expect(res.status).toBe(429);
  });

  it('rejects bad input and missing tokens', async () => {
    const bad = await call('POST', '/v1/auth/otp/request', undefined, { phone: '555' });
    expect(bad).toEqual({ status: 400, json: { error: 'INVALID_INPUT', field: 'phone' } });
    expect((await call('GET', '/v1/me')).status).toBe(401);
    expect((await call('GET', '/v1/me', 'nonsense')).status).toBe(401);
  });
});

describe('vehicles', () => {
  it('keeps each client to their own cars', async () => {
    const owner = await login();
    const other = await login();
    const created = await call('POST', '/v1/me/vehicles', owner.token, car);
    expect(created.status).toBe(201);
    const path = `/v1/me/vehicles/${created.json.id}`;

    expect((await call('GET', '/v1/me/vehicles', other.token)).json.items).toEqual([]);
    expect((await call('PATCH', path, other.token, car)).status).toBe(404);
    expect((await call('DELETE', path, other.token)).status).toBe(404);
    expect((await call('DELETE', path, owner.token)).status).toBe(204);
  });

  it('pages the list', async () => {
    const owner = await login();
    for (let i = 0; i < 3; i++) await call('POST', '/v1/me/vehicles', owner.token, car);
    const first = await call('GET', '/v1/me/vehicles?limit=2', owner.token);
    expect(first.json.items).toHaveLength(2);
    expect(first.json.nextOffset).toBe(2);
  });
});

describe('emergency contacts', () => {
  it('copies contacts to SosInbox and caps them at five', async () => {
    const user = await login();
    await call('PATCH', '/v1/me', user.token, { name: 'Lina Haddad' });
    for (let i = 0; i < 5; i++) {
      const res = await call('POST', '/v1/me/emergency-contacts', user.token, {
        name: `C${i}`, phone: `+9741234567${i}`,
      });
      expect(res.status).toBe(201);
    }
    const sixth = await call('POST', '/v1/me/emergency-contacts', user.token, {
      name: 'C5', phone: '+97412345675',
    });
    expect(sixth.status).toBe(409);

    const copy = await (env as any).SOS_INBOX.getByName('doha').getContacts(user.id);
    expect(copy.firstName).toBe('Lina');
    expect(copy.contacts).toHaveLength(5);
  });
});

describe('provider approval', () => {
  it('lets only ops approve, and resets approval when the truck changes', async () => {
    const driver = await login();
    const applied = await call('PUT', '/v1/providers/me', driver.token, application);
    expect(applied.json.provider.verified).toBe(false);

    const approve = `/admin/providers/${driver.id}/approval`;
    expect((await call('POST', approve, driver.token, { approved: true })).status).toBe(403);

    const ops = await login();
    await sql`update users set roles = array_append(roles, 'ops') where id = ${ops.id}`;
    expect((await call('POST', approve, ops.token, { approved: true })).status).toBe(200);
    expect((await call('GET', '/v1/providers/me', driver.token)).json.provider.verified).toBe(true);

    const same = await call('PUT', '/v1/providers/me', driver.token, application);
    expect(same.json.provider.verified).toBe(true);
    const changed = await call('PUT', '/v1/providers/me', driver.token, {
      ...application, truckPlate: '10',
    });
    expect(changed.json.provider.verified).toBe(false);
  });
});
