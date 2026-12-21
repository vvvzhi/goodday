import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { MAX_DEVICES, MAX_OPS_PER_PUSH, MAX_PULL_LIMIT } from '../src/env';
import {
  PASSWORD,
  calendarPayload,
  createHarness,
  device,
  eventPayload,
  op,
  pull,
  push,
  readJson,
  register,
  type Credentials,
  type Harness,
} from './harness';

let harness: Harness;
let creds: Credentials;

beforeAll(async () => {
  harness = await createHarness();
});

afterAll(async () => {
  await harness.dispose();
});

beforeEach(async () => {
  await harness.reset();
  creds = await register(harness, device('dev-sync-0001'));
});

describe('POST /v1/sync (push)', () => {
  it('applies a calendar create and reports the assigned rev', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-cal-create-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);

    expect(result.status).toBe(200);
    expect(result.body.committed).toBe(true);
    const applied = result.body.results?.[0];
    expect(applied?.status).toBe('applied');
    expect(applied?.rev).toBeGreaterThan(0);
  });

  it('bumps the cursor strictly forward with each applied op', async () => {
    const first = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-cursor-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);
    const second = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-cursor-0002', 'tag', 'upsert', 'tag-1', {
        data: { id: 'tag-1', name: 'urgent', color: '#FF0000', createdAt: Date.now(), updatedAt: Date.now() },
      }),
    ]);

    expect(second.body.cursor).toBeGreaterThan(first.body.cursor ?? 0);
  });

  it('accepts an event that references a calendar created in the same batch', async () => {
    // This is the client bootstrap path: calendar + first event in one push.
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-boot-cal-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-boot-evt-0001', 'event', 'upsert', 'evt-1', { data: eventPayload('evt-1', 'cal-1') }),
    ]);

    expect(result.status).toBe(200);
    expect(result.body.results?.map((entry) => entry.status)).toEqual(['applied', 'applied']);
  });

  it('rejects an event whose calendar does not exist', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-orphan-0001', 'event', 'upsert', 'evt-1', { data: eventPayload('evt-1', 'missing-cal') }),
    ]);

    const entry = result.body.results?.[0];
    expect(entry?.status).toBe('rejected');
    expect(entry?.reason).toBe('calendar_not_found');
  });

  it('treats a repeated clientOpId as duplicate instead of applying it twice', async () => {
    const ops = [op('op-idem-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') })];

    const first = await push(harness, creds.accessToken, creds.deviceId, ops);
    expect(first.body.results?.[0]?.status).toBe('applied');
    const firstRev = first.body.results?.[0]?.rev;

    const second = await push(harness, creds.accessToken, creds.deviceId, ops);
    expect(second.body.results?.[0]?.status).toBe('duplicate');
    // Replay must report the *original* rev, not a freshly allocated one.
    expect(second.body.results?.[0]?.rev).toBe(firstRev);
    expect(second.body.cursor).toBe(first.body.cursor);
  });

  it('rejects the whole batch when two ops share a clientOpId', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-dup-id-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-dup-id-0001', 'tag', 'upsert', 'tag-1', {
        data: { id: 'tag-1', name: 'x', color: '#00FF00', createdAt: Date.now(), updatedAt: Date.now() },
      }),
    ]);

    expect(result.status).toBe(400);
    expect(result.body.code).toBe('bad_request');
  });

  it('conflicts when baseRev is stale and returns the server document', async () => {
    const created = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-conc-c-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);
    const rev = created.body.results?.[0]?.rev;
    expect(rev).toBeDefined();

    // Someone else moved the row on.
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-conc-u-0001', 'calendar', 'upsert', 'cal-1', {
        baseRev: rev,
        data: calendarPayload('cal-1', { name: 'Renamed' }),
      }),
    ]);

    const stale = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-conc-u-0002', 'calendar', 'upsert', 'cal-1', {
        baseRev: rev,
        data: calendarPayload('cal-1', { name: 'Stale writer' }),
      }),
    ]);

    const entry = stale.body.results?.[0];
    expect(entry?.status).toBe('conflict');
    expect(entry?.rev).toBeNull();
    // The client adopts `currentRev` and retries; it must be the newer revision.
    expect(entry?.currentRev).toBeGreaterThan(rev ?? 0);
  });

  it('rejects an upsert carrying a baseRev for a row that does not exist', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-missing-0001', 'calendar', 'upsert', 'cal-gone', {
        baseRev: 5,
        data: calendarPayload('cal-gone'),
      }),
    ]);
    expect(result.body.results?.[0]?.status).toBe('rejected');
    expect(result.body.results?.[0]?.reason).toBe('not_found');
  });

  it('rejects a payload whose id disagrees with the op id', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-mismatch-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-other') }),
    ]);
    expect(result.body.results?.[0]?.reason).toBe('payload_id_mismatch');
  });

  it('rejects an invalid payload shape', async () => {
    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-badshape-01', 'calendar', 'upsert', 'cal-1', { data: { id: 'cal-1', name: '' } }),
    ]);
    expect(result.body.results?.[0]?.status).toBe('rejected');
    expect(result.body.results?.[0]?.reason).toBe('invalid_payload');
  });

  it('rejects a malformed RRULE without expanding it', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-rrule-cal-1', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);

    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-rrule-evt-1', 'event', 'upsert', 'evt-1', {
        data: eventPayload('evt-1', 'cal-1', { rrule: 'FREQ=NONSENSE' }),
      }),
    ]);

    expect(result.body.results?.[0]?.status).toBe('rejected');
    expect(result.body.results?.[0]?.reason).toMatch(/rrule/i);
  });

  it('keeps `atomic: false` partial: one bad op does not sink the good one', async () => {
    const result = await push(
      harness,
      creds.accessToken,
      creds.deviceId,
      [
        op('op-partial-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
        op('op-partial-0002', 'event', 'upsert', 'evt-1', { data: eventPayload('evt-1', 'missing-cal') }),
      ],
      false,
    );

    expect(result.body.committed).toBe(true);
    expect(result.body.results?.map((entry) => entry.status)).toEqual(['applied', 'rejected']);
  });

  it('rolls the whole batch back when `atomic: true` has any failure', async () => {
    const result = await push(
      harness,
      creds.accessToken,
      creds.deviceId,
      [
        op('op-atomic-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
        op('op-atomic-0002', 'event', 'upsert', 'evt-1', { data: eventPayload('evt-1', 'missing-cal') }),
      ],
      true,
    );

    expect(result.body.committed).toBe(false);

    // Nothing landed: the pull must be empty.
    const page = await pull(harness, creds.accessToken, 0);
    expect(page.body.changes).toEqual([]);
  });

  it('tombstones an event delete and cascades to its overrides', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-casc-cal-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-casc-evt-01', 'event', 'upsert', 'evt-1', {
        data: eventPayload('evt-1', 'cal-1', { rrule: 'FREQ=WEEKLY' }),
      }),
    ]);

    const occurrence = Date.now() + 86_400_000;
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-casc-ovr-01', 'event_override', 'upsert', 'ovr-1', {
        data: {
          id: 'ovr-1',
          eventId: 'evt-1',
          occurrenceStartUtc: occurrence,
          kind: 'deleted',
          isAllDay: false,
          createdAt: Date.now(),
          updatedAt: Date.now(),
        },
      }),
    ]);

    const before = await pull(harness, creds.accessToken, 0, MAX_PULL_LIMIT);
    const overridesBefore = before.body.changes?.filter((change) => change.entity === 'event_override') ?? [];
    expect(overridesBefore.length).toBe(1);
    expect(overridesBefore[0]?.deleted).toBe(false);

    const deleted = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-casc-del-01', 'event', 'delete', 'evt-1'),
    ]);
    expect(deleted.body.results?.[0]?.status).toBe('applied');

    const after = await pull(harness, creds.accessToken, before.body.nextCursor ?? 0, MAX_PULL_LIMIT);
    const changes = after.body.changes ?? [];
    // The master tombstone plus the cascaded override tombstone.
    expect(changes.filter((change) => change.entity === 'event' && change.id === 'evt-1').every((change) => change.deleted)).toBe(true);
    expect(changes.filter((change) => change.entity === 'event_override' && change.id === 'ovr-1').every((change) => change.deleted)).toBe(true);
  });

  it('resurrects a tombstoned row when the client sends the tombstone rev', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-res-cal-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
    ]);
    const deleted = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-res-del-01', 'calendar', 'delete', 'cal-1'),
    ]);
    const tombstoneRev = deleted.body.results?.[0]?.rev;
    expect(tombstoneRev).toBeGreaterThan(0);

    // `baseRev: null` on upsert means "create", so a tombstone in the way is a conflict;
    // resurrection has to name the revision it saw.
    const withoutBase = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-res-up-000', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1', { name: 'Back' }) }),
    ]);
    expect(withoutBase.body.results?.[0]?.status).toBe('conflict');

    const back = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-res-up-001', 'calendar', 'upsert', 'cal-1', {
        baseRev: tombstoneRev,
        data: calendarPayload('cal-1', { name: 'Back' }),
      }),
    ]);
    expect(back.body.results?.[0]?.status).toBe('applied');

    const page = await pull(harness, creds.accessToken, 0, MAX_PULL_LIMIT);
    // The upsert clears `deleted_at`, so the latest change for this id carries data again.
    const last = [...(page.body.changes ?? [])].filter((change) => change.id === 'cal-1').pop();
    expect(last?.deleted).toBe(false);
  });

  it('rejects only the conflicting default calendar instead of failing the whole batch', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-def-cal-0001', 'calendar', 'upsert', 'cal-1', {
        data: calendarPayload('cal-1', { isDefault: true }),
      }),
    ]);

    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-def-cal-0002', 'calendar', 'upsert', 'cal-2', {
        data: calendarPayload('cal-2', { isDefault: true }),
      }),
      op('op-def-evt-0002', 'event', 'upsert', 'evt-2', {
        data: eventPayload('evt-2', 'cal-2'),
      }),
      op('op-def-cal-0003', 'calendar', 'upsert', 'cal-3', {
        data: calendarPayload('cal-3', { isDefault: false }),
      }),
      op('op-def-evt-0003', 'event', 'upsert', 'evt-3', {
        data: eventPayload('evt-3', 'cal-3'),
      }),
    ]);

    expect(result.status).toBe(200);
    expect(result.body.committed).toBe(true);
    expect(result.body.results?.map((entry) => entry.status)).toEqual([
      'rejected',
      'rejected',
      'applied',
      'applied',
    ]);
    expect(result.body.results?.[0]?.reason).toBe('default_calendar_exists');
    expect(result.body.results?.[1]?.reason).toBe('calendar_not_found');

    const page = await pull(harness, creds.accessToken, 0, MAX_PULL_LIMIT);
    const ids = (page.body.changes ?? []).map((change) => change.id);
    expect(ids).toContain('cal-1');
    expect(ids).toContain('cal-3');
    expect(ids).toContain('evt-3');
    expect(ids).not.toContain('cal-2');
    expect(ids).not.toContain('evt-2');
  });

  it('rejects only the duplicate live tag name instead of failing the whole batch', async () => {
    const now = Date.now();
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-tag-dup-0001', 'tag', 'upsert', 'tag-1', {
        data: { id: 'tag-1', name: 'urgent', color: '#FF0000', createdAt: now, updatedAt: now },
      }),
    ]);

    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-tag-dup-0002', 'tag', 'upsert', 'tag-2', {
        data: { id: 'tag-2', name: 'urgent', color: '#00FF00', createdAt: now, updatedAt: now },
      }),
      op('op-tag-dup-0003', 'tag', 'upsert', 'tag-3', {
        data: { id: 'tag-3', name: 'work', color: '#0000FF', createdAt: now, updatedAt: now },
      }),
    ]);

    expect(result.status).toBe(200);
    expect(result.body.committed).toBe(true);
    expect(result.body.results?.map((entry) => entry.status)).toEqual(['rejected', 'applied']);
    expect(result.body.results?.[0]?.reason).toBe('tag_name_taken');

    const rows = await harness.db.prepare('SELECT id, name FROM tags ORDER BY id').all<{ id: string; name: string }>();
    expect(rows.results.map((row) => row.id)).toEqual(['tag-1', 'tag-3']);
  });

  it('rejects only the duplicate override occurrence instead of failing the whole batch', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ovr-cal-0001', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-ovr-evt-0001', 'event', 'upsert', 'evt-1', {
        data: eventPayload('evt-1', 'cal-1', { rrule: 'FREQ=WEEKLY' }),
      }),
    ]);
    const occurrence = Date.now() + 86_400_000;
    const now = Date.now();
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ovr-dup-0001', 'event_override', 'upsert', 'ovr-1', {
        data: {
          id: 'ovr-1',
          eventId: 'evt-1',
          occurrenceStartUtc: occurrence,
          kind: 'deleted',
          isAllDay: false,
          createdAt: now,
          updatedAt: now,
        },
      }),
    ]);

    const result = await push(harness, creds.accessToken, creds.deviceId, [
      op('op-ovr-dup-0002', 'event_override', 'upsert', 'ovr-2', {
        data: {
          id: 'ovr-2',
          eventId: 'evt-1',
          occurrenceStartUtc: occurrence,
          kind: 'deleted',
          isAllDay: false,
          createdAt: now,
          updatedAt: now,
        },
      }),
      op('op-ovr-tag-0001', 'tag', 'upsert', 'tag-1', {
        data: { id: 'tag-1', name: 'after-conflict', color: '#123456', createdAt: now, updatedAt: now },
      }),
    ]);

    expect(result.status).toBe(200);
    expect(result.body.committed).toBe(true);
    expect(result.body.results?.map((entry) => entry.status)).toEqual(['rejected', 'applied']);
    expect(result.body.results?.[0]?.reason).toBe('override_occurrence_conflict');

    const rows = await harness.db
      .prepare('SELECT id FROM event_overrides WHERE event_id = ?')
      .bind('evt-1')
      .all<{ id: string }>();
    expect(rows.results.map((row) => row.id)).toEqual(['ovr-1']);
  });

  it('clamps a client timestamp far in the future', async () => {
    const future = Date.now() + 90 * 24 * 3600 * 1000;
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-clock-cal-1', 'calendar', 'upsert', 'cal-1', {
        data: calendarPayload('cal-1', { createdAt: future, updatedAt: future }),
      }),
    ]);

    const row = await harness.db
      .prepare('SELECT created_at, updated_at FROM calendars WHERE id = ?')
      .bind('cal-1')
      .first<{ created_at: number; updated_at: number }>();

    // Tolerance is 5 minutes; a broken clock must not pin the row years ahead.
    expect(row?.created_at).toBeLessThan(Date.now() + 10 * 60 * 1000);
    expect(row?.updated_at).toBeLessThan(Date.now() + 10 * 60 * 1000);
  });
});

