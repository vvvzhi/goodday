import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { signAccessToken } from '../src/lib/jwt';
import {
  ALLOWED_ORIGIN,
  PASSWORD,
  createHarness,
  device,
  readJson,
  register,
  type Credentials,
  type Harness,
} from './harness';

let harness: Harness;

beforeAll(async () => {
  harness = await createHarness();
});

afterAll(async () => {
  await harness.dispose();
});

beforeEach(async () => {
  await harness.reset();
});

describe('GET /v1/health', () => {
  it('is public and carries the server clock header', async () => {
    const response = await harness.fetch('/v1/health');
    expect(response.status).toBe(200);
    const body = await readJson<{ status: string; serverTime: number }>(response);
    expect(body.status).toBe('ok');
    expect(Number.isSafeInteger(body.serverTime)).toBe(true);
    // The client subtracts this from its own clock to detect skew.
    expect(Number(response.headers.get('x-server-time'))).toBeGreaterThan(0);
  });
});

describe('POST /v1/auth/register', () => {
  it('creates the user + device and returns a usable access token', async () => {
    const creds = await register(harness, device('dev-register-0001'));

    expect(creds.userId).toMatch(/^[0-9a-f-]{36}$/);
    expect(creds.deviceId).toBe('dev-register-0001');

    const me = await harness.fetch('/v1/me', { token: creds.accessToken });
    expect(me.status).toBe(200);
    const body = await readJson<{ email: string; defaultTimezone: string }>(me);
    expect(body.email).toBe(creds.email);
    expect(body.defaultTimezone).toBe('Asia/Shanghai');
  });

  it('normalises the email to lower case', async () => {
    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: 'Mixed.Case@Example.COM',
        password: PASSWORD,
        device: { id: 'dev-email-case-01', name: 'pc', platform: 'windows' },
      }),
    });
    expect(response.status).toBe(201);
    const body = await readJson<{ user: { email: string } }>(response);
    expect(body.user.email).toBe('mixed.case@example.com');
  });

  it('rejects a duplicate email with 409 email_taken', async () => {
    await register(harness, device('dev-dup-a-0001'), 'dup@example.com');

    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: 'dup@example.com',
        password: PASSWORD,
        device: { id: 'dev-dup-b-0001', name: 'pc', platform: 'windows' },
      }),
    });

    expect(response.status).toBe(409);
    expect((await readJson<{ code: string }>(response)).code).toBe('conflict');
  });

  it('rejects a device id already claimed by another account with device_id_taken', async () => {
    await register(harness, device('dev-shared-0001'), 'first@example.com');

    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: 'second@example.com',
        password: PASSWORD,
        device: { id: 'dev-shared-0001', name: 'pc', platform: 'windows' },
      }),
    });

    expect(response.status).toBe(409);
    // The message is what tells an operator this was an id collision, not an email clash.
    expect((await readJson<{ message: string }>(response)).message).toBe('device_id_taken');
  });

  it.each([
    ['short password', { password: 'short' }],
    ['malformed email', { email: 'not-an-email' }],
    ['unknown platform', { device: { id: 'dev-bad-plat-1', name: 'pc', platform: 'linux' } }],
    ['missing device', { device: undefined }],
  ])('answers 400 validation_failed for %s', async (_label, patch) => {
    const payload: Record<string, unknown> = {
      email: 'valid@example.com',
      password: PASSWORD,
      device: { id: 'dev-valid-0001', name: 'pc', platform: 'windows' },
      ...patch,
    };
    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(payload),
    });

    expect(response.status).toBe(400);
    const body = await readJson<{ code: string; details?: { issues: unknown[] } }>(response);
    expect(body.code).toBe('bad_request');
    expect(body.details?.issues.length).toBeGreaterThan(0);
  });

  it('answers 400 invalid_json when the body is not JSON', async () => {
    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: '{not json',
    });
    expect(response.status).toBe(400);
    expect((await readJson<{ message: string }>(response)).message).toBe('invalid_json');
  });

  it('rejects unknown payload keys instead of ignoring them', async () => {
    // `.strict()` matters: a typo like `defaultTimeZone` must not be silently dropped.
    const response = await harness.fetch('/v1/auth/register', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: 'typo@example.com',
        password: PASSWORD,
        device: { id: 'dev-typo-0001', name: 'pc', platform: 'windows' },
        defaultTimeZone: 'Asia/Shanghai',
      }),
    });
    expect(response.status).toBe(400);
  });
});

