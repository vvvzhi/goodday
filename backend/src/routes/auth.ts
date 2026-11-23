import { Hono } from 'hono';
import {
  MAX_DEVICES,
  PBKDF2_ITERATIONS,
  REFRESH_TOKEN_TTL_SECONDS,
  type AppEnv,
} from '../env';
import { bytesToBase64, pbkdf2Base64, randomBytes, randomToken, sha256Hex, verifyPassword } from '../lib/crypto';
import { ApiError } from '../lib/errors';
import { parseBody, sendValidated } from '../lib/http';
import { signAccessToken } from '../lib/jwt';
import {
  authTokensSchema,
  loginRequestSchema,
  logoutRequestSchema,
  refreshRequestSchema,
  registerRequestSchema,
  type DeviceDoc,
  type UserDoc,
} from '../schemas';

interface UserRow {
  id: string;
  email: string;
  password_hash: string;
  password_salt: string;
  kdf_iterations: number;
  display_name: string | null;
  default_timezone: string;
  created_at: number;
}

interface DeviceRow {
  id: string;
  name: string;
  platform: 'windows' | 'android';
  app_version: string | null;
  refresh_token_hash: string | null;
  refresh_expires_at: number | null;
  last_seen_at: number;
  created_at: number;
}

const BLACKLIST_PREFIX = 'rt:';
const BLACKLIST_MIN_TTL_SECONDS = 60;

function userDoc(row: UserRow): UserDoc {
  return {
    id: row.id,
    email: row.email,
    displayName: row.display_name,
    defaultTimezone: row.default_timezone,
    createdAt: row.created_at,
  };
}

function deviceDoc(row: DeviceRow): DeviceDoc {
  return {
    id: row.id,
    name: row.name,
    platform: row.platform,
    appVersion: row.app_version,
    lastSeenAt: row.last_seen_at,
    createdAt: row.created_at,
    revokedAt: null,
  };
}

/** Same-platform oldest first, then global LRU. Used when the 3rd slot is taken. */
function chooseEvictionVictim(devices: DeviceRow[], incomingPlatform: 'windows' | 'android'): DeviceRow | null {
  if (devices.length === 0) return null;
  const samePlatform = devices.find((device) => device.platform === incomingPlatform);
  return samePlatform ?? devices[0] ?? null;
}

async function blacklistRefreshToken(env: AppEnv['Bindings'], tokenHash: string, ttlSeconds: number): Promise<void> {
  const ttl = Math.max(BLACKLIST_MIN_TTL_SECONDS, Math.min(ttlSeconds, REFRESH_TOKEN_TTL_SECONDS));
  await env.KV.put(`${BLACKLIST_PREFIX}${tokenHash}`, '1', { expirationTtl: ttl });
}

const register = new Hono<AppEnv>();
const auth = new Hono<AppEnv>();

register.post('/register', async (c) => {
  const body = await parseBody(c, registerRequestSchema);
  const email = body.email.trim().toLowerCase();
  const db = c.env.DB;
  const now = Date.now();

  const existing = await db.prepare('SELECT id FROM users WHERE email = ?').bind(email).first<{ id: string }>();
  if (existing !== null) throw ApiError.conflict('email_taken');

  const deviceTaken = await db.prepare('SELECT id FROM devices WHERE id = ?').bind(body.device.id).first<{ id: string }>();
  if (deviceTaken !== null) throw ApiError.conflict('device_id_taken');

  const userId = crypto.randomUUID();
  const salt = randomBytes(16);
  const passwordHash = await pbkdf2Base64(body.password, salt, PBKDF2_ITERATIONS);
  const refreshToken = randomToken();
  const refreshTokenHash = await sha256Hex(refreshToken);
  const refreshExpiresAt = now + REFRESH_TOKEN_TTL_SECONDS * 1000;

  await db.batch([
    db
      .prepare(
        `INSERT INTO users (id, email, password_hash, password_salt, kdf, kdf_iterations, display_name,
           default_timezone, rev_counter, min_retained_rev, created_at, updated_at)
         VALUES (?, ?, ?, ?, 'PBKDF2-SHA256', ?, ?, ?, 0, 0, ?, ?)`,
      )
      .bind(
        userId,
        email,
        passwordHash,
        bytesToBase64(salt),
        PBKDF2_ITERATIONS,
        null,
        body.defaultTimezone ?? 'UTC',
        now,
        now,
      ),
    db
      .prepare(
        `INSERT INTO devices (id, user_id, name, platform, app_version, refresh_token_hash,
           refresh_expires_at, last_seen_at, revoked_at, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)`,
      )
      .bind(
        body.device.id,
        userId,
        body.device.name,
        body.device.platform,
        body.device.appVersion ?? null,
        refreshTokenHash,
        refreshExpiresAt,
        now,
        now,
        now,
      ),
  ]);

  const user: UserRow = {
    id: userId,
    email,
    password_hash: passwordHash,
    password_salt: '',
    kdf_iterations: PBKDF2_ITERATIONS,
    display_name: null,
    default_timezone: body.defaultTimezone ?? 'UTC',
    created_at: now,
  };
  const device: DeviceRow = {
    id: body.device.id,
    name: body.device.name,
    platform: body.device.platform,
    app_version: body.device.appVersion ?? null,
    refresh_token_hash: refreshTokenHash,
    refresh_expires_at: refreshExpiresAt,
    last_seen_at: now,
    created_at: now,
  };
  const access = await signAccessToken(c.env, userId, device.id, Math.floor(now / 1000));

  return sendValidated(
    c,
    authTokensSchema,
    {
      accessToken: access.token,
      refreshToken,
      accessExpiresAt: access.expiresAt,
      refreshExpiresAt,
      user: userDoc(user),
      device: deviceDoc(device),
    },
    201,
  );
});