describe('GET /v1/sync (pull)', () => {
  it('returns an empty page that echoes `since` instead of resetting to 0', async () => {
    const page = await pull(harness, creds.accessToken, 0);
    expect(page.status).toBe(200);
    expect(page.body.changes).toEqual([]);
    expect(page.body.nextCursor).toBe(0);
    expect(page.body.hasMore).toBe(false);
  });

  it('pages with hasMore and a strictly increasing cursor', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-page-cal-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-page-tag-01', 'tag', 'upsert', 'tag-1', {
        data: { id: 'tag-1', name: 'a', color: '#111111', createdAt: Date.now(), updatedAt: Date.now() },
      }),
      op('op-page-tag-02', 'tag', 'upsert', 'tag-2', {
        data: { id: 'tag-2', name: 'b', color: '#222222', createdAt: Date.now(), updatedAt: Date.now() },
      }),
    ]);

    const firstPage = await pull(harness, creds.accessToken, 0, 2);
    expect(firstPage.body.changes?.length).toBe(2);
    expect(firstPage.body.hasMore).toBe(true);

    const secondPage = await pull(harness, creds.accessToken, firstPage.body.nextCursor ?? 0, 2);
    expect(secondPage.body.changes?.length).toBe(1);
    expect(secondPage.body.hasMore).toBe(false);
    expect(secondPage.body.nextCursor).toBeGreaterThan(firstPage.body.nextCursor ?? 0);
  });

  it('answers 409 cursor_too_old when the client is behind the retention window', async () => {
    await harness.db.prepare('UPDATE users SET min_retained_rev = ? WHERE id = ?').bind(500, creds.userId).run();

    const page = await pull(harness, creds.accessToken, 10);
    expect(page.status).toBe(409);
    expect(page.body.code).toBe('cursor_too_old');
  });

  it('rejects a negative or non-integer `since` with 400', async () => {
    const negative = await push(harness, creds.accessToken, creds.deviceId, []).catch(() => null);
    expect(negative).not.toBeNull();

    for (const query of ['since=-1', 'since=abc', 'since=1.5']) {
      const response = await harness.fetch(`/v1/sync?${query}`, { token: creds.accessToken });
      expect(response.status, query).toBe(400);
      const body = await readJson<{ message: string }>(response);
      expect(body.message).toBe('invalid_since');
    }
  });

  it('clamps an out-of-range `limit` to 400 instead of silently accepting it', async () => {
    const response = await harness.fetch(`/v1/sync?limit=${MAX_PULL_LIMIT + 1}`, { token: creds.accessToken });
    expect(response.status).toBe(400);
    expect((await readJson<{ message: string }>(response)).message).toBe('invalid_limit');
  });

  it('never leaks another user’s changes', async () => {
    const other = await register(harness, device('dev-sync-other1'), 'other@example.com');
    await push(harness, other.accessToken, other.deviceId, [
      op('op-iso-cal-001', 'calendar', 'upsert', 'cal-other', { data: calendarPayload('cal-other') }),
    ]);

    const page = await pull(harness, creds.accessToken, 0);
    expect(page.body.changes).toEqual([]);
  });
});

