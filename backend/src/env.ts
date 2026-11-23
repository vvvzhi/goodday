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
export const PBKDF2_ITERATIONS = 310_000;
