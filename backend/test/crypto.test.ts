import { describe, expect, it } from 'vitest';
import {
  base64ToBytes,
  bytesToBase64,
  bytesToBase64Url,
  constantTimeEqual,
  pbkdf2Base64,
  randomBytes,
  randomToken,
  sha256Hex,
  verifyPassword,
} from '../src/lib/crypto';
import { signAccessToken, verifyAccessToken } from '../src/lib/jwt';
import { PBKDF2_ITERATIONS, type Env } from '../src/env';
import { ApiError } from '../src/lib/errors';

const env = { JWT_SECRET: 'test-secret-'.padEnd(48, 'x') } as unknown as Env;

describe('base64', () => {
  it('round-trips every tail length', () => {
    for (const length of [0, 1, 2, 3, 4, 15, 16, 32]) {
      const bytes = randomBytes(length);
      const back = base64ToBytes(bytesToBase64(bytes));
      expect([...back]).toEqual([...bytes]);
    }
  });

  it('url-safe variant has no padding or +/', () => {
    const encoded = bytesToBase64Url(randomBytes(32));
    expect(encoded).toMatch(/^[A-Za-z0-9_-]+$/);
    expect(encoded).toHaveLength(43);
  });
});

describe('sha256Hex', () => {
  it('matches the known vector for "abc"', async () => {
    expect(await sha256Hex('abc')).toBe('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  it('is 64 hex chars, as the devices CHECK constraint requires', async () => {
    const hash = await sha256Hex(randomToken());
    expect(hash).toHaveLength(64);
    expect(hash).toMatch(/^[0-9a-f]{64}$/);
  });
});

describe('password hashing', () => {
  it('stays within the Cloudflare Workers PBKDF2 iteration cap', () => {
    expect(PBKDF2_ITERATIONS).toBeGreaterThan(0);
    expect(PBKDF2_ITERATIONS).toBeLessThanOrEqual(100_000);
  });

  it('derives a verifiable PBKDF2-SHA256 hash', async () => {
    const salt = randomBytes(16);
    const hash = await pbkdf2Base64('correct horse battery staple', salt, 1000);
    expect(await verifyPassword('correct horse battery staple', bytesToBase64(salt), hash, 1000)).toBe(true);
    expect(await verifyPassword('wrong password', bytesToBase64(salt), hash, 1000)).toBe(false);
    expect(await verifyPassword('correct horse battery staple', bytesToBase64(salt), hash, 999)).toBe(false);
  });

  it('uses a distinct salt per registration', async () => {
    const a = await pbkdf2Base64('same-password', randomBytes(16), 1000);
    const b = await pbkdf2Base64('same-password', randomBytes(16), 1000);
    expect(a).not.toBe(b);
  });
});

describe('constantTimeEqual', () => {
  it('compares without leaking length', () => {
    expect(constantTimeEqual(new Uint8Array([1, 2, 3]), new Uint8Array([1, 2, 3]))).toBe(true);
    expect(constantTimeEqual(new Uint8Array([1, 2, 3]), new Uint8Array([1, 2, 4]))).toBe(false);
    expect(constantTimeEqual(new Uint8Array([1, 2]), new Uint8Array([1, 2, 3]))).toBe(false);
  });
});

describe('access tokens', () => {
  const nowSeconds = Math.floor(Date.now() / 1000);

  it('round-trips user and device claims', async () => {
    const issued = await signAccessToken(env, 'user-1', 'device-1', nowSeconds);
    expect(issued.expiresAt).toBe((nowSeconds + 15 * 60) * 1000);
    await expect(verifyAccessToken(env, issued.token)).resolves.toEqual({ userId: 'user-1', deviceId: 'device-1' });
  });

  it('reports forgery as token_invalid', async () => {
    await expect(verifyAccessToken(env, 'not.a.jwt')).rejects.toMatchObject({ code: 'token_invalid', status: 401 });
    const issued = await signAccessToken(env, 'user-1', 'device-1', nowSeconds);
    const other = { JWT_SECRET: 'a-different-secret-that-is-long-enough-32' } as unknown as Env;
    await expect(verifyAccessToken(other, issued.token)).rejects.toMatchObject({ code: 'token_invalid' });
  });

  it('reports expiry as token_expired so the client refreshes instead of logging in', async () => {
    const issued = await signAccessToken(env, 'user-1', 'device-1', nowSeconds - 16 * 60);
    const failure = await verifyAccessToken(env, issued.token).catch((error: unknown) => error);
    expect(failure).toBeInstanceOf(ApiError);
    expect(failure).toMatchObject({ code: 'token_expired', status: 401 });
  });

  it('issues a distinct jti per token', async () => {
    const a = await signAccessToken(env, 'user-1', 'device-1', nowSeconds);
    const b = await signAccessToken(env, 'user-1', 'device-1', nowSeconds);
    expect(a.token).not.toBe(b.token);
  });
});