describe('POST /v1/sync body limit', () => {
  it('answers 413 payload_too_large for a body over the cap', async () => {
    const huge = JSON.stringify({
      deviceId: creds.deviceId,
      ops: [
        op('op-huge-0001', 'calendar', 'upsert', 'cal-1', {
          data: calendarPayload('cal-1', { name: 'x'.repeat(300_000) }),
        }),
      ],
    });

    const response = await harness.fetch('/v1/sync', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body: huge,
    });

    expect(response.status).toBe(413);
    expect((await readJson<{ code: string }>(response)).code).toBe('payload_too_large');
  });

  it('answers 400 invalid_content_length for a garbage header', async () => {
    const response = await harness.fetch('/v1/sync', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json', 'content-length': 'not-a-number' },
      body: '{}',
    });
    expect(response.status).toBe(400);
    expect((await readJson<{ message: string }>(response)).message).toBe('invalid_content_length');
  });

  it('rejects more than MAX_OPS_PER_PUSH ops', async () => {
    const ops = Array.from({ length: MAX_OPS_PER_PUSH + 1 }, (_, index) =>
      op(`op-many-${String(index).padStart(4, '0')}`, 'tag', 'upsert', `tag-${index}`, {
        data: { id: `tag-${index}`, name: `t${index}`, color: '#333333', createdAt: Date.now(), updatedAt: Date.now() },
      }),
    );
    const response = await harness.fetch('/v1/sync', {
      method: 'POST',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ deviceId: creds.deviceId, ops }),
    });
    expect(response.status).toBe(400);
  });
});

