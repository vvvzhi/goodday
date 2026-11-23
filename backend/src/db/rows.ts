import type { EntityType } from '../env';
import type { CalendarDoc, EventDoc, OverrideDoc, TagDoc } from '../schemas';

export interface CalendarRow {
  id: string;
  user_id: string;
  name: string;
  color: string;
  sort_order: number;
  is_visible: number;
  is_default: number;
  deleted_at: number | null;
  rev: number;
  created_at: number;
  updated_at: number;
}

export interface EventRow {
  id: string;
  user_id: string;
  calendar_id: string;
  title: string;
  description: string | null;
  location: string | null;
  start_utc: number;
  end_utc: number;
  timezone: string;
  is_all_day: number;
  all_day_start_date: string | null;
  all_day_end_date: string | null;
  rrule: string | null;
  tag_ids: string;
  reminders: string;
  status: 'confirmed' | 'tentative' | 'cancelled';
  deleted_at: number | null;
  rev: number;
  created_at: number;
  updated_at: number;
}

export interface OverrideRow {
  id: string;
  user_id: string;
  event_id: string;
  occurrence_start_utc: number;
  kind: 'modified' | 'deleted';
  title: string | null;
  description: string | null;
  location: string | null;
  start_utc: number | null;
  end_utc: number | null;
  timezone: string | null;
  is_all_day: number;
  all_day_start_date: string | null;
  all_day_end_date: string | null;
  reminders: string | null;
  deleted_at: number | null;
  rev: number;
  created_at: number;
  updated_at: number;
}

export interface TagRow {
  id: string;
  user_id: string;
  name: string;
  color: string;
  deleted_at: number | null;
  rev: number;
  created_at: number;
  updated_at: number;
}

export interface ChangeLogRow {
  rev: number;
  entity: EntityType;
  entity_id: string;
  op: 'upsert' | 'delete';
}

export const TABLE: Record<EntityType, string> = {
  calendar: 'calendars',
  event: 'events',
  event_override: 'event_overrides',
  tag: 'tags',
};

export interface ReminderValue {
  id: string;
  minutesBefore: number;
  enabled: boolean;
}

