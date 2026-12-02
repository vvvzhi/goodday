import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { APPLIED_OPS_RETENTION_MS, CHANGE_LOG_RETENTION_MS } from '../src/env';
import { _resetRetentionThrottleForTests } from '../src/db/push';
import { pruneSyncLogs } from '../src/db/retention';
import {
  calendarPayload,
  createHarness,
  device,
  op,
  pull,
  push,
  register,
  type Harness,
} from './harness';

let harness: Harness;

beforeAll(async () => {
  harness = await createHarness();
});

afterAll(async () => {
  await harness.dispose();
});

beforeEach(async () => {
  await harness.reset();
});

describe('retention pruning', () => {
  it('advances min_retained_rev and deletes expired change_log rows', async () => {
    const creds = await register(harness, device('dev-ret-0001'));

    for (let i = 1; i <= 3; i += 1) {
      const id = `cal-r-${i}`;
      const res = await push(harness, creds.accessToken, creds.deviceId, [
        op(`op-ret-${i}`, 'calendar', 'upsert', id, { data: calendarPayload(id, { name: `C${i}` }) }),
      ]);
      expect(res.status).toBe(200);
    }

    const before = await harness.db
      .prepare('SELECT rev, created_at FROM change_log WHERE user_id = ? ORDER BY rev ASC')
      .bind(creds.userId)
      .all<{ rev: number; created_at: number }>();
    expect(before.results.length).toBe(3);

    const old = Date.now() - CHANGE_LOG_RETENTION_MS - 60_000;
    // Expire first two rows; keep newest.
    await harness.db
      .prepare('UPDATE change_log SET created_at = ? WHERE user_id = ? AND rev IN (?, ?)')
      .bind(old, creds.userId, before.results[0]!.rev, before.results[1]!.rev)
      .run();

    const out = await pruneSyncLogs(harness.db, creds.userId, Date.now());
    expect(out.changeLogDeleted).toBe(2);
    expect(out.minRetainedRev).toBe(before.results[1]!.rev);

    const after = await harness.db
      .prepare('SELECT rev FROM change_log WHERE user_id = ? ORDER BY rev ASC')
      .bind(creds.userId)
      .all<{ rev: number }>();
    expect(after.results.map((r) => r.rev)).toEqual([before.results[2]!.rev]);

    const user = await harness.db
      .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
      .bind(creds.userId)
      .first<{ min_retained_rev: number }>();
    expect(user?.min_retained_rev).toBe(before.results[1]!.rev);
  });

  it('returns cursor_too_old for a cursor below min_retained_rev', async () => {
    const creds = await register(harness, device('dev-ret-0002'));
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ret2-1', 'calendar', 'upsert', 'cal-a', { data: calendarPayload('cal-a') }),
    ]);

    await harness.db
      .prepare('UPDATE users SET min_retained_rev = 999 WHERE id = ?')
      .bind(creds.userId)
      .run();

    const res = await pull(harness, creds.accessToken, 0);
    expect(res.status).toBe(409);
    expect(res.body.code).toBe('cursor_too_old');
  });

  it('deletes expired applied_ops rows but keeps recent ones', async () => {
    const creds = await register(harness, device('dev-ret-0003'));
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ret3-1', 'calendar', 'upsert', 'cal-x', { data: calendarPayload('cal-x') }),
    ]);
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ret3-2', 'calendar', 'upsert', 'cal-y', { data: calendarPayload('cal-y') }),
    ]);

    const old = Date.now() - APPLIED_OPS_RETENTION_MS - 60_000;
    await harness.db
      .prepare('UPDATE applied_ops SET applied_at = ? WHERE user_id = ? AND client_op_id = ?')
      .bind(old, creds.userId, 'op-ret3-1')
      .run();

    const out = await pruneSyncLogs(harness.db, creds.userId, Date.now());
    expect(out.appliedOpsDeleted).toBe(1);

    const rows = await harness.db
      .prepare('SELECT client_op_id FROM applied_ops WHERE user_id = ? ORDER BY client_op_id ASC')
      .bind(creds.userId)
      .all<{ client_op_id: string }>();
    expect(rows.results.map((r) => r.client_op_id)).toEqual(['op-ret3-2']);
  });

  it('is a no-op when nothing is expired', async () => {
    const creds = await register(harness, device('dev-ret-0004'));
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ret4-1', 'calendar', 'upsert', 'cal-z', { data: calendarPayload('cal-z') }),
    ]);

    const before = await harness.db
      .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
      .bind(creds.userId)
      .first<{ min_retained_rev: number }>();

    const out = await pruneSyncLogs(harness.db, creds.userId, Date.now());
    expect(out.changeLogDeleted).toBe(0);
    expect(out.appliedOpsDeleted).toBe(0);
    expect(out.minRetainedRev).toBe(before?.min_retained_rev ?? 0);
  });

  it('prunes lazily on push without breaking sync semantics', async () => {
    const creds = await register(harness, device('dev-ret-0005'));
    const first = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ret5-1', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);
    expect(first.body.results?.[0]?.status).toBe('applied');

    // Age the row far beyond retention, then force next push to be past throttle window
    // by using a fresh user (module throttle is per-user). Here: second user.
    const creds2 = await register(harness, device('dev-ret-0006'));
    await push(harness, creds2.accessToken, creds2.deviceId, [
      op('op-ret6-1', 'calendar', 'upsert', 'cal-2', { data: calendarPayload('cal-2') }),
    ]);
    await harness.db
      .prepare('UPDATE change_log SET created_at = ? WHERE user_id = ?')
      .bind(Date.now() - CHANGE_LOG_RETENTION_MS - 60_000, creds2.userId)
      .run();

    _resetRetentionThrottleForTests();
    const second = await push(harness, creds2.accessToken, creds2.deviceId, [
      op('op-ret6-2', 'calendar', 'upsert', 'cal-3', { data: calendarPayload('cal-3') }),
    ]);
    expect(second.status).toBe(200);
    expect(second.body.results?.[0]?.status).toBe('applied');

    const rows = await harness.db
      .prepare('SELECT rev, created_at FROM change_log WHERE user_id = ? ORDER BY rev ASC')
      .bind(creds2.userId)
      .all<{ rev: number; created_at: number }>();
    // Old row should be pruned, new row should remain.
    expect(rows.results.length).toBe(1);
  });
});
