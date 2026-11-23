import type { MiddlewareHandler } from 'hono';
import type { AppEnv } from '../env';
import { ApiError } from '../lib/errors';

/**
 * Rejects oversized request bodies before they are parsed.
 *
 * `content-length` is checked first (cheap, no body read). Browsers and dio always
 * send it; if it is missing we clone the stream and measure, so an attacker cannot
 * bypass the limit by omitting the header.
 */
export function limitBody(maxBytes: number): MiddlewareHandler<AppEnv> {
  return async (c, next) => {
    const header = c.req.header('content-length');
    if (header !== undefined) {
      const declared = Number(header);
      if (!Number.isFinite(declared) || declared < 0) throw ApiError.badRequest('invalid_content_length');
      if (declared > maxBytes) throw ApiError.payloadTooLarge(`body_limit_${maxBytes}`);
    } else {
      const measured = (await c.req.raw.clone().arrayBuffer()).byteLength;
      if (measured > maxBytes) throw ApiError.payloadTooLarge(`body_limit_${maxBytes}`);
    }
    await next();
  };
}