describe('POST /v1/auth/login', () => {
  let creds: Credentials;

  beforeEach(async () => {
    creds = await register(harness, device('dev-login-0001'));
  });

  it('returns the same user and reconciles the existing device row', async () => {
    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: creds.email,
        password: PASSWORD,
        device: { id: 'dev-login-0001', name: 'renamed-pc', platform: 'windows' },
      }),
    });

    expect(response.status).toBe(200);
    const body = await readJson<{
      user: { id: string };
      device: { id: string; name: string };
      refreshToken: string;
    }>(response);
    expect(body.user.id).toBe(creds.userId);
    expect(body.device.id).toBe('dev-login-0001');
    // A re-login refreshes the device metadata instead of inserting a second slot.
    expect(body.device.name).toBe('renamed-pc');
    expect(body.refreshToken).not.toBe(creds.refreshToken);
  });

  it('answers 401 invalid_credentials for a wrong password', async () => {
    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: creds.email,
        password: 'definitely-not-the-password',
        device: { id: 'dev-login-0001', name: 'pc', platform: 'windows' },
      }),
    });
    expect(response.status).toBe(401);
    expect((await readJson<{ message: string }>(response)).message).toBe('invalid_credentials');
  });

  it('answers 401 for an unknown email without leaking whether it exists', async () => {
    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: 'nobody@example.com',
        password: PASSWORD,
        device: { id: 'dev-nobody-0001', name: 'pc', platform: 'windows' },
      }),
    });
    expect(response.status).toBe(401);
    expect((await readJson<{ message: string }>(response)).message).toBe('invalid_credentials');
  });

  it('answers 409 device_id_taken when another account owns the device id', async () => {
    const other = await register(harness, device('dev-other-acct-1'), 'other@example.com');

    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: creds.email,
        password: PASSWORD,
        device: { id: other.deviceId, name: 'pc', platform: 'windows' },
      }),
    });

    expect(response.status).toBe(409);
    expect((await readJson<{ message: string }>(response)).message).toBe('device_id_taken');
  });
});

describe('POST /v1/auth/refresh', () => {
  it('rotates the refresh token and blacklists the old one', async () => {
    const creds = await register(harness, device('dev-rotate-0001'));

    const first = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(first.status).toBe(200);
    const rotated = await readJson<{ refreshToken: string; accessToken: string }>(first);
    expect(rotated.refreshToken).not.toBe(creds.refreshToken);

    // Replaying the consumed token must fail with the dedicated revoke code, so the
    // client knows to wipe its session rather than retry.
    const replay = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(replay.status).toBe(401);
    expect((await readJson<{ code: string }>(replay)).code).toBe('token_revoked');

    // The new token still works.
    const second = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: rotated.refreshToken }),
    });
    expect(second.status).toBe(200);
  });

  it('answers 401 token_invalid for a token that never existed', async () => {
    const response = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: 'a'.repeat(43) }),
    });
    expect(response.status).toBe(401);
    expect((await readJson<{ code: string }>(response)).code).toBe('token_invalid');
  });

  it('answers 401 token_expired once the stored expiry has passed', async () => {
    const creds = await register(harness, device('dev-expired-0001'));

    // Move the row's expiry into the past instead of waiting 30 days.
    const past = Date.now() - 1000;
    await harness.db
      .prepare('UPDATE devices SET refresh_expires_at = ? WHERE id = ?')
      .bind(past, creds.deviceId)
      .run();

    const response = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(response.status).toBe(401);
    expect((await readJson<{ code: string }>(response)).code).toBe('token_expired');
  });
});

describe('POST /v1/auth/logout', () => {
  it('requires a bearer token', async () => {
    const creds = await register(harness, device('dev-logout-a-1'));
    const response = await harness.fetch('/v1/auth/logout', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(response.status).toBe(401);
    expect((await readJson<{ message: string }>(response)).message).toBe('missing_bearer_token');
  });

  it('revokes the refresh token and answers 204 with no body', async () => {
    const creds = await register(harness, device('dev-logout-b-1'));

    const response = await harness.fetch('/v1/auth/logout', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(response.status).toBe(204);
    expect(await response.text()).toBe('');

    // After logout the refresh token is blacklisted, and the device row no longer
    // carries a hash, so there is no way back in with it.
    const refresh = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: creds.refreshToken }),
    });
    expect(refresh.status).toBe(401);
    expect((await readJson<{ code: string }>(refresh)).code).toBe('token_revoked');
  });

  it('is idempotent: logging out twice still answers 204', async () => {
    const creds = await register(harness, device('dev-logout-c-1'));
    const body = JSON.stringify({ refreshToken: creds.refreshToken });

    const first = await harness.fetch('/v1/auth/logout', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body,
    });
    const second = await harness.fetch('/v1/auth/logout', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body,
    });
    expect(first.status).toBe(204);
    expect(second.status).toBe(204);
  });
});

