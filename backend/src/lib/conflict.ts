export type OpKind = 'upsert' | 'delete';

export interface RevisionState {
  rev: number;
}

export type OpDecision =
  | { status: 'applied' }
  | { status: 'conflict' }
  | { status: 'rejected'; reason: string };

/**
 * Pure optimistic-concurrency decision, mirroring the table in
 * docs/01-architecture.md §5.4. Kept side-effect free so it is unit-testable.
 *
 * `baseRev === null` on upsert means "create", so an existing row is a conflict.
 * `baseRev === null` on delete is documented as an unconditional delete.
 */
export function decideOp(kind: OpKind, baseRev: number | null, current: RevisionState | null): OpDecision {
  if (kind === 'upsert') {
    if (baseRev === null) return current === null ? { status: 'applied' } : { status: 'conflict' };
    if (current === null) return { status: 'rejected', reason: 'not_found' };
    return current.rev === baseRev ? { status: 'applied' } : { status: 'conflict' };
  }

  if (current === null) return { status: 'rejected', reason: 'not_found' };
  if (baseRev === null) return { status: 'applied' };
  if (baseRev === current.rev) return { status: 'applied' };
  if (baseRev < current.rev) return { status: 'conflict' };
  return { status: 'rejected', reason: 'base_rev_ahead' };
}
