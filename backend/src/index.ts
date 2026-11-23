import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { HTTPException } from 'hono/http-exception';
import { MAX_BODY_BYTES, type AppEnv, type Env } from './env';
import { ApiError } from './lib/errors';
import { sendJson, sendValidated } from './lib/http';
import { limitBody } from './middleware/body';
import { requireAuth } from './middleware/auth';
import { authRoutes } from './routes/auth';
import { metaRoutes } from './routes/meta';
import { syncRoutes } from './routes/sync';
import { healthResponseSchema } from './schemas';

const app = new Hono<AppEnv>();

function allowedOrigins(env: Env): string[] {
  return env.CORS_ORIGINS.split(',')
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0);
}

/**
 * Strict CORS allowlist: an unknown Origin gets no CORS headers at all (the browser
 * then blocks the response). Non-browser clients send no Origin and are unaffected.
 */
app.use(
  '*',
  cors({
    origin: (origin, c) => (allowedOrigins(c.env).includes(origin) ? origin : undefined),
    allowMethods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
    allowHeaders: ['authorization', 'content-type'],
    exposeHeaders: ['x-server-time'],
    maxAge: 600,
  }),
);

/** Lets the client compute its clock offset without an extra round trip. */
app.use('*', async (c, next) => {
  c.header('x-server-time', String(Date.now()));
  await next();
});

app.get('/v1/health', (c) => sendValidated(c, healthResponseSchema, { status: 'ok', serverTime: Date.now() }));

// Public: register / login / refresh. Logout is the only auth endpoint needing a token.
app.use('/v1/auth/logout', requireAuth);
app.route('/v1/auth', authRoutes);

// Everything below /v1 requires a valid access token.
app.use('/v1/*', requireAuth);
app.use('/v1/sync', limitBody(MAX_BODY_BYTES));
app.route('/v1', syncRoutes);
app.route('/v1', metaRoutes);

app.notFound((c) => sendJson(c, { code: 'not_found', message: 'route_not_found' }, 404));

/**
 * Single error envelope: `{ code, message, details? }`. 401 bodies distinguish
 * `token_expired` (refresh) from `token_invalid` / `token_revoked` (re-login).
 */
app.onError((err, c) => {
  if (err instanceof ApiError) {
    return sendJson(c, err.toJSON(), err.status);
  }
  if (err instanceof HTTPException) {
    const code = err.status === 413 ? 'payload_too_large' : err.status === 401 ? 'unauthorized' : 'bad_request';
    return sendJson(c, { code, message: err.message || 'request_failed' }, err.status);
  }
  console.error('unhandled_error', err instanceof Error ? `${err.name}: ${err.message}` : 'unknown');
  return sendJson(c, { code: 'internal', message: 'internal_error' }, 500);
});

export default app;
