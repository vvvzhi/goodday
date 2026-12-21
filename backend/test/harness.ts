import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Miniflare } from 'miniflare';
import app from '../src/index';
import type { Env } from '../src/env';

/**
 * Integration harness for the Worker.
 *
 * `@cloudflare/vitest-pool-workers` would be the canonical choice, but it needs a
 * working `workerd` binary whose postinstall is blocked here; Miniflare v3 ships the
 * same runtime APIs (real SQLite for D1, real KV semantics including `expirationTtl`)
 * and can be driven entirely from Node. We then hand the bindings to Hono's
 * `app.request(..., env)`, so the tests exercise the *whole* router: middleware order,
 * CORS, zod validation and the error envelope, not just the pure functions.
 */

export const TEST_JWT_SECRET = 'goodday-test-secret-that-is-long-enough-32b';
export const ALLOWED_ORIGIN = 'http://localhost:3000';

const MIGRATION_PATH = join(process.cwd(), 'migrations', '0001_init.sql');

/**
 * Splits a D1 migration into single statements the way `wrangler d1 migrations apply`
 * does, while respecting single-quoted string literals and `--` line comments.
 * `db.exec()` cannot be used instead: D1 rejects a script whose first line is a
 * comment ("SQL code did not contain a statement").
 */
export function splitStatements(sql: string): string[] {
  const statements: string[] = [];
  let current = '';
  let inString = false;

  for (let i = 0; i < sql.length; i += 1) {
    const char = sql[i];
    if (inString) {
      current += char;
      if (char === "'") {
        // ``''`` is an escaped quote, not the end of the literal.
        if (sql[i + 1] === "'") {
          current += "'";
          i += 1;
        } else {
          inString = false;
        }
      }
      continue;
    }
    if (char === "'") {
      inString = true;
      current += char;
      continue;
    }
    if (char === '-' && sql[i + 1] === '-') {
      while (i < sql.length && sql[i] !== '\n') i += 1;
      current += '\n';
      continue;
    }
    if (char === ';') {
      const trimmed = current.trim();
      if (trimmed.length > 0) statements.push(`${trimmed};`);
      current = '';
      continue;
    }
    current += char;
  }

  const tail = current.trim();
  if (tail.length > 0) statements.push(`${tail};`);
  return statements;
}

/** Children first, so `DELETE` works regardless of FK enforcement. */
const RESET_SQL = [
  'DELETE FROM change_log',
  'DELETE FROM applied_ops',
  'DELETE FROM event_overrides',
  'DELETE FROM events',
  'DELETE FROM tags',
  'DELETE FROM calendars',
  'DELETE FROM devices',
  'DELETE FROM users',
].map((statement) => `${statement};`);

export interface Harness {
  readonly env: Env;
  readonly db: D1Database;
  readonly kv: KVNamespace;
  /** Calls the Worker with optional bearer token. Never follows redirects. */
  fetch(path: string, init?: RequestInit & { token?: string }): Promise<Response>;
  /** Wipes every user row so each test starts from an empty database. */
  reset(): Promise<void>;
  dispose(): Promise<void>;
}

export async function createHarness(): Promise<Harness> {
  const mf = new Miniflare({
    modules: true,
    script: 'export default { fetch() { return new Response(null, { status: 501 }) } }',
    compatibilityDate: '2024-12-01',
    d1Databases: { DB: 'goodday-test' },
    kvNamespaces: { KV: 'goodday-test-kv' },
  });

  const db = (await mf.getD1Database('DB')) as unknown as D1Database;
  const kv = (await mf.getKVNamespace('KV')) as unknown as KVNamespace;

  const statements = splitStatements(readFileSync(MIGRATION_PATH, 'utf8'));
  if (statements.length === 0) throw new Error('migration produced no statements');
  await db.batch(statements.map((statement) => db.prepare(statement)));

  const env: Env = {
    DB: db,
    KV: kv,
    JWT_SECRET: TEST_JWT_SECRET,
    CORS_ORIGINS: `${ALLOWED_ORIGIN},http://127.0.0.1:8787`,
    ENVIRONMENT: 'development',
  };

  return {
    env,
    db,
    kv,
    async fetch(path, init = {}) {
      const { token, headers, ...rest } = init;
      const merged = new Headers(headers);
      if (token !== undefined) merged.set('authorization', `Bearer ${token}`);
      return app.request(`http://localhost${path}`, { ...rest, headers: merged }, env);
    },
    async reset() {
      await db.batch(RESET_SQL.map((statement) => db.prepare(statement)));
    },
    async dispose() {
      await mf.dispose();
    },
  };
}

