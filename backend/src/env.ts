export interface Env {
  DB: D1Database;
  KV: KVNamespace;
  JWT_SECRET: string;
  CORS_ORIGINS: string;
  ENVIRONMENT: string;
}

export interface Variables {
  userId: string;
  deviceId: string;
}

export type AppEnv = { Bindings: Env; Variables: Variables };

/** Synced entity types. Mirrors `EntityType` in openapi.yaml. */
export const ENTITY_TYPES = ['calendar', 'event', 'event_override', 'tag'] as const;
export type EntityType = (typeof ENTITY_TYPES)[number];

export const ACCESS_TOKEN_TTL_SECONDS = 15 * 60;
export const REFRESH_TOKEN_TTL_SECONDS = 30 * 24 * 60 * 60;
export const MAX_DEVICES = 3;
export const MAX_OPS_PER_PUSH = 200;
export const MAX_PULL_LIMIT = 1000;
export const DEFAULT_PULL_LIMIT = 200;
export const MAX_BODY_BYTES = 256 * 1024;
// Cloudflare Workers WebCrypto rejects PBKDF2 above 100,000 iterations
// (NotSupportedError), which surfaces as a 500 on register/login. Local workerd
// and Node do not enforce the cap, so tests cannot catch it. Keep at the limit.
export const PBKDF2_ITERATIONS = 100_000;

/** change_log retention: rows older than this may be pruned after min_retained_rev advances. */
export const CHANGE_LOG_RETENTION_MS = 180 * 24 * 60 * 60 * 1000;
/** applied_ops retention: idempotency replay window. */
export const APPLIED_OPS_RETENTION_MS = 30 * 24 * 60 * 60 * 1000;
/** Lazy pruning throttle: at most once per this interval per user per isolate. */
export const RETENTION_PRUNE_INTERVAL_MS = 6 * 60 * 60 * 1000;
