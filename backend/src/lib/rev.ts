import { ApiError } from './errors';

/**
 * Allocates `count` consecutive revisions for one user and returns the last one.
 * The range is `[end - count + 1, end]`. A failed batch burns the range, which is
 * harmless: rev must be monotonic and unique, not dense.
 */
export async function allocateRevEnd(db: D1Database, userId: string, count: number): Promise<number> {
  if (!Number.isSafeInteger(count) || count <= 0) {
    throw ApiError.internal('invalid_rev_allocation');
  }
  const row = await db
    .prepare('UPDATE users SET rev_counter = rev_counter + ? WHERE id = ? RETURNING rev_counter')
    .bind(count, userId)
    .first<{ rev_counter: number }>();
  if (row === null) throw ApiError.internal('rev_allocation_failed');
  return row.rev_counter;
}

export async function readRevCounter(db: D1Database, userId: string): Promise<number> {
  const row = await db.prepare('SELECT rev_counter FROM users WHERE id = ?').bind(userId).first<{ rev_counter: number }>();
  return row?.rev_counter ?? 0;
}