describe('bearer token handling', () => {
  it('rejects a missing Authorization header with missing_bearer_token', async () => {
    const response = await harness.fetch('/v1/me');
    expect(response.status).toBe(401);
    const body = await readJson<{ code: string; message: string }>(response);
    expect(body.code).toBe('unauthorized');
    expect(body.message).toBe('missing_bearer_token');
  });

  it('rejects a non-bearer scheme', async () => {
    const response = await harness.fetch('/v1/me', { headers: { authorization: 'Basic abc' } });
    expect(response.status).toBe(401);
    expect((await readJson<{ message: string }>(response)).message).toBe('missing_bearer_token');
  });

  it('distinguishes forged (token_invalid) from expired (token_expired)', async () => {
    const creds = await register(harness, device('dev-token-0001'));

    const forged = await harness.fetch('/v1/me', { token: `${creds.accessToken}x` });
    expect(forged.status).toBe(401);
    expect((await readJson<{ code: string }>(forged)).code).toBe('token_invalid');

    // 1 hour in the past: valid signature, expired claim.
    const past = Math.floor(Date.now() / 1000) - 3600;
    const expired = await signAccessToken(harness.env, creds.userId, creds.deviceId, past);
    const response = await harness.fetch('/v1/me', { token: expired.token });
    expect(response.status).toBe(401);
    expect((await readJson<{ code: string }>(response)).code).toBe('token_expired');
  });

  it('rejects a token signed with a different secret', async () => {
    const creds = await register(harness, device('dev-token-0002'));
    const foreign = await signAccessToken(
      { ...harness.env, JWT_SECRET: 'a-completely-different-secret-value-32b' },
      creds.userId,
      creds.deviceId,
      Math.floor(Date.now() / 1000),
    );
    const response = await harness.fetch('/v1/me', { token: foreign.token });
    expect(response.status).toBe(401);
    expect((await readJson<{ code: string }>(response)).code).toBe('token_invalid');
  });
});

describe('CORS allowlist', () => {
  it('echoes an allowed origin', async () => {
    const response = await harness.fetch('/v1/health', {
      headers: { origin: ALLOWED_ORIGIN },
    });
    expect(response.status).toBe(200);
    expect(response.headers.get('access-control-allow-origin')).toBe(ALLOWED_ORIGIN);
  });

  it('sends no CORS headers for an unknown origin', async () => {
    const response = await harness.fetch('/v1/health', {
      headers: { origin: 'https://evil.example.com' },
    });
    expect(response.status).toBe(200);
    // No header at all: the browser blocks it, and we do not advertise the allowlist.
    expect(response.headers.get('access-control-allow-origin')).toBeNull();
  });

  it('answers the preflight for an allowed origin', async () => {
    const response = await harness.fetch('/v1/sync', {
      method: 'OPTIONS',
      headers: {
        origin: ALLOWED_ORIGIN,
        'access-control-request-method': 'POST',
        'access-control-request-headers': 'authorization,content-type',
      },
    });
    expect(response.status).toBeLessThan(300);
    expect(response.headers.get('access-control-allow-origin')).toBe(ALLOWED_ORIGIN);
    expect(response.headers.get('access-control-allow-methods')).toContain('POST');
    // `x-server-time` must be readable by the client or clock-skew detection breaks.
    expect(response.headers.get('access-control-expose-headers')).toContain('x-server-time');
  });
});

describe('error envelope', () => {
  it('answers an unknown route with 404 not_found', async () => {
    const response = await harness.fetch('/v1/does-not-exist', {
      token: (await register(harness, device('dev-404-0001'))).accessToken,
    });
    expect(response.status).toBe(404);
    const body = await readJson<{ code: string; message: string }>(response);
    expect(body.code).toBe('not_found');
    expect(body.message).toBe('route_not_found');
  });

  it('never leaks a non-object body: every error is { code, message }', async () => {
    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email: 'x@example.com' }),
    });
    expect(response.status).toBe(400);
    const body = await readJson<Record<string, unknown>>(response);
    expect(typeof body['code']).toBe('string');
    expect(typeof body['message']).toBe('string');
    expect(body['stack']).toBeUndefined();
  });
});