/* --------------------------------------------------------------- fixtures */

export interface DeviceInput {
  id: string;
  name?: string;
  platform?: 'windows' | 'android';
}

export interface Credentials {
  email: string;
  password: string;
  userId: string;
  deviceId: string;
  accessToken: string;
  refreshToken: string;
}

export const PASSWORD = 'correct horse battery staple';

export function device(id: string, platform: 'windows' | 'android' = 'windows'): DeviceInput {
  return { id, name: `test-${platform}-${id.slice(-4)}`, platform };
}

export async function readJson<T = Record<string, unknown>>(response: Response): Promise<T> {
  return (await response.json()) as T;
}

export async function register(
  harness: Harness,
  identity: DeviceInput,
  email = `${identity.id}@example.com`,
): Promise<Credentials> {
  const response = await harness.fetch('/v1/auth/register', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      email,
      password: PASSWORD,
      device: { name: identity.name ?? identity.id, platform: identity.platform ?? 'windows', id: identity.id },
      defaultTimezone: 'Asia/Shanghai',
    }),
  });
  const body = await readJson<{
    accessToken: string;
    refreshToken: string;
    user: { id: string };
    device: { id: string };
  }>(response);
  if (response.status !== 201) {
    throw new Error(`register failed: ${response.status} ${JSON.stringify(body)}`);
  }
  return {
    email,
    password: PASSWORD,
    userId: body.user.id,
    deviceId: body.device.id,
    accessToken: body.accessToken,
    refreshToken: body.refreshToken,
  };
}

/** A complete, schema-valid calendar payload. */
export function calendarPayload(id: string, overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const now = Date.now();
  return {
    id,
    name: 'Work',
    color: '#2F6FEB',
    sortOrder: 0,
    isVisible: true,
    isDefault: false,
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

/** A complete, schema-valid event payload (calendar must exist). */
export function eventPayload(
  id: string,
  calendarId: string,
  overrides: Record<string, unknown> = {},
): Record<string, unknown> {
  const now = Date.now();
  return {
    id,
    calendarId,
    title: 'Standup',
    description: null,
    location: null,
    startUtc: now + 3_600_000,
    endUtc: now + 7_200_000,
    timezone: 'Asia/Shanghai',
    isAllDay: false,
    allDayStartDate: null,
    allDayEndDate: null,
    rrule: null,
    tagIds: [],
    reminders: [],
    status: 'confirmed',
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

export function op(
  clientOpId: string,
  entity: 'calendar' | 'event' | 'event_override' | 'tag',
  action: 'upsert' | 'delete',
  id: string,
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  return { clientOpId, entity, op: action, id, baseRev: null, clientUpdatedAt: Date.now(), ...extra };
}

export async function push(
  harness: Harness,
  token: string,
  deviceId: string,
  ops: Record<string, unknown>[],
  atomic = false,
): Promise<{
  status: number;
  body: {
    cursor?: number;
    committed?: boolean;
    results?: {
      clientOpId: string;
      status: string;
      rev: number | null;
      currentRev: number | null;
      reason: string | null;
    }[];
    code?: string;
  };
}> {
  const response = await harness.fetch('/v1/sync', {
    method: 'POST',
    token,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ deviceId, atomic, ops }),
  });
  return { status: response.status, body: await readJson(response) };
}

export async function pull(
  harness: Harness,
  token: string,
  since = 0,
  limit?: number,
): Promise<{
  status: number;
  body: {
    nextCursor?: number;
    hasMore?: boolean;
    oldestAvailableRev?: number;
    changes?: { entity: string; id: string; rev: number; deleted: boolean }[];
    code?: string;
  };
}> {
  const query = limit === undefined ? `since=${since}` : `since=${since}&limit=${limit}`;
  const response = await harness.fetch(`/v1/sync?${query}`, { token });
  return { status: response.status, body: await readJson(response) };
}
