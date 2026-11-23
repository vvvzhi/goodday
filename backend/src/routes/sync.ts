import { Hono } from 'hono';
import { pullChanges } from '../db/pull';
import { pushChanges } from '../db/push';
import { DEFAULT_PULL_LIMIT, MAX_PULL_LIMIT, type AppEnv } from '../env';
import { parseBody, queryInt, sendValidated } from '../lib/http';
import { pullResponseSchema, pushRequestSchema, pushResponseSchema } from '../schemas';

export const syncRoutes = new Hono<AppEnv>();

/**
 * Incremental pull: one change_log range scan, at most four detail queries.
 * An empty page returns the incoming `since` as `nextCursor` (never 0).
 */
syncRoutes.get('/sync', async (c) => {
  const since = queryInt(c.req.query('since'), {
    name: 'since',
    min: 0,
    max: Number.MAX_SAFE_INTEGER,
    fallback: 0,
  });
  const limit = queryInt(c.req.query('limit'), {
    name: 'limit',
    min: 1,
    max: MAX_PULL_LIMIT,
    fallback: DEFAULT_PULL_LIMIT,
  });

  const result = await pullChanges(c.env.DB, c.get('userId'), since, limit);

  return sendValidated(c, pullResponseSchema, {
    nextCursor: result.nextCursor,
    hasMore: result.hasMore,
    oldestAvailableRev: result.oldestAvailableRev,
    serverTime: Date.now(),
    changes: result.changes,
  });
});

/**
 * Batch push: per-op idempotency (`clientOpId`) + optimistic concurrency (`baseRev`).
 * All writes for the accepted ops land in a single `db.batch()` transaction.
 */
syncRoutes.post('/sync', async (c) => {
  const body = await parseBody(c, pushRequestSchema);
  const outcome = await pushChanges(c.env, c.get('userId'), body);

  return sendValidated(c, pushResponseSchema, {
    cursor: outcome.cursor,
    serverTime: Date.now(),
    committed: outcome.committed,
    results: outcome.results,
  });
});
