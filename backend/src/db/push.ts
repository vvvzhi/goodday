import { MAX_OPS_PER_PUSH, RETENTION_PRUNE_INTERVAL_MS, type EntityType, type Env } from '../env';
import { decideOp } from '../lib/conflict';
import { ApiError } from '../lib/errors';
import { checkRrule } from '../lib/rrule';
import { allocateRevEnd, readRevCounter } from '../lib/rev';
import {
  entityPayloadSchemas,
  type CalendarPayload,
  type EntityPayload,
  type EventPayload,
  type OpResult,
  type OverridePayload,
  type PushRequest,
  type SyncOp,
  type TagPayload,
} from '../schemas';
import { documentOf } from './pull';
import {
  CASCADE_OVERRIDES_LOG_SQL,
  CASCADE_OVERRIDES_SQL,
  COUNT_CASCADE_SQL,
  DELETE_SQL,
  INSERT_APPLIED_OP_SQL,
  INSERT_CHANGE_SQL,
  UPSERT_SQL,
  inClause,
  type CalendarRow,
  type EventRow,
  type OverrideRow,
  type TagRow,
} from './rows';
import { pruneSyncLogs } from './retention';

type RowUnion = CalendarRow | EventRow | OverrideRow | TagRow;

const CLOCK_SKEW_TOLERANCE_MS = 5 * 60 * 1000;
const lastPruneAtByUser = new Map<string, number>();

/** Test-only: clears the in-isolate throttle so retention can run again immediately. */
export function _resetRetentionThrottleForTests(): void {
  lastPruneAtByUser.clear();
}

export interface PushOutcome {
  committed: boolean;
  results: OpResult[];
  cursor: number;
}

interface Decision {
  clientOpId: string;
  op: SyncOp;
  status: 'applied' | 'conflict' | 'rejected';
  reason: string | null;
  currentRev: number | null;
  serverDocument: unknown | null;
  payload: EntityPayload | null;
  newRev: number | null;
  cascadeCount: number;
  cascadeStart: number | null;
}

/**
 * Clamps a client-supplied timestamp to "now + 5min" so a device with a broken clock
 * cannot pin a row in the future and win every LWW comparison (risk R5).
 */
function clampClientTime(value: number, serverNow: number): number {
  const ceiling = serverNow + CLOCK_SKEW_TOLERANCE_MS;
  return value > ceiling ? ceiling : value;
}

function bindUpsert(
  db: D1Database,
  entity: EntityType,
  userId: string,
  id: string,
  rev: number,
  payload: EntityPayload,
  serverNow: number,
): D1PreparedStatement {
  const createdAt = clampClientTime(payload.createdAt, serverNow);
  const updatedAt = clampClientTime(payload.updatedAt, serverNow);

  switch (entity) {
    case 'calendar': {
      const p = payload as CalendarPayload;
      return db
        .prepare(UPSERT_SQL.calendar)
        .bind(id, userId, p.name, p.color, p.sortOrder, p.isVisible ? 1 : 0, p.isDefault ? 1 : 0, rev, createdAt, updatedAt);
    }
    case 'event': {
      const p = payload as EventPayload;
      return db
        .prepare(UPSERT_SQL.event)
        .bind(
          id,
          userId,
          p.calendarId,
          p.title,
          p.description ?? null,
          p.location ?? null,
          p.startUtc,
          p.endUtc,
          p.timezone,
          p.isAllDay ? 1 : 0,
          p.allDayStartDate ?? null,
          p.allDayEndDate ?? null,
          p.rrule ?? null,
          JSON.stringify(p.tagIds),
          JSON.stringify(p.reminders),
          p.status,
          rev,
          createdAt,
          updatedAt,
        );
    }
    case 'event_override': {
      const p = payload as OverridePayload;
      return db
        .prepare(UPSERT_SQL.event_override)
        .bind(
          id,
          userId,
          p.eventId,
          p.occurrenceStartUtc,
          p.kind,
          p.title ?? null,
          p.description ?? null,
          p.location ?? null,
          p.startUtc ?? null,
          p.endUtc ?? null,
          p.timezone ?? null,
          p.isAllDay ? 1 : 0,
          p.allDayStartDate ?? null,
          p.allDayEndDate ?? null,
          p.reminders === undefined ? null : JSON.stringify(p.reminders),
          rev,
          createdAt,
          updatedAt,
        );
    }
    case 'tag': {
      const p = payload as TagPayload;
      return db.prepare(UPSERT_SQL.tag).bind(id, userId, p.name, p.color, rev, createdAt, updatedAt);
    }
  }
}