describe('/v1/devices and /v1/me', () => {
  it('lists only the caller’s live devices', async () => {
    const response = await harness.fetch('/v1/devices', { token: creds.accessToken });
    expect(response.status).toBe(200);
    const body = await readJson<{ devices: { id: string; platform: string; revokedAt: number | null }[] }>(response);
    expect(body.devices.map((entry) => entry.id)).toEqual([creds.deviceId]);
    expect(body.devices[0]?.revokedAt).toBeNull();
  });

  it('revokes another device and drops it from the list', async () => {
    const second = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: creds.email,
        password: creds.password,
        device: { id: 'dev-sync-second', name: 'phone', platform: 'android' },
      }),
    });
    expect(second.status).toBe(200);

    const listed = await readJson<{ devices: { id: string }[] }>(await harness.fetch('/v1/devices', { token: creds.accessToken }));
    expect(listed.devices.length).toBe(2);

    const revoke = await harness.fetch('/v1/devices/dev-sync-second', { method: 'DELETE', token: creds.accessToken });
    expect(revoke.status).toBe(204);

    const after = await readJson<{ devices: { id: string }[] }>(await harness.fetch('/v1/devices', { token: creds.accessToken }));
    expect(after.devices.map((entry) => entry.id)).toEqual([creds.deviceId]);
  });

  it('answers 404 for an unknown device id on revoke', async () => {
    const response = await harness.fetch('/v1/devices/no-such-device', { method: 'DELETE', token: creds.accessToken });
    expect(response.status).toBe(404);
    expect((await readJson<{ message: string }>(response)).message).toBe('device_not_found');
  });

  it('cannot revoke a device owned by another account', async () => {
    const other = await register(harness, device('dev-sync-other2'), 'other2@example.com');
    const response = await harness.fetch(`/v1/devices/${other.deviceId}`, {
      method: 'DELETE',
      token: creds.accessToken,
    });
    // Same 404 as a nonexistent id: never confirm that someone else's id exists.
    expect(response.status).toBe(404);
  });

  it('patches the display name and timezone, leaving untouched fields alone', async () => {
    const response = await harness.fetch('/v1/me', {
      method: 'PATCH',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ displayName: 'Ada' }),
    });
    expect(response.status).toBe(200);
    const body = await readJson<{ displayName: string; defaultTimezone: string }>(response);
    expect(body.displayName).toBe('Ada');
    // The register fixture set Asia/Shanghai; a partial patch must not reset it.
    expect(body.defaultTimezone).toBe('Asia/Shanghai');

    const cleared = await readJson<{ displayName: string | null }>(
      await harness.fetch('/v1/me', {
        method: 'PATCH',
        token: creds.accessToken,
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ displayName: null }),
      }),
    );
    expect(cleared.displayName).toBeNull();
  });

  it('rejects an invalid IANA timezone on patch', async () => {
    const response = await harness.fetch('/v1/me', {
      method: 'PATCH',
      token: creds.accessToken,
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ defaultTimezone: 'Asia Shanghai' }),
    });
    expect(response.status).toBe(400);
  });
});

