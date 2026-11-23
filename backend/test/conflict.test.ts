import { describe, expect, it } from 'vitest';
import { decideOp } from '../src/lib/conflict';

describe('decideOp (upsert)', () => {
  it('creates only when nothing exists', () => {
    expect(decideOp('upsert', null, null)).toEqual({ status: 'applied' });
    expect(decideOp('upsert', null, { rev: 7 })).toEqual({ status: 'conflict' });
  });

  it('applies when baseRev matches the stored rev', () => {
    expect(decideOp('upsert', 7, { rev: 7 })).toEqual({ status: 'applied' });
  });

  it('conflicts when the row moved on', () => {
    expect(decideOp('upsert', 6, { rev: 7 })).toEqual({ status: 'conflict' });
    expect(decideOp('upsert', 8, { rev: 7 })).toEqual({ status: 'conflict' });
  });

  it('rejects an update to a missing row', () => {
    expect(decideOp('upsert', 3, null)).toEqual({ status: 'rejected', reason: 'not_found' });
  });
});

describe('decideOp (delete)', () => {
  it('rejects deleting a missing row', () => {
    expect(decideOp('delete', null, null)).toEqual({ status: 'rejected', reason: 'not_found' });
    expect(decideOp('delete', 4, null)).toEqual({ status: 'rejected', reason: 'not_found' });
  });

  it('treats a null baseRev as an unconditional tombstone', () => {
    expect(decideOp('delete', null, { rev: 4 })).toEqual({ status: 'applied' });
  });

  it('applies on an exact match and conflicts on a stale one', () => {
    expect(decideOp('delete', 4, { rev: 4 })).toEqual({ status: 'applied' });
    expect(decideOp('delete', 3, { rev: 4 })).toEqual({ status: 'conflict' });
  });

  it('rejects a baseRev from the future instead of retrying forever', () => {
    expect(decideOp('delete', 5, { rev: 4 })).toEqual({ status: 'rejected', reason: 'base_rev_ahead' });
  });
});

describe('decideOp is monotonic', () => {
  it('a client that adopts currentRev then succeeds', () => {
    const first = decideOp('upsert', 1, { rev: 2 });
    expect(first.status).toBe('conflict');
    expect(decideOp('upsert', 2, { rev: 2 })).toEqual({ status: 'applied' });
  });
});
