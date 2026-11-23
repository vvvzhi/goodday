import type { Context } from 'hono';
import type { z } from 'zod';
import type { AppEnv } from '../env';
import { ApiError } from './errors';

const MAX_MESSAGE_LENGTH = 300;

export function nowMs(): number {
  return Date.now();
}

/** Writes a JSON response. `status` is narrowed to satisfy Hono's StatusCode typing. */
export function sendJson(c: Context<AppEnv>, body: unknown, status = 200): Response {
  return c.newResponse(JSON.stringify(body), status as unknown as 200, {
    'content-type': 'application/json; charset=utf-8',
  });
}

/**
 * Serializes an outgoing payload only after Zod has validated it, so a handler can
 * never leak an unexpected shape (requirement: "出参用 Zod 校验后再序列化").
 */
export function sendValidated<TOut>(c: Context<AppEnv>, schema: z.ZodType<TOut>, data: unknown, status = 200): Response {
  const parsed = schema.safeParse(data);
  if (!parsed.success) {
    throw new ApiError('internal', 500, 'response_schema_mismatch', { issues: parsed.error.issues.slice(0, 5) });
  }
  return sendJson(c, parsed.data, status);
}

export async function parseBody<S extends z.ZodTypeAny>(c: Context<AppEnv>, schema: S): Promise<z.infer<S>> {
  let raw: unknown;
  try {
    raw = await c.req.json();
  } catch {
    throw ApiError.badRequest('invalid_json');
  }
  const parsed = schema.safeParse(raw);
  if (!parsed.success) {
    throw ApiError.badRequest('validation_failed', {
      issues: parsed.error.issues.slice(0, 10).map((issue) => ({
        path: issue.path.join('.'),
        message: issue.message.slice(0, MAX_MESSAGE_LENGTH),
      })),
    });
  }
  return parsed.data;
}

/** Parses an integer query param with bounds, returning `fallback` when absent. */
export function queryInt(
  value: string | undefined,
  options: { min: number; max: number; fallback: number; name: string },
): number {
  if (value === undefined || value === '') return options.fallback;
  if (!/^-?\d+$/.test(value)) throw ApiError.badRequest(`invalid_${options.name}`);
  const parsed = Number(value);
  if (!Number.isSafeInteger(parsed) || parsed < options.min || parsed > options.max) {
    throw ApiError.badRequest(`invalid_${options.name}`, { min: options.min, max: options.max });
  }
  return parsed;
}