async function loadReplayedOps(db: D1Database, userId: string, clientOpIds: string[]): Promise<Map<string, number>> {
  const replayed = new Map<string, number>();
  if (clientOpIds.length === 0) return replayed;
  const sql = `SELECT client_op_id, result_json FROM applied_ops WHERE user_id = ? AND client_op_id IN (${inClause(clientOpIds.length)})`;
  const result = await db.prepare(sql).bind(userId, ...clientOpIds).all<{ client_op_id: string; result_json: string }>();
  for (const row of result.results) {
    try {
      const parsed: unknown = JSON.parse(row.result_json);
      const rev = (parsed as { rev?: unknown }).rev;
      if (typeof rev === 'number' && Number.isSafeInteger(rev)) replayed.set(row.client_op_id, rev);
    } catch {
      // A corrupt replay record is simply treated as "not applied yet".
    }
  }
  return replayed;
}

async function loadCurrentRows(
  db: D1Database,
  userId: string,
  idsByEntity: Record<EntityType, string[]>,
  tableOf: (entity: EntityType) => string,
): Promise<Record<EntityType, Map<string, RowUnion>>> {
  const maps: Record<EntityType, Map<string, RowUnion>> = {
    calendar: new Map<string, RowUnion>(),
    event: new Map<string, RowUnion>(),
    event_override: new Map<string, RowUnion>(),
    tag: new Map<string, RowUnion>(),
  };
  const entities: EntityType[] = ['calendar', 'event', 'event_override', 'tag'];
  for (const entity of entities) {
    const ids = idsByEntity[entity];
    if (ids.length === 0) continue;
    const sql = `SELECT * FROM ${tableOf(entity)} WHERE user_id = ? AND id IN (${inClause(ids.length)})`;
    const result = await db.prepare(sql).bind(userId, ...ids).all<RowUnion>();
    for (const row of result.results) maps[entity].set(row.id, row);
  }
  return maps;
}

async function loadCalendarIds(db: D1Database, userId: string, ids: string[]): Promise<Set<string>> {
  const found = new Set<string>();
  if (ids.length === 0) return found;
  const result = await db
    .prepare(`SELECT id FROM calendars WHERE user_id = ? AND deleted_at IS NULL AND id IN (${inClause(ids.length)})`)
    .bind(userId, ...ids)
    .all<{ id: string }>();
  for (const row of result.results) found.add(row.id);
  return found;
}

async function countCascades(db: D1Database, userId: string, eventIds: string[]): Promise<Map<string, number>> {
  const counts = new Map<string, number>();
  if (eventIds.length === 0) return counts;
  const sql = COUNT_CASCADE_SQL.replace('%s', inClause(eventIds.length));
  const result = await db.prepare(sql).bind(userId, ...eventIds).all<{ event_id: string; c: number }>();
  for (const row of result.results) counts.set(row.event_id, row.c);
  return counts;
}

function buildResults(ops: SyncOp[], replayed: Map<string, number>, decisions: Map<string, Decision>): OpResult[] {
  const results: OpResult[] = [];
  for (const op of ops) {
    const replayedRev = replayed.get(op.clientOpId);
    if (replayedRev !== undefined) {
      results.push({
        clientOpId: op.clientOpId,
        status: 'duplicate',
        rev: replayedRev,
        currentRev: null,
        serverDocument: null,
        reason: null,
      });
      continue;
    }
    const decision = decisions.get(op.clientOpId);
    if (decision === undefined) {
      results.push({
        clientOpId: op.clientOpId,
        status: 'rejected',
        rev: null,
        currentRev: null,
        serverDocument: null,
        reason: 'internal',
      });
      continue;
    }
    results.push({
      clientOpId: op.clientOpId,
      status: decision.status,
      rev: decision.status === 'applied' ? decision.newRev : null,
      currentRev: decision.status === 'conflict' ? decision.currentRev : null,
      serverDocument: decision.status === 'conflict' ? decision.serverDocument : null,
      reason: decision.status === 'rejected' ? decision.reason : null,
    });
  }
  return results;
}

/**
 * Pre-checks the three user-scoped unique indexes before the write batch runs.
 * Marking the later conflicting op as `rejected` keeps the rest of the batch
 * applicable and prevents an HTTP 409 that the client would retry forever.
 */
