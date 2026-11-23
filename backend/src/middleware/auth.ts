import type { MiddlewareHandler } from 'hono';
import type { AppEnv } from '../env';
import { ApiError } from '../lib/errors';
import { verifyAccessToken } from '../lib/jwt';

export const requireAuth: MiddlewareHandler<AppEnv> = async (c, next) => {
  const header = c.req.header('authorization');
  if (header === undefined || !header.toLowerCase().startsWith('bearer ')) {
    throw ApiError.unauthorized('missing_bearer_token');
  }
  const token = header.slice(7).trim();
  if (token.length === 0) throw ApiError.unauthorized('missing_bearer_token');

  const verified = await verifyAccessToken(c.env, token);
  c.set('userId', verified.userId);
  c.set('deviceId', verified.deviceId);
  await next();
};