describe('device cap', () => {
  /** Logs in a fresh Windows device and moves every existing `last_seen_at` into the past. */
  async function loginWindows(id: string, email: string, token: string): Promise<void> {
    const response = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email,
        password: PASSWORD,
        device: { id, name: id, platform: 'windows' },
      }),
    });
    expect(response.status).toBe(200);
    // Ordering is `last_seen_at ASC`, and a fast test run logs in within the same
    // millisecond. Pin the existing rows into the past so "oldest" is unambiguous.
    await harness.db
      .prepare('UPDATE devices SET last_seen_at = last_seen_at - 60000 WHERE user_id = (SELECT user_id FROM devices WHERE id = ?)')
      .bind(id)
      .run();
    void token;
  }

  it(`evicts the oldest same-platform device when a ${MAX_DEVICES + 1}th slot is requested`, async () => {
    // The registered fixture already occupies slot 1.
    await loginWindows('dev-cap-b-001', creds.email, creds.accessToken);
    await loginWindows('dev-cap-c-001', creds.email, creds.accessToken);
    // Slots are full; this one must evict the oldest Windows device (the fixture).
    await loginWindows('dev-cap-d-001', creds.email, creds.accessToken);

    const listed = await readJson<{ devices: { id: string }[] }>(
      await harness.fetch('/v1/devices', { token: creds.accessToken }),
    );
    expect(listed.devices.length).toBe(MAX_DEVICES);
    expect(listed.devices.map((entry) => entry.id)).not.toContain(creds.deviceId);
    expect(listed.devices.map((entry) => entry.id)).toEqual(
      expect.arrayContaining(['dev-cap-b-001', 'dev-cap-c-001', 'dev-cap-d-001']),
    );
  });

  it('blacklists the evicted device’s refresh token so it cannot come back', async () => {
    const evicted = await register(harness, device('dev-evict-old1'), 'evict@example.com');
    await loginWindows('dev-evict-b-1', evicted.email, evicted.accessToken);
    await loginWindows('dev-evict-c-1', evicted.email, evicted.accessToken);
    await loginWindows('dev-evict-d-1', evicted.email, evicted.accessToken);

    const refresh = await harness.fetch('/v1/auth/refresh', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ refreshToken: evicted.refreshToken }),
    });
    expect(refresh.status).toBe(401);
    expect((await readJson<{ code: string }>(refresh)).code).toBe('token_revoked');
  });

  it('does not evict when the same device logs in again', async () => {
    await loginWindows('dev-same-b-001', creds.email, creds.accessToken);
    await loginWindows('dev-same-c-001', creds.email, creds.accessToken);
    // Three live devices: the fixture + two. A re-login on an existing device refreshes
    // it in place instead of consuming a fourth slot.
    const again = await harness.fetch('/v1/auth/login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: creds.email,
        password: PASSWORD,
        device: { id: creds.deviceId, name: 'still-here', platform: 'windows' },
      }),
    });
    expect(again.status).toBe(200);

    const listed = await readJson<{ devices: { id: string }[] }>(
      await harness.fetch('/v1/devices', { token: creds.accessToken }),
    );
    expect(listed.devices.length).toBe(MAX_DEVICES);
    expect(listed.devices.map((entry) => entry.id)).toEqual(
      expect.arrayContaining([creds.deviceId, 'dev-same-b-001', 'dev-same-c-001']),
    );
  });
});