auth.post('/login', async (c) => {
  const body = await parseBody(c, loginRequestSchema);
  const email = body.email.trim().toLowerCase();
  const db = c.env.DB;
  const now = Date.now();

  const user = await db.prepare('SELECT * FROM users WHERE email = ?').bind(email).first<UserRow>();
  if (user === null) throw ApiError.unauthorized('invalid_credentials');

  const passwordOk = await verifyPassword(body.password, user.password_salt, user.password_hash, user.kdf_iterations);
  if (!passwordOk) throw ApiError.unauthorized('invalid_credentials');

  // A device id is client-generated and globally unique; never let one account claim
  // another account's device id (the ON CONFLICT upsert below must not hijack it).
  const foreignDevice = await db
    .prepare('SELECT user_id FROM devices WHERE id = ?')
    .bind(body.device.id)
    .first<{ user_id: string }>();
  if (foreignDevice !== null && foreignDevice.user_id !== user.id) throw ApiError.conflict('device_id_taken');

  const active = await db
    .prepare(
      `SELECT id, name, platform, app_version, refresh_token_hash, refresh_expires_at, last_seen_at, created_at
       FROM devices WHERE user_id = ? AND revoked_at IS NULL ORDER BY last_seen_at ASC`,
    )
    .bind(user.id)
    .all<DeviceRow>();
  const devices = active.results;
  const existing = devices.find((device) => device.id === body.device.id) ?? null;
  const others = devices.filter((device) => device.id !== body.device.id);
  const victim = existing === null && others.length >= MAX_DEVICES ? chooseEvictionVictim(others, body.device.platform) : null;

  const refreshToken = randomToken();
  const refreshTokenHash = await sha256Hex(refreshToken);
  const refreshExpiresAt = now + REFRESH_TOKEN_TTL_SECONDS * 1000;
  const createdAt = existing?.created_at ?? now;

  const statements: D1PreparedStatement[] = [];
  if (victim !== null) {
    statements.push(
      db.prepare('UPDATE devices SET revoked_at = ?, refresh_token_hash = NULL, updated_at = ? WHERE id = ?').bind(now, now, victim.id),
    );
  }
  statements.push(
    db
      .prepare(
        `INSERT INTO devices (id, user_id, name, platform, app_version, refresh_token_hash,
           refresh_expires_at, last_seen_at, revoked_at, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)
         ON CONFLICT(id) DO UPDATE SET
           name = excluded.name,
           platform = excluded.platform,
           app_version = excluded.app_version,
           refresh_token_hash = excluded.refresh_token_hash,
           refresh_expires_at = excluded.refresh_expires_at,
           last_seen_at = excluded.last_seen_at,
           revoked_at = NULL,
           updated_at = excluded.updated_at`,
      )
      .bind(
        body.device.id,
        user.id,
        body.device.name,
        body.device.platform,
        body.device.appVersion ?? null,
        refreshTokenHash,
        refreshExpiresAt,
        now,
        createdAt,
        now,
      ),
  );
  await db.batch(statements);

  if (victim !== null && victim.refresh_token_hash !== null && victim.refresh_expires_at !== null) {
    const remaining = Math.floor((victim.refresh_expires_at - now) / 1000);
    await blacklistRefreshToken(c.env, victim.refresh_token_hash, remaining);
  }

  const device: DeviceRow = {
    id: body.device.id,
    name: body.device.name,
    platform: body.device.platform,
    app_version: body.device.appVersion ?? null,
    refresh_token_hash: refreshTokenHash,
    refresh_expires_at: refreshExpiresAt,
    last_seen_at: now,
    created_at: createdAt,
  };
  const access = await signAccessToken(c.env, user.id, device.id, Math.floor(now / 1000));

  return sendValidated(c, authTokensSchema, {
    accessToken: access.token,
    refreshToken,
    accessExpiresAt: access.expiresAt,
    refreshExpiresAt,
    user: userDoc(user),
    device: deviceDoc(device),
  });
});

