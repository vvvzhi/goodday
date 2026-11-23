import 'package:collection/collection.dart';

import '../../domain/domain.dart';
import '../db/local_store.dart';

/// 事件读写门面。
///
/// 重复系列的“此次 / 全部”语义：
/// * 改整个系列 → `update(event)`；
/// * 只改某一次 → [modifyOccurrence]（写 `EventOverride(kind=modified)`）；
/// * 只删某一次 → [deleteOccurrence]（写 `EventOverride(kind=deleted)`）；
/// * 恢复某一次 → [restoreOccurrence]（软删除该 override）。
class EventRepository {
  EventRepository(this._store);

  final LocalStore _store;

  Future<List<EventInstance>> instancesInRange(int startUtc, int endUtc) =>
      _store.instancesInRange(startUtc, endUtc);

  Stream<List<EventInstance>> watchInstancesInRange(int startUtc, int endUtc) =>
      _store.watchInstancesInRange(startUtc, endUtc);

  Future<Event?> byId(String id) => _store.event(id);

  Future<List<EventOverride>> overrides(String eventId) =>
      _store.overridesForEvent(eventId);

  Future<Event> create({
    required String calendarId,
    required String title,
    required int startUtc,
    required int endUtc,
    required String timezone,
    bool isAllDay = false,
    String? allDayStartDate,
    String? allDayEndDate,
    String? description,
    String? location,
    String? rrule,
    List<String> tagIds = const <String>[],
    List<Reminder> reminders = const <Reminder>[],
    EventStatus status = EventStatus.confirmed,
  }) {
    if (isAllDay && (allDayStartDate == null || allDayEndDate == null)) {
      throw ArgumentError('全天事件必须同时提供 allDayStartDate / allDayEndDate');
    }
    final int now = _store.nowMillis();
    return _store.saveEvent(
      Event(
        id: _store.nextId(),
        calendarId: calendarId,
        title: title,
        description: description,
        location: location,
        startUtc: startUtc,
        endUtc: endUtc,
        timezone: timezone,
        isAllDay: isAllDay,
        allDayStartDate: allDayStartDate,
        allDayEndDate: allDayEndDate,
        rrule: rrule,
        tagIds: tagIds,
        reminders: reminders,
        status: status,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<Event> update(Event event) => _store.saveEvent(event);

  Future<void> delete(String id) => _store.deleteEvent(id);

  /// 只改某一次：把该次出现整体替换成新快照。
  Future<EventOverride> modifyOccurrence({
    required Event event,
    required int occurrenceStartUtc,
    required int startUtc,
    required int endUtc,
    String? title,
    String? description,
    String? location,
    List<Reminder>? reminders,
    bool isAllDay = false,
    String? allDayStartDate,
    String? allDayEndDate,
  }) async {
    final EventOverride? existing = (await _store.overridesForEvent(event.id))
        .firstWhereOrNull(
          (EventOverride o) =>
              o.occurrenceStartUtc == occurrenceStartUtc &&
              o.kind == OverrideKind.modified,
        );
    final int now = _store.nowMillis();
    return _store.saveOverride(
      EventOverride(
        id: existing?.id ?? _store.nextId(),
        eventId: event.id,
        occurrenceStartUtc: occurrenceStartUtc,
        kind: OverrideKind.modified,
        isAllDay: isAllDay,
        title: title ?? event.title,
        description: description ?? event.description,
        location: location ?? event.location,
        startUtc: startUtc,
        endUtc: endUtc,
        timezone: event.timezone,
        allDayStartDate: allDayStartDate,
        allDayEndDate: allDayEndDate,
        reminders: reminders ?? event.reminders,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }

  /// 只删某一次（等价 EXDATE）。
  Future<EventOverride> deleteOccurrence({
    required Event event,
    required int occurrenceStartUtc,
  }) async {
    final EventOverride? existing = (await _store.overridesForEvent(event.id))
        .firstWhereOrNull(
          (EventOverride o) => o.occurrenceStartUtc == occurrenceStartUtc,
        );
    final int now = _store.nowMillis();
    return _store.saveOverride(
      EventOverride(
        id: existing?.id ?? _store.nextId(),
        eventId: event.id,
        occurrenceStartUtc: occurrenceStartUtc,
        kind: OverrideKind.deleted,
        isAllDay: event.isAllDay,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }

  /// 恢复某一次（软删除对应 override，让主规则重新生效）。
  Future<void> restoreOccurrence({
    required String eventId,
    required int occurrenceStartUtc,
  }) async {
    final EventOverride? existing = (await _store.overridesForEvent(eventId))
        .firstWhereOrNull(
          (EventOverride o) => o.occurrenceStartUtc == occurrenceStartUtc,
        );
    if (existing == null) return;
    await _store.deleteOverride(existing.id);
  }
}