describe('GET /v1/events', () => {
  beforeEach(async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-list-cal-01', 'calendar', 'upsert', 'cal-1', { data: calendarPayload('cal-1') }),
      op('op-list-evt-01', 'event', 'upsert', 'evt-1', {
        data: eventPayload('evt-1', 'cal-1', { title: 'Later', startUtc: Date.now() + 7_200_000 }),
      }),
      op('op-list-evt-02', 'event', 'upsert', 'evt-2', {
        data: eventPayload('evt-2', 'cal-1', { title: 'Sooner', startUtc: Date.now() + 3_600_000 }),
      }),
    ]);
  });

  it('returns masters unexpanded, ordered by start time', async () => {
    const response = await harness.fetch('/v1/events', { token: creds.accessToken });
    expect(response.status).toBe(200);
    const body = await readJson<{ events: { id: string; title: string }[] }>(response);
    expect(body.events.map((event) => event.title)).toEqual(['Sooner', 'Later']);
  });

  it('filters by calendarId and by range', async () => {
    const byCalendar = await readJson<{ events: unknown[] }>(
      await harness.fetch('/v1/events?calendarId=cal-1', { token: creds.accessToken }),
    );
    expect(byCalendar.events.length).toBe(2);

    const byOther = await readJson<{ events: unknown[] }>(
      await harness.fetch('/v1/events?calendarId=cal-none', { token: creds.accessToken }),
    );
    expect(byOther.events.length).toBe(0);

    const future = Date.now() + 10_000_000;
    const byRange = await readJson<{ events: unknown[] }>(
      await harness.fetch(`/v1/events?from=${future}`, { token: creds.accessToken }),
    );
    expect(byRange.events.length).toBe(0);
  });

  it('excludes soft-deleted events unless includeDeleted=true', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [op('op-list-del-01', 'event', 'delete', 'evt-2')]);

    const live = await readJson<{ events: { id: string }[] }>(
      await harness.fetch('/v1/events', { token: creds.accessToken }),
    );
    expect(live.events.map((event) => event.id)).toEqual(['evt-1']);

    const all = await readJson<{ events: { id: string }[] }>(
      await harness.fetch('/v1/events?includeDeleted=true', { token: creds.accessToken }),
    );
    expect(all.events.map((event) => event.id)).toContain('evt-2');
  });

  it('answers 404 for a missing event detail', async () => {
    const response = await harness.fetch('/v1/events/nope', { token: creds.accessToken });
    expect(response.status).toBe(404);
    expect((await readJson<{ message: string }>(response)).message).toBe('event_not_found');
  });

  it('returns an event with its live overrides', async () => {
    await push(harness, creds.accessToken, creds.deviceId, [
      op('op-detail-ovr-1', 'event_override', 'upsert', 'ovr-1', {
        data: {
          id: 'ovr-1',
          eventId: 'evt-1',
          occurrenceStartUtc: Date.now() + 86_400_000,
          kind: 'modified',
          isAllDay: false,
          title: 'Moved',
          startUtc: Date.now() + 90_000_000,
          endUtc: Date.now() + 93_600_000,
          timezone: 'Asia/Shanghai',
          createdAt: Date.now(),
          updatedAt: Date.now(),
        },
      }),
    ]);

    const body = await readJson<{ event: { id: string }; overrides: { id: string }[] }>(
      await harness.fetch('/v1/events/evt-1', { token: creds.accessToken }),
    );
    expect(body.event.id).toBe('evt-1');
    expect(body.overrides.map((override) => override.id)).toEqual(['ovr-1']);
  });
});
