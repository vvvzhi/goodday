import { Hono } from 'hono';
import { toEventDoc, toOverrideDoc, type EventRow, type OverrideRow } from '../db/rows';
import type { AppEnv } from '../env';
import { ApiError } from '../lib/errors';
import { parseBody, sendValidated } from '../lib/http';
import {
  devicesResponseSchema,
  eventDetailResponseSchema,
  eventsResponseSchema,
  patchMeRequestSchema,
  userDocSchema,
  type DeviceDoc,
  type UserDoc,
} from '../schemas';

const MAX_EVENT_LIMIT = 200;
const DEFAULT_EVENT_LIMIT = 100;

interface UserRow {
  id: string;
  email: string;
  display_name: string | null;
  default_timezone: string;
  created_at: number;
}

interface DeviceRow {
  id: string;
  name: string;
  platform: 'windows' | 'android';
  app_version: string | null;
  last_seen_at: number;
  created_at: number;
  revoked_at: number | null;
}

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
    revokedAt: row.revoked_at,
  };
}

/** Query ints here are optional, unlike the required-fallback helper in lib/http. */
function optionalInt(value: string | undefined, name: string, min: number, max: number): number | undefined {
  if (value === undefined || value === '') return undefined;
  if (!/^-?\d+$/.test(value)) throw ApiError.badRequest(`invalid_${name}`);
  const parsed = Number(value);
  if (!Number.isSafeInteger(parsed) || parsed < min || parsed > max) {
    throw ApiError.badRequest(`invalid_${name}`, { min, max });
  }
  return parsed;
}

function optionalBool(value: string | undefined, name: string): boolean | undefined {
  if (value === undefined || value === '') return undefined;
  if (value === 'true' || value === '1') return true;
  if (value === 'false' || value === '0') return false;
  throw ApiError.badRequest(`invalid_${name}`);
}

export const metaRoutes = new Hono<AppEnv>();

metaRoutes.get('/me', async (c) => {
  const row = await c.env.DB.prepare(
    'SELECT id, email, display_name, default_timezone, created_at FROM users WHERE id = ?',
  )
    .bind(c.get('userId'))
    .first<UserRow>();
  if (row === null) throw ApiError.unauthorized('user_not_found');
  return sendValidated(c, userDocSchema, userDoc(row));
});

/**
 * Profile edits are device-local concerns (they do not enter the sync stream), but the
 * server is the canonical copy so a second device sees the same defaults on login.
 */
metaRoutes.patch('/me', async (c) => {
  const body = await parseBody(c, patchMeRequestSchema);
  const userId = c.get('userId');
  const now = Date.now();

  const current = await c.env.DB.prepare(
    'SELECT id, email, display_name, default_timezone, created_at FROM users WHERE id = ?',
  )
    .bind(userId)
    .first<UserRow>();
  if (current === null) throw ApiError.unauthorized('user_not_found');

  const displayName = body.displayName === undefined ? current.display_name : body.displayName;
  const defaultTimezone = body.defaultTimezone ?? current.default_timezone;

  await c.env.DB.prepare('UPDATE users SET display_name = ?, default_timezone = ?, updated_at = ? WHERE id = ?')
    .bind(displayName, defaultTimezone, now, userId)
    .run();

  return sendValidated(c, userDocSchema, {
    id: current.id,
    email: current.email,
    displayName,
    defaultTimezone,
    createdAt: current.created_at,
  });
});

metaRoutes.get('/devices', async (c) => {
  const result = await c.env.DB.prepare(
    `SELECT id, name, platform, app_version, last_seen_at, created_at, revoked_at
     FROM devices
     WHERE user_id = ? AND revoked_at IS NULL
     ORDER BY last_seen_at DESC
     LIMIT 3`,
  )
    .bind(c.get('userId'))
    .all<DeviceRow>();

  return sendValidated(c, devicesResponseSchema, { devices: result.results.map(deviceDoc) });
});

/**
 * Revoking only clears `refresh_token_hash`; the row survives as a tombstone so the
 * device list stays explainable. No KV write is needed: without the hash the old
 * refresh token can never resolve to a device again.
 */
metaRoutes.delete('/devices/:deviceId', async (c) => {
  const deviceId = c.req.param('deviceId');
  if (deviceId.length === 0 || deviceId.length > 64) throw ApiError.badRequest('invalid_device_id');

  const now = Date.now();
  const row = await c.env.DB.prepare('SELECT id FROM devices WHERE id = ? AND user_id = ? AND revoked_at IS NULL')
    .bind(deviceId, c.get('userId'))
    .first<{ id: string }>();
  if (row === null) throw ApiError.notFound('device_not_found');

  await c.env.DB.prepare(
    'UPDATE devices SET revoked_at = ?, refresh_token_hash = NULL, refresh_expires_at = NULL, updated_at = ? WHERE id = ? AND user_id = ?',
  )
    .bind(now, now, deviceId, c.get('userId'))
    .run();

  return c.newResponse(null, 204);
});

/**
 * Read-only listing for cold recovery / debugging. Recurring masters are returned
 * unexpanded on purpose: expansion is a client-side, in-memory operation.
 */
metaRoutes.get('/events', async (c) => {
  const from = optionalInt(c.req.query('from'), 'from', 0, Number.MAX_SAFE_INTEGER);
  const to = optionalInt(c.req.query('to'), 'to', 0, Number.MAX_SAFE_INTEGER);
  const calendarId = c.req.query('calendarId');
  const includeDeleted = optionalBool(c.req.query('includeDeleted'), 'includeDeleted') ?? false;
  const limit = optionalInt(c.req.query('limit'), 'limit', 1, MAX_EVENT_LIMIT) ?? DEFAULT_EVENT_LIMIT;

  const where: string[] = ['user_id = ?'];
  const params: (string | number)[] = [c.get('userId')];
  if (!includeDeleted) where.push('deleted_at IS NULL');
  if (calendarId !== undefined && calendarId !== '') {
    if (calendarId.length > 64) throw ApiError.badRequest('invalid_calendar_id');
    where.push('calendar_id = ?');
    params.push(calendarId);
  }
  if (from !== undefined) {
    where.push('start_utc >= ?');
    params.push(from);
  }
  if (to !== undefined) {
    where.push('start_utc <= ?');
    params.push(to);
  }

  const sql = `SELECT * FROM events WHERE ${where.join(' AND ')} ORDER BY start_utc ASC, id ASC LIMIT ?`;
  const result = await c.env.DB.prepare(sql)
    .bind(...params, limit)
    .all<EventRow>();

  return sendValidated(c, eventsResponseSchema, { events: result.results.map(toEventDoc) });
});

metaRoutes.get('/events/:eventId', async (c) => {
  const eventId = c.req.param('eventId');
  if (eventId.length === 0 || eventId.length > 64) throw ApiError.badRequest('invalid_event_id');
  const userId = c.get('userId');

  const event = await c.env.DB.prepare('SELECT * FROM events WHERE id = ? AND user_id = ?')
    .bind(eventId, userId)
    .first<EventRow>();
  if (event === null) throw ApiError.notFound('event_not_found');

  const overrides = await c.env.DB.prepare(
    `SELECT * FROM event_overrides
     WHERE user_id = ? AND event_id = ? AND deleted_at IS NULL
     ORDER BY occurrence_start_utc ASC
     LIMIT 500`,
  )
    .bind(userId, eventId)
    .all<OverrideRow>();

  return sendValidated(c, eventDetailResponseSchema, {
    event: toEventDoc(event),
    overrides: overrides.results.map(toOverrideDoc),
  });
});