async function rejectUniqueConstraintConflicts(
  db: D1Database,
  userId: string,
  decisions: Map<string, Decision>,
  currentById: Record<EntityType, Map<string, RowUnion>>,
): Promise<void> {
  await rejectDuplicateDefaultCalendars(db, userId, decisions);
  await rejectDuplicateTagNames(db, userId, decisions, currentById);
  await rejectDuplicateOverrideOccurrences(db, userId, decisions);
}

async function rejectDuplicateDefaultCalendars(
  db: D1Database,
  userId: string,
  decisions: Map<string, Decision>,
): Promise<void> {
  const calendarOps = [...decisions.values()].filter(
    (decision) => decision.status === 'applied' && decision.op.entity === 'calendar',
  );
  if (calendarOps.length === 0) return;

  const currentDefault = await db
    .prepare('SELECT id FROM calendars WHERE user_id = ? AND is_default = 1 AND deleted_at IS NULL LIMIT 1')
    .bind(userId)
    .first<{ id: string }>();
  let defaultId: string | null = currentDefault?.id ?? null;

  for (const decision of calendarOps) {
    if (decision.status !== 'applied') continue;
    if (decision.op.op === 'delete') {
      if (defaultId === decision.op.id) defaultId = null;
      continue;
    }
    if (decision.payload === null) continue;
    const payload = decision.payload as CalendarPayload;
    if (decision.op.id === defaultId) {
      if (!payload.isDefault) defaultId = null;
      continue;
    }
    if (!payload.isDefault) continue;
    if (defaultId === null) {
      defaultId = decision.op.id;
      continue;
    }
    decision.status = 'rejected';
    decision.reason = 'default_calendar_exists';
  }
}

async function rejectDuplicateTagNames(
  db: D1Database,
  userId: string,
  decisions: Map<string, Decision>,
  currentById: Record<EntityType, Map<string, RowUnion>>,
): Promise<void> {
  const tagOps = [...decisions.values()].filter(
    (decision) => decision.status === 'applied' && decision.op.entity === 'tag',
  );
  if (tagOps.length === 0) return;

  const names = new Set<string>();
  const ids = new Set<string>();
  for (const decision of tagOps) {
    ids.add(decision.op.id);
    if (decision.op.op === 'upsert' && decision.payload !== null) {
      names.add((decision.payload as TagPayload).name);
    }
  }

  const clauses: string[] = [];
  const params: string[] = [userId];
  if (names.size > 0) {
    clauses.push(`name IN (${inClause(names.size)})`);
    params.push(...names);
  }
  if (ids.size > 0) {
    clauses.push(`id IN (${inClause(ids.size)})`);
    params.push(...ids);
  }
  const existing = await db
    .prepare(`SELECT id, name FROM tags WHERE user_id = ? AND deleted_at IS NULL AND (${clauses.join(' OR ')})`)
    .bind(...params)
    .all<{ id: string; name: string }>();

  const nameToId = new Map<string, string>();
  const idToName = new Map<string, string>();
  for (const row of existing.results) {
    nameToId.set(row.name, row.id);
    idToName.set(row.id, row.name);
  }
  // Rows in the batch may carry an existing live tag under a name not directly queried
  // (e.g. a delete followed by an upsert of the same id); seed from current rows too.
  for (const decision of tagOps) {
    const row = currentById.tag.get(decision.op.id) as TagRow | undefined;
    if (row === undefined || row.deleted_at !== null) continue;
    if (!nameToId.has(row.name)) nameToId.set(row.name, row.id);
    if (!idToName.has(row.id)) idToName.set(row.id, row.name);
  }

  for (const decision of tagOps) {
    if (decision.status !== 'applied') continue;
    if (decision.op.op === 'delete') {
      const oldName = idToName.get(decision.op.id);
      if (oldName !== undefined && nameToId.get(oldName) === decision.op.id) {
        nameToId.delete(oldName);
      }
      idToName.delete(decision.op.id);
      continue;
    }
    if (decision.payload === null) continue;
    const payload = decision.payload as TagPayload;
    const holder = nameToId.get(payload.name);
    if (holder !== undefined && holder !== decision.op.id) {
      decision.status = 'rejected';
      decision.reason = 'tag_name_taken';
      continue;
    }
    const oldName = idToName.get(decision.op.id);
    if (oldName !== undefined && oldName !== payload.name && nameToId.get(oldName) === decision.op.id) {
      nameToId.delete(oldName);
    }
    nameToId.set(payload.name, decision.op.id);
    idToName.set(decision.op.id, payload.name);
  }
}

