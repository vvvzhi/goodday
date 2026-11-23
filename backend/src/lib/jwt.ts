import { SignJWT, jwtVerify } from 'jose';
import { ACCESS_TOKEN_TTL_SECONDS, type Env } from '../env';
import { ApiError } from './errors';

const ALG = 'HS256';
const encoder = new TextEncoder();

function key(secret: string): Uint8Array {
  return encoder.encode(secret);
}

export interface AccessToken {
  token: string;
  expiresAt: number;
}

export async function signAccessToken(env: Env, userId: string, deviceId: string, nowSeconds: number): Promise<AccessToken> {
  const expiresAtSeconds = nowSeconds + ACCESS_TOKEN_TTL_SECONDS;
  const token = await new SignJWT({ did: deviceId, typ: 'access' })
    .setProtectedHeader({ alg: ALG })
    .setSubject(userId)
    .setJti(crypto.randomUUID())
    .setIssuedAt(nowSeconds)
    .setExpirationTime(expiresAtSeconds)
    .sign(key(env.JWT_SECRET));
  return { token, expiresAt: expiresAtSeconds * 1000 };
}

export interface VerifiedAccessToken {
  userId: string;
  deviceId: string;
}

/**
 * Verifies a bearer token. Expiry and forgery are reported with distinct codes so the
 * client knows whether to refresh (expired) or bounce to login (invalid).
 */
export async function verifyAccessToken(env: Env, token: string): Promise<VerifiedAccessToken> {
  try {
    const { payload } = await jwtVerify(token, key(env.JWT_SECRET), { algorithms: [ALG] });
    const userId = payload.sub;
    const deviceId = payload['did'];
    const typ = payload['typ'];
    if (typeof userId !== 'string' || userId.length === 0) throw ApiError.unauthorized('token_invalid');
    if (typeof deviceId !== 'string' || deviceId.length === 0) throw ApiError.unauthorized('token_invalid');
    if (typ !== 'access') throw ApiError.unauthorized('token_invalid');
    return { userId, deviceId };
  } catch (error) {
    if (error instanceof ApiError) throw error;
    const code = (error as { code?: string }).code;
    if (code === 'ERR_JWT_EXPIRED') throw new ApiError('token_expired', 401, 'token_expired');
    throw new ApiError('token_invalid', 401, 'token_invalid');
  }
}
