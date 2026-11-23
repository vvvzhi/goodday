import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/domain.dart';
import 'database.dart';

/// Drift 行 ↔ 领域模型 / Companion 的映射。
///
/// 分工：
/// * 领域模型只关心业务字段；
/// * 同步元数据（`rev` / `syncState` / `clientOpId`）只在 DB 行里；
/// * `*Companion` 一律写全量列，避免 `Value.absent()` 把已有列清空。

Calendar calendarFromRow(CalendarRow row) {
  return Calendar(
    id: row.id,
    name: row.name,
    color: row.color,
    sortOrder: row.sortOrder,
    isVisible: row.isVisible,
    isDefault: row.isDefault,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}

Tag tagFromRow(TagRow row) {
  return Tag(
    id: row.id,
    name: row.name,
    color: row.color,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}

Event eventFromRow(EventRow row) {
  return Event(
    id: row.id,
    calendarId: row.calendarId,
    title: row.title,
    description: row.description,
    location: row.location,
    startUtc: row.startUtc,
    endUtc: row.endUtc,
    timezone: row.timezone,
    isAllDay: row.isAllDay,
    allDayStartDate: row.allDayStartDate,
    allDayEndDate: row.allDayEndDate,
    rrule: row.rrule,
    tagIds: row.tagIds,
    reminders: row.reminders,
    status: EventStatus.fromWire(row.status),
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}

EventOverride overrideFromRow(EventOverrideRow row) {
  return EventOverride(
    id: row.id,
    eventId: row.eventId,
    occurrenceStartUtc: row.occurrenceStartUtc,
    kind: OverrideKind.fromWire(row.kind),
    isAllDay: row.isAllDay,
    title: row.title,
    description: row.description,
    location: row.location,
    startUtc: row.startUtc,
    endUtc: row.endUtc,
    timezone: row.timezone,
    allDayStartDate: row.allDayStartDate,
    allDayEndDate: row.allDayEndDate,
    reminders: row.reminders,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}

CalendarsCompanion calendarCompanion(
  Calendar calendar, {
  required SyncState syncState,
  int? rev,
  String? clientOpId,
}) {
  return CalendarsCompanion(
    id: Value<String>(calendar.id),
    name: Value<String>(calendar.name),
    color: Value<String>(calendar.color),
    sortOrder: Value<int>(calendar.sortOrder),
    isVisible: Value<bool>(calendar.isVisible),
    isDefault: Value<bool>(calendar.isDefault),
    createdAt: Value<int>(calendar.createdAt),
    updatedAt: Value<int>(calendar.updatedAt),
    deletedAt: Value<int?>(calendar.deletedAt),
    rev: Value<int?>(rev),
    syncState: Value<String>(syncState.wireName),
    clientOpId: Value<String?>(clientOpId),
  );
}

TagsCompanion tagCompanion(
  Tag tag, {
  required SyncState syncState,
  int? rev,
  String? clientOpId,
}) {
  return TagsCompanion(
    id: Value<String>(tag.id),
    name: Value<String>(tag.name),
    color: Value<String>(tag.color),
    createdAt: Value<int>(tag.createdAt),
    updatedAt: Value<int>(tag.updatedAt),
    deletedAt: Value<int?>(tag.deletedAt),
    rev: Value<int?>(rev),
    syncState: Value<String>(syncState.wireName),
    clientOpId: Value<String?>(clientOpId),
  );
}

EventsCompanion eventCompanion(
  Event event, {
  required SyncState syncState,
  int? rev,
  String? clientOpId,
}) {
  return EventsCompanion(
    id: Value<String>(event.id),
    calendarId: Value<String>(event.calendarId),
    title: Value<String>(event.title),
    description: Value<String?>(event.description),
    location: Value<String?>(event.location),
    startUtc: Value<int>(event.startUtc),
    endUtc: Value<int>(event.endUtc),
    timezone: Value<String>(event.timezone),
    isAllDay: Value<bool>(event.isAllDay),
    allDayStartDate: Value<String?>(event.allDayStartDate),
    allDayEndDate: Value<String?>(event.allDayEndDate),
    rrule: Value<String?>(event.rrule),
    tagIds: Value<List<String>>(event.tagIds),
    reminders: Value<List<Reminder>>(event.reminders),
    status: Value<String>(event.status.wireName),
    createdAt: Value<int>(event.createdAt),
    updatedAt: Value<int>(event.updatedAt),
    deletedAt: Value<int?>(event.deletedAt),
    rev: Value<int?>(rev),
    syncState: Value<String>(syncState.wireName),
    clientOpId: Value<String?>(clientOpId),
  );
}

EventOverridesCompanion overrideCompanion(
  EventOverride override, {
  required SyncState syncState,
  int? rev,
  String? clientOpId,
}) {
  return EventOverridesCompanion(
    id: Value<String>(override.id),
    eventId: Value<String>(override.eventId),
    occurrenceStartUtc: Value<int>(override.occurrenceStartUtc),
    kind: Value<String>(override.kind.wireName),
    isAllDay: Value<bool>(override.isAllDay),
    title: Value<String?>(override.title),
    description: Value<String?>(override.description),
    location: Value<String?>(override.location),
    startUtc: Value<int?>(override.startUtc),
    endUtc: Value<int?>(override.endUtc),
    timezone: Value<String?>(override.timezone),
    allDayStartDate: Value<String?>(override.allDayStartDate),
    allDayEndDate: Value<String?>(override.allDayEndDate),
    reminders: Value<List<Reminder>>(override.reminders),
    createdAt: Value<int>(override.createdAt),
    updatedAt: Value<int>(override.updatedAt),
    deletedAt: Value<int?>(override.deletedAt),
    rev: Value<int?>(rev),
    syncState: Value<String>(syncState.wireName),
    clientOpId: Value<String?>(clientOpId),
  );
}

OutboxEntriesCompanion outboxCompanion(
  PendingChange change, {
  required int createdAt,
  int attempts = 0,
}) {
  return OutboxEntriesCompanion(
    clientOpId: Value<String>(change.clientOpId),
    entity: Value<String>(change.entity.wireName),
    op: Value<String>(change.kind.wireName),
    entityId: Value<String>(change.entityId),
    baseRev: Value<int?>(change.baseRev),
    clientUpdatedAt: Value<int>(change.clientUpdatedAt),
    payload: Value<String?>(
      change.payload == null ? null : jsonEncode(change.payload),
    ),
    createdAt: Value<int>(createdAt),
    attempts: Value<int>(attempts),
  );
}