async function rejectDuplicateOverrideOccurrences(
  db: D1Database,
  userId: string,
  decisions: Map<string, Decision>,
): Promise<void> {
  const overrideOps = [...decisions.values()].filter(
    (decision) => decision.status === 'applied' && decision.op.entity === 'event_override',
  );
  if (overrideOps.length === 0) return;

  const eventIds = new Set<string>();
  const ids = new Set<string>();
  for (const decision of overrideOps) {
    ids.add(decision.op.id);
    if (decision.op.op === 'upsert' && decision.payload !== null) {
      eventIds.add((decision.payload as OverridePayload).eventId);
    }
  }

  const clauses: string[] = [];
  const params: string[] = [userId];
  if (eventIds.size > 0) {
    clauses.push(`event_id IN (${inClause(eventIds.size)})`);
    params.push(...eventIds);
  }
  if (ids.size > 0) {
    clauses.push(`id IN (${inClause(ids.size)})`);
    params.push(...ids);
  }
  const existing = await db
    .prepare(
      `SELECT id, event_id, occurrence_start_utc FROM event_overrides WHERE user_id = ? AND (${clauses.join(' OR ')})`,
    )
    .bind(...params)
    .all<{ id: string; event_id: string; occurrence_start_utc: number }>();

  const keyToId = new Map<string, string>();
  const idToKey = new Map<string, string>();
  const keyOf = (eventId: string, occurrenceStartUtc: number): string => `${eventId}:${occurrenceStartUtc}`;
  for (const row of existing.results) {
    const key = keyOf(row.event_id, row.occurrence_start_utc);
    keyToId.set(key, row.id);
    idToKey.set(row.id, key);
  }

  for (const decision of overrideOps) {
    if (decision.status !== 'applied') continue;
    if (decision.op.op !== 'upsert' || decision.payload === null) continue;
    const payload = decision.payload as OverridePayload;
    const newKey = keyOf(payload.eventId, payload.occurrenceStartUtc);
    const holder = keyToId.get(newKey);
    if (holder !== undefined && holder !== decision.op.id) {
      decision.status = 'rejected';
      decision.reason = 'override_occurrence_conflict';
      continue;
    }
    const oldKey = idToKey.get(decision.op.id);
    if (oldKey !== undefined && oldKey !== newKey && keyToId.get(oldKey) === decision.op.id) {
      keyToId.delete(oldKey);
    }
    keyToId.set(newKey, decision.op.id);
    idToKey.set(decision.op.id, newKey);
  }
}

/**
 * Applies a batch of client operations.
 *
 * Write set per applied op: entity row + change_log row + applied_ops row, all inside
 * one `db.batch()` (a single D1 transaction). Deleting a recurring master also
 * tombstones its overrides; that cascade is done with two SQL statements using
 * `ROW_NUMBER()` instead of a per-row JS loop.
 */
