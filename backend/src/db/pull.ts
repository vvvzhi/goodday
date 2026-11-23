import type { EntityType } from '../env';
import { ApiError } from '../lib/errors';
import type { CalendarDoc, ChangeDoc, EventDoc, OverrideDoc, TagDoc } from '../schemas';
import {
  TABLE,
  inClause,
  toCalendarDoc,
  toEventDoc,
  toOverrideDoc,
  toTagDoc,
  type CalendarRow,
  type ChangeLogRow,
  type EventRow,
  type OverrideRow,
  type TagRow,
} from './rows';

export interface PullResult {
  changes: ChangeDoc[];
  nextCursor: number;
  hasMore: boolean;
  oldestAvailableRev: number;
}

type RowUnion = CalendarRow | EventRow | OverrideRow | TagRow;

async function loadRows(db: D1Database, entity: EntityType, userId: string, ids: string[]): Promise<RowUnion[]> {
  if (ids.length === 0) return [];
  const sql = `SELECT * FROM ${TABLE[entity]} WHERE user_id = ? AND id IN (${inClause(ids.length)})`;
  const result = await db.prepare(sql).bind(userId, ...ids).all<RowUnion>();
  return result.results;
}

function documentOf(entity: EntityType, row: RowUnion): CalendarDoc | EventDoc | OverrideDoc | TagDoc {
  switch (entity) {
    case 'calendar':
      return toCalendarDoc(row as CalendarRow);
    case 'event':
      return toEventDoc(row as EventRow);
    case 'event_override':
      return toOverrideDoc(row as OverrideRow);
    case 'tag':
      return toTagDoc(row as TagRow);
  }
}

function changeOf(
  entity: EntityType,
  id: string,
  rev: number,
  document: CalendarDoc | EventDoc | OverrideDoc | TagDoc | null,
): ChangeDoc {
  switch (entity) {
    case 'calendar':
      return { entity: 'calendar', id, rev, deleted: document === null, data: document as CalendarDoc | null };
    case 'event':
      return { entity: 'event', id, rev, deleted: document === null, data: document as EventDoc | null };
    case 'event_override':
      return { entity: 'event_override', id, rev, deleted: document === null, data: document as OverrideDoc | null };
    case 'tag':
      return { entity: 'tag', id, rev, deleted: document === null, data: document as TagDoc | null };
  }
}

/**
 * One index range scan on change_log + at most four detail queries.
 * No per-row queries, no RRULE expansion.
 */
export async function pullChanges(
  db: D1Database,
  userId: string,
  since: number,
  limit: number,
): Promise<PullResult> {
  const user = await db
    .prepare('SELECT min_retained_rev FROM users WHERE id = ?')
    .bind(userId)
    .first<{ min_retained_rev: number }>();
  const oldestAvailableRev = user?.min_retained_rev ?? 0;
  if (since < oldestAvailableRev) {
    throw new ApiError('cursor_too_old', 409, 'cursor_too_old', { oldestAvailableRev });
  }

  const page = await db
    .prepare('SELECT rev, entity, entity_id, op FROM change_log WHERE user_id = ? AND rev > ? ORDER BY rev LIMIT ?')
    .bind(userId, since, limit + 1)
    .all<ChangeLogRow>();

  const rows = page.results;
  const hasMore = rows.length > limit;
  const items = hasMore ? rows.slice(0, limit) : rows;

  const idsByEntity: Record<EntityType, string[]> = { calendar: [], event: [], event_override: [], tag: [] };
  for (const item of items) idsByEntity[item.entity].push(item.entity_id);

  const calendarDocs = new Map<string, CalendarDoc>();
  for (const row of await loadRows(db, 'calendar', userId, idsByEntity.calendar)) {
    calendarDocs.set(row.id, toCalendarDoc(row as CalendarRow));
  }
  const eventDocs = new Map<string, EventDoc>();
  for (const row of await loadRows(db, 'event', userId, idsByEntity.event)) {
    eventDocs.set(row.id, toEventDoc(row as EventRow));
  }
  const overrideDocs = new Map<string, OverrideDoc>();
  for (const row of await loadRows(db, 'event_override', userId, idsByEntity.event_override)) {
    overrideDocs.set(row.id, toOverrideDoc(row as OverrideRow));
  }
  const tagDocs = new Map<string, TagDoc>();
  for (const row of await loadRows(db, 'tag', userId, idsByEntity.tag)) {
    tagDocs.set(row.id, toTagDoc(row as TagRow));
  }

  const changes: ChangeDoc[] = [];
  for (const item of items) {
    if (item.op === 'delete') {
      changes.push(changeOf(item.entity, item.entity_id, item.rev, null));
      continue;
    }
    const document =
      item.entity === 'calendar'
        ? (calendarDocs.get(item.entity_id) ?? null)
        : item.entity === 'event'
          ? (eventDocs.get(item.entity_id) ?? null)
          : item.entity === 'event_override'
            ? (overrideDocs.get(item.entity_id) ?? null)
            : (tagDocs.get(item.entity_id) ?? null);
    changes.push(changeOf(item.entity, item.entity_id, item.rev, document));
  }

  const nextCursor = items.length > 0 ? (items[items.length - 1]?.rev ?? since) : since;
  return { changes, nextCursor, hasMore, oldestAvailableRev };
}

export { documentOf };