export function parseJsonArray(value: string | null): unknown[] {
  if (value === null || value === '') return [];
  try {
    const parsed: unknown = JSON.parse(value);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

export function parseReminders(value: string | null): ReminderValue[] {
  const raw = parseJsonArray(value);
  const out: ReminderValue[] = [];
  for (const item of raw) {
    if (typeof item !== 'object' || item === null) continue;
    const record = item as Record<string, unknown>;
    const id = record['id'];
    const minutesBefore = record['minutesBefore'];
    const enabled = record['enabled'];
    if (typeof id === 'string' && typeof minutesBefore === 'number' && typeof enabled === 'boolean') {
      out.push({ id, minutesBefore, enabled });
    }
  }
  return out;
}

export function parseTagIds(value: string | null): string[] {
  return parseJsonArray(value).filter((item): item is string => typeof item === 'string');
}

export function toCalendarDoc(row: CalendarRow): CalendarDoc {
  return {
    id: row.id,
    name: row.name,
    color: row.color,
    sortOrder: row.sort_order,
    isVisible: row.is_visible === 1,
    isDefault: row.is_default === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    deletedAt: row.deleted_at,
  };
}

export function toEventDoc(row: EventRow): EventDoc {
  return {
    id: row.id,
    calendarId: row.calendar_id,
    title: row.title,
    description: row.description,
    location: row.location,
    startUtc: row.start_utc,
    endUtc: row.end_utc,
    timezone: row.timezone,
    isAllDay: row.is_all_day === 1,
    allDayStartDate: row.all_day_start_date,
    allDayEndDate: row.all_day_end_date,
    rrule: row.rrule,
    tagIds: parseTagIds(row.tag_ids),
    reminders: parseReminders(row.reminders),
    status: row.status,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    deletedAt: row.deleted_at,
  };
}

export function toOverrideDoc(row: OverrideRow): OverrideDoc {
  return {
    id: row.id,
    eventId: row.event_id,
    occurrenceStartUtc: row.occurrence_start_utc,
    kind: row.kind,
    isAllDay: row.is_all_day === 1,
    title: row.title,
    description: row.description,
    location: row.location,
    startUtc: row.start_utc,
    endUtc: row.end_utc,
    timezone: row.timezone,
    allDayStartDate: row.all_day_start_date,
    allDayEndDate: row.all_day_end_date,
    reminders: parseReminders(row.reminders),
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    deletedAt: row.deleted_at,
  };
}

export function toTagDoc(row: TagRow): TagDoc {
  return {
    id: row.id,
    name: row.name,
    color: row.color,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    deletedAt: row.deleted_at,
  };
}

/**
 * Upserts keep the original `created_at` (it is absent from the DO UPDATE list) and
 * always clear `deleted_at`: an upsert on a tombstone is a resurrection.
 */
export const UPSERT_SQL: Record<EntityType, string> = {
  calendar: `INSERT INTO calendars
      (id, user_id, name, color, sort_order, is_visible, is_default, deleted_at, rev, created_at, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      name = excluded.name,
      color = excluded.color,
      sort_order = excluded.sort_order,
      is_visible = excluded.is_visible,
      is_default = excluded.is_default,
      deleted_at = NULL,
      rev = excluded.rev,
      updated_at = excluded.updated_at`,
  event: `INSERT INTO events
      (id, user_id, calendar_id, title, description, location, start_utc, end_utc, timezone,
       is_all_day, all_day_start_date, all_day_end_date, rrule, tag_ids, reminders, status,
       deleted_at, rev, created_at, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      calendar_id = excluded.calendar_id,
      title = excluded.title,
      description = excluded.description,
      location = excluded.location,
      start_utc = excluded.start_utc,
      end_utc = excluded.end_utc,
      timezone = excluded.timezone,
      is_all_day = excluded.is_all_day,
      all_day_start_date = excluded.all_day_start_date,
      all_day_end_date = excluded.all_day_end_date,
      rrule = excluded.rrule,
      tag_ids = excluded.tag_ids,
      reminders = excluded.reminders,
      status = excluded.status,
      deleted_at = NULL,
      rev = excluded.rev,
      updated_at = excluded.updated_at`,
  event_override: `INSERT INTO event_overrides
      (id, user_id, event_id, occurrence_start_utc, kind, title, description, location,
       start_utc, end_utc, timezone, is_all_day, all_day_start_date, all_day_end_date,
       reminders, deleted_at, rev, created_at, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      event_id = excluded.event_id,
      occurrence_start_utc = excluded.occurrence_start_utc,
      kind = excluded.kind,
      title = excluded.title,
      description = excluded.description,
      location = excluded.location,
      start_utc = excluded.start_utc,
      end_utc = excluded.end_utc,
      timezone = excluded.timezone,
      is_all_day = excluded.is_all_day,
      all_day_start_date = excluded.all_day_start_date,
      all_day_end_date = excluded.all_day_end_date,
      reminders = excluded.reminders,
      deleted_at = NULL,
      rev = excluded.rev,
      updated_at = excluded.updated_at`,
  tag: `INSERT INTO tags
      (id, user_id, name, color, deleted_at, rev, created_at, updated_at)
    VALUES (?, ?, ?, ?, NULL, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      name = excluded.name,
      color = excluded.color,
      deleted_at = NULL,
      rev = excluded.rev,
      updated_at = excluded.updated_at`,
};

export const DELETE_SQL: Record<EntityType, string> = {
  calendar: 'UPDATE calendars SET deleted_at = ?, rev = ?, updated_at = ? WHERE id = ? AND user_id = ?',
  event: 'UPDATE events SET deleted_at = ?, rev = ?, updated_at = ? WHERE id = ? AND user_id = ?',
  event_override: 'UPDATE event_overrides SET deleted_at = ?, rev = ?, updated_at = ? WHERE id = ? AND user_id = ?',
  tag: 'UPDATE tags SET deleted_at = ?, rev = ?, updated_at = ? WHERE id = ? AND user_id = ?',
};

export const INSERT_CHANGE_SQL =
  'INSERT INTO change_log (user_id, rev, entity, entity_id, op, created_at) VALUES (?, ?, ?, ?, ?, ?)';

export const INSERT_APPLIED_OP_SQL =
  'INSERT INTO applied_ops (user_id, client_op_id, rev, result_json, applied_at) VALUES (?, ?, ?, ?, ?)';

/**
 * Cascade tombstone for the overrides of a deleted recurring master.
 * `ROW_NUMBER()` hands out distinct revisions inside SQL, so no per-row JS loop
 * (and no O(n) statement count) is needed for a series with many exceptions.
 */
export const CASCADE_OVERRIDES_SQL = `WITH targets AS (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS rn
    FROM event_overrides
    WHERE user_id = ? AND event_id = ? AND deleted_at IS NULL
  )
  UPDATE event_overrides
  SET deleted_at = ?, rev = ? + targets.rn - 1, updated_at = ?
  FROM targets
  WHERE event_overrides.id = targets.id`;

/** Change-log rows for exactly the revisions the cascade just assigned. */
export const CASCADE_OVERRIDES_LOG_SQL = `INSERT INTO change_log (user_id, rev, entity, entity_id, op, created_at)
  SELECT user_id, rev, 'event_override', id, 'delete', ?
  FROM event_overrides
  WHERE user_id = ? AND event_id = ? AND rev >= ? AND rev <= ?`;

export const COUNT_CASCADE_SQL =
  'SELECT event_id, COUNT(*) AS c FROM event_overrides WHERE user_id = ? AND deleted_at IS NULL AND event_id IN (%s) GROUP BY event_id';

export function inClause(count: number): string {
  return new Array(count).fill('?').join(', ');
}