export async function pushChanges(env: Env, userId: string, request: PushRequest): Promise<PushOutcome> {
  const db = env.DB;
  const serverNow = Date.now();
  const ops = request.ops;
  if (ops.length > MAX_OPS_PER_PUSH) throw ApiError.badRequest('too_many_ops');
  if (new Set(ops.map((op) => op.clientOpId)).size !== ops.length) {
    throw ApiError.badRequest('duplicate_client_op_id');
  }

  const replayed = await loadReplayedOps(
    db,
    userId,
    ops.map((op) => op.clientOpId),
  );

  // Every pass below is bounded by MAX_OPS_PER_PUSH and does O(1) work per item.
  const fresh = ops.filter((op) => !replayed.has(op.clientOpId));

  const idsByEntity: Record<EntityType, string[]> = { calendar: [], event: [], event_override: [], tag: [] };
  for (const op of fresh) idsByEntity[op.entity].push(op.id);

  const currentById = await loadCurrentRows(db, userId, idsByEntity, (entity) => {
    switch (entity) {
      case 'calendar':
        return 'calendars';
      case 'event':
        return 'events';
      case 'event_override':
        return 'event_overrides';
      case 'tag':
        return 'tags';
    }
  });

  const payloads = new Map<string, EntityPayload>();
  const payloadErrors = new Map<string, string>();
  for (const op of fresh) {
    if (op.op !== 'upsert') continue;
    const parsed = entityPayloadSchemas[op.entity].safeParse(op.data);
    if (!parsed.success) {
      payloadErrors.set(op.clientOpId, 'invalid_payload');
      continue;
    }
    const payload = parsed.data as EntityPayload;
    const payloadId = (payload as { id?: string }).id;
    if (payloadId !== undefined && payloadId !== op.id) {
      payloadErrors.set(op.clientOpId, 'payload_id_mismatch');
      continue;
    }
    payloads.set(op.clientOpId, payload);
  }

  const referencedCalendarIds = new Set<string>();
  for (const payload of payloads.values()) {
    if ('calendarId' in payload) referencedCalendarIds.add(payload.calendarId);
  }
  const liveCalendars = await loadCalendarIds(db, userId, [...referencedCalendarIds]);

  // An event may reference a calendar created in the very same batch, so pre-accept the
  // calendars that this push is about to create/update. Without this, a client bootstrap
  // (calendar + first event in one atomic push) would always fail with calendar_not_found.
  const liveCalendarsBefore = new Set(liveCalendars);
  for (const op of fresh) {
    if (op.entity !== 'calendar' || op.op !== 'upsert' || !payloads.has(op.clientOpId)) continue;
    const row = currentById.calendar.get(op.id) ?? null;
    const verdict = decideOp('upsert', op.baseRev, row === null ? null : { rev: row.rev });
    if (verdict.status === 'applied') liveCalendars.add(op.id);
  }

  const decisions = new Map<string, Decision>();
  const cascadeTargets: string[] = [];

  for (const op of fresh) {
    const decision: Decision = {
      clientOpId: op.clientOpId,
      op,
      status: 'rejected',
      reason: null,
      currentRev: null,
      serverDocument: null,
      payload: payloads.get(op.clientOpId) ?? null,
      newRev: null,
      cascadeCount: 0,
      cascadeStart: null,
    };
    decisions.set(op.clientOpId, decision);

    const payloadError = payloadErrors.get(op.clientOpId);
    if (payloadError !== undefined) {
      decision.reason = payloadError;
      continue;
    }

    const row = currentById[op.entity].get(op.id) ?? null;
    const verdict = decideOp(op.op, op.baseRev, row === null ? null : { rev: row.rev });

    if (verdict.status === 'rejected') {
      decision.reason = verdict.reason;
      continue;
    }
    if (verdict.status === 'conflict') {
      decision.status = 'conflict';
      decision.currentRev = row === null ? null : row.rev;
      decision.serverDocument = row === null ? null : documentOf(op.entity, row);
      continue;
    }

    if (op.op === 'upsert' && op.entity === 'event') {
      const payload = decision.payload as EventPayload;
      if (payload.rrule !== null && payload.rrule !== undefined) {
        const check = checkRrule(payload.rrule);
        if (!check.ok) {
          decision.reason = check.reason;
          continue;
        }
      }
      if (!liveCalendars.has(payload.calendarId)) {
        decision.reason = 'calendar_not_found';
        continue;
      }
    }

    decision.status = 'applied';
    if (op.op === 'delete' && op.entity === 'event' && row !== null && 'rrule' in row && row.rrule !== null) {
      cascadeTargets.push(op.id);
    }
  }

  // Unique indexes (`ux_calendars_default`, `ux_tags_name`, `ux_overrides_occurrence`)
  // are enforced by D1 at batch commit time. Detect them before allocating revs and
  // turn the offending op into an op-level rejection instead of failing the whole batch
  // with HTTP 409 (which would make the client retry the same batch forever).
  await rejectUniqueConstraintConflicts(db, userId, decisions, currentById);

  // A rejected calendar create must not keep its same-batch events "pre-accepted".
  for (const decision of decisions.values()) {
    if (
      decision.status === 'rejected' &&
      decision.op.entity === 'calendar' &&
      !liveCalendarsBefore.has(decision.op.id)
    ) {
      liveCalendars.delete(decision.op.id);
    }
  }
  for (const decision of decisions.values()) {
    if (
      decision.status !== 'applied' ||
      decision.op.op !== 'upsert' ||
      decision.op.entity !== 'event' ||
      decision.payload === null
    ) {
      continue;
    }
    const payload = decision.payload as EventPayload;
    if (!liveCalendars.has(payload.calendarId)) {
      decision.status = 'rejected';
      decision.reason = 'calendar_not_found';
    }
  }

  if (cascadeTargets.length > 0) {
    const counts = await countCascades(db, userId, cascadeTargets);
    for (const decision of decisions.values()) {
      if (decision.status === 'applied' && decision.op.op === 'delete' && decision.op.entity === 'event') {
        decision.cascadeCount = counts.get(decision.op.id) ?? 0;
      }
    }
  }

  if (request.atomic) {
    const hasFailure = [...decisions.values()].some((decision) => decision.status !== 'applied');
    if (hasFailure) {
      return { committed: false, results: buildResults(ops, replayed, decisions), cursor: await readRevCounter(db, userId) };
    }
  }

  let totalRows = 0;
  for (const decision of decisions.values()) {
    if (decision.status !== 'applied') continue;
    totalRows += 1 + decision.cascadeCount;
  }

  let endRev = await readRevCounter(db, userId);
  if (totalRows > 0) {
    endRev = await allocateRevEnd(db, userId, totalRows);
    let nextRev = endRev - totalRows + 1;
    for (const decision of decisions.values()) {
      if (decision.status !== 'applied') continue;
      decision.newRev = nextRev;
      nextRev += 1;
      if (decision.cascadeCount > 0) {
        decision.cascadeStart = nextRev;
        nextRev += decision.cascadeCount;
      }
    }

    const statements: D1PreparedStatement[] = [];
    for (const decision of decisions.values()) {
      if (decision.status !== 'applied' || decision.newRev === null) continue;
      const rev = decision.newRev;
      const clientUpdatedAt = clampClientTime(decision.op.clientUpdatedAt, serverNow);

      if (decision.op.op === 'upsert' && decision.payload !== null) {
        statements.push(bindUpsert(db, decision.op.entity, userId, decision.op.id, rev, decision.payload, serverNow));
      } else {
        statements.push(db.prepare(DELETE_SQL[decision.op.entity]).bind(clientUpdatedAt, rev, clientUpdatedAt, decision.op.id, userId));
      }

      statements.push(db.prepare(INSERT_CHANGE_SQL).bind(userId, rev, decision.op.entity, decision.op.id, decision.op.op, serverNow));
      statements.push(
        db
          .prepare(INSERT_APPLIED_OP_SQL)
          .bind(userId, decision.op.clientOpId, rev, JSON.stringify({ status: 'applied', rev }), serverNow),
      );

      if (decision.cascadeCount > 0 && decision.cascadeStart !== null) {
        statements.push(
          db.prepare(CASCADE_OVERRIDES_SQL).bind(userId, decision.op.id, clientUpdatedAt, decision.cascadeStart, clientUpdatedAt),
        );
        statements.push(
          db
            .prepare(CASCADE_OVERRIDES_LOG_SQL)
            .bind(serverNow, userId, decision.op.id, decision.cascadeStart, decision.cascadeStart + decision.cascadeCount - 1),
        );
      }
    }

    try {
      await db.batch(statements);
    } catch (error) {
      const message = error instanceof Error ? error.message : '';
      if (message.includes('UNIQUE constraint failed')) {
        const constraint = message.split('UNIQUE constraint failed:')[1]?.trim() ?? 'unknown';
        throw ApiError.conflict('unique_constraint_violation', { constraint });
      }
      if (message.includes('CHECK constraint failed')) {
        const constraint = message.split('CHECK constraint failed:')[1]?.trim() ?? 'unknown';
        throw ApiError.badRequest('check_constraint_violation', { constraint });
      }
      throw error;
    }
  }

  await maybePrune(db, userId, serverNow);
  return { committed: true, results: buildResults(ops, replayed, decisions), cursor: endRev };
}

async function maybePrune(db: Env['DB'], userId: string, now: number): Promise<void> {
  const last = lastPruneAtByUser.get(userId) ?? 0;
  if (now - last < RETENTION_PRUNE_INTERVAL_MS) return;
  // Mark first to avoid concurrent push storms retrying the same prune.
  lastPruneAtByUser.set(userId, now);
  try {
    await pruneSyncLogs(db, userId, now);
  } catch (error) {
    // Retention is best-effort: failing to prune must not fail a committed push.
    console.error('retention_prune_failed', userId, error instanceof Error ? error.message : 'unknown');
  }
}