auth.post('/refresh', async (c) => {
  const body = await parseBody(c, refreshRequestSchema);
  const db = c.env.DB;
  const now = Date.now();
  const tokenHash = await sha256Hex(body.refreshToken);

  const blacklisted = await c.env.KV.get(`${BLACKLIST_PREFIX}${tokenHash}`);
  if (blacklisted !== null) throw new ApiError('token_revoked', 401, 'token_revoked');

  const row = await db
    .prepare(
      `SELECT d.id, d.name, d.platform, d.app_version, d.refresh_expires_at, d.created_at,
              u.id AS user_id, u.email, u.display_name, u.default_timezone, u.created_at AS user_created_at
       FROM devices d JOIN users u ON u.id = d.user_id
       WHERE d.refresh_token_hash = ? AND d.revoked_at IS NULL`,
    )
    .bind(tokenHash)
    .first<{
      id: string;
      name: string;
      platform: 'windows' | 'android';
      app_version: string | null;
      refresh_expires_at: number | null;
      created_at: number;
      user_id: string;
      email: string;
      display_name: string | null;
      default_timezone: string;
      user_created_at: number;
    }>();
  if (row === null) throw new ApiError('token_invalid', 401, 'token_invalid');
  if (row.refresh_expires_at === null || row.refresh_expires_at <= now) {
    throw new ApiError('token_expired', 401, 'token_expired');
  }

  const newToken = randomToken();
  const newTokenHash = await sha256Hex(newToken);
  const newExpiresAt = now + REFRESH_TOKEN_TTL_SECONDS * 1000;
  await db
    .prepare('UPDATE devices SET refresh_token_hash = ?, refresh_expires_at = ?, last_seen_at = ?, updated_at = ? WHERE id = ?')
    .bind(newTokenHash, newExpiresAt, now, now, row.id)
    .run();

  await blacklistRefreshToken(c.env, tokenHash, Math.floor((row.refresh_expires_at - now) / 1000));

  const access = await signAccessToken(c.env, row.user_id, row.id, Math.floor(now / 1000));

  return sendValidated(c, authTokensSchema, {
    accessToken: access.token,
    refreshToken: newToken,
    accessExpiresAt: access.expiresAt,
    refreshExpiresAt: newExpiresAt,
    user: {
      id: row.user_id,
      email: row.email,
      displayName: row.display_name,
      defaultTimezone: row.default_timezone,
      createdAt: row.user_created_at,
    },
    device: {
      id: row.id,
      name: row.name,
      platform: row.platform,
      appVersion: row.app_version,
      lastSeenAt: now,
      createdAt: row.created_at,
      revokedAt: null,
    },
  });
});

auth.post('/logout', async (c) => {
  const body = await parseBody(c, logoutRequestSchema);
  const deviceId = c.get('deviceId');
  const userId = c.get('userId');
  const now = Date.now();
  const tokenHash = await sha256Hex(body.refreshToken);

  await c.env.DB.prepare(
    'UPDATE devices SET refresh_token_hash = NULL, refresh_expires_at = NULL, updated_at = ? WHERE id = ? AND user_id = ?',
  )
    .bind(now, deviceId, userId)
    .run();

  await blacklistRefreshToken(c.env, tokenHash, REFRESH_TOKEN_TTL_SECONDS);
  return c.newResponse(null, 204);
});

export const authRoutes = new Hono<AppEnv>();
authRoutes.route('/', register);
authRoutes.route('/', auth);
