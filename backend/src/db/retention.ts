import type { D1Database } from '@cloudflare/workers-types';
import { APPLIED_OPS_RETENTION_MS, CHANGE_LOG_RETENTION_MS } from '../env';

/**
 * Prunes per-user sync logs that have outlived their retention window.
 *
 * - `change_log`: 180 days. Deleting it makes old cursors unrecoverable, so we
 *   also advance `users.min_retained_rev` to the highest deleted rev. The client
 *   already handles `409 cursor_too_old` by dropping local state and re-pulling
 *   from `since=0`.
 * - `applied_ops`: 30 days. It only serves `clientOpId` replay; after a month
 *   a repeated op may be re-applied and rejected on `baseRev`, which the client
 *   already treats as a normal conflict.
 *
 * This runs opportunistically (lazy, write-path) rather than on a Cron trigger
 * so the Worker stays simple and within free-tier trigger limits. It is cheap
 * when nothing is due: one PK-ordered probe per table.
 */
export interface RetentionResult {
  changeLogDeleted: number;
  appliedOpsDeleted: number;
  minRetainedRev: number;
}

export async function pruneSyncLogs(db: D1Database, userId: string, now: number): Promise<RetentionResult> {
  const changeLogCutoff = now - CHANGE_LOG_RETENTION_MS;
  const appliedOpsCutoff = now - APPLIED_OPS_RETENTION_MS;

  const [changeLog, appliedOps] = await Promise.all([
    pruneChangeLog(db, userId, changeLogCutoff),
    pruneAppliedOps(db, userId, appliedOpsCutoff),
  ]);

  return {
    changeLogDeleted: changeLog.deleted,
    appliedOpsDeleted: appliedOps,
    minRetainedRev: changeLog.minRetainedRev,
  };
}

async function pruneChangeLog(
  db: D1Database,
  userId: string,
  cutoff: number,
): Promise<{ deleted: number; minRetainedRev: number }> {
  // Cheap probe: is the oldest row (by rev, i.e. the one a lagging cursor needs first) expired?
  const oldest = await db
    .prepare('SELECT rev, created_at FROM change_log WHERE user_id = ? ORDER BY rev ASC LIMIT 1')
    .bind(userId)
    .first<{ rev: number; created_at: number }>();

  if (oldest === null) {
    const user = await db
      .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
      .bind(userId)
      .first<{ min_retained_rev: number }>();
    return { deleted: 0, minRetainedRev: user?.min_retained_rev ?? 0 };
  }

  if (oldest.created_at >= cutoff) {
    const user = await db
      .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
      .bind(userId)
      .first<{ min_retained_rev: number }>();
    return { deleted: 0, minRetainedRev: user?.min_retained_rev ?? 0 };
  }

  // Find the highest rev that is still inside the retention window's delete set.
  // Ordered by rev DESC + LIMIT 1 lets SQLite stop at the first match.
  const boundary = await db
    .prepare(
      'SELECT rev FROM change_log WHERE user_id = ? AND created_at < ? ORDER BY rev DESC LIMIT 1',
    )
    .bind(userId, cutoff)
    .first<{ rev: number }>();

  if (boundary === null) {
    const user = await db
      .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
      .bind(userId)
      .first<{ min_retained_rev: number }>();
    return { deleted: 0, minRetainedRev: user?.min_retained_rev ?? 0 };
  }

  const maxDeletedRev = boundary.rev;

  // Delete and advance the watermark in one batch. Advancing min_retained_rev is
  // mandatory: without it, pull would hand out a cursor that points into deleted rows.
  const [deleteResult] = await db.batch([
    db
      .prepare('DELETE FROM change_log WHERE user_id = ? AND rev <= ? AND created_at < ?')
      .bind(userId, maxDeletedRev, cutoff),
    db
      .prepare(
        'UPDATE users SET min_retained_rev = CASE WHEN min_retained_rev > ? THEN min_retained_rev ELSE ? END WHERE id = ?',
      )
      .bind(maxDeletedRev, maxDeletedRev, userId),
  ]);

  const user = await db
    .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
    .bind(userId)
    .first<{ min_retained_rev: number }>();

  const deleted = Number((deleteResult?.meta as { changes?: number } | undefined)?.changes ?? 0);
  return {
    deleted: Number.isFinite(deleted) ? deleted : 0,
    minRetainedRev: user?.min_retained_rev ?? maxDeletedRev,
  };
}

async function pruneAppliedOps(db: D1Database, userId: string, cutoff: number): Promise<number> {
  const oldest = await db
    .prepare('SELECT applied_at FROM applied_ops WHERE user_id = ? ORDER BY applied_at ASC LIMIT 1')
    .bind(userId)
    .first<{ applied_at: number }>();

  if (oldest === null || oldest.applied_at >= cutoff) return 0;

  const [deleteResult] = await db.batch([
    db.prepare('DELETE FROM applied_ops WHERE user_id = ? AND applied_at < ?').bind(userId, cutoff),
  ]);

  const deleted = Number((deleteResult?.meta as { changes?: number } | undefined)?.changes ?? 0);
  return Number.isFinite(deleted) ? deleted : 0;
}
