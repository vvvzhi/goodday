import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/providers.dart';
import '../../core/repositories/event_repository.dart';
import '../../core/settings/app_settings.dart';
import '../../domain/domain.dart';
import '../state/view_state.dart';
import 'editor_draft_factory.dart';
import 'event_draft.dart';
import 'recurrence_spec.dart';

const Uuid _uuid = Uuid();

/// 编辑器状态：null 表示面板关闭。
///
/// 文本字段由面板自己持有（避免每次重建丢光标），提交时把最终值传给 [save]；
/// 日期、重复、提醒等结构化字段直接写回这里。
///
/// 草稿构造、墙上时间 → UTC 的换算是纯函数，见 `editor_draft_factory.dart`。
class EventEditorController extends Notifier<EventDraft?> {
  int _revision = 0;

  @override
  EventDraft? build() => null;

  void close() => state = null;

  void patch(EventDraft Function(EventDraft current) transform) {
    final EventDraft? current = state;
    if (current == null) return;
    state = transform(current);
  }

  Future<void> openNew({
    required DateTime day,
    int hour = 9,
    int minute = 0,
    int durationMinutes = 60,
  }) async {
    final List<int> defaultReminders = ref
        .read(appSettingsProvider)
        .defaultReminderMinutes;
    final EventDraft draft = buildNewDraft(
      revision: ++_revision,
      day: day,
      calendarId: await _defaultCalendarId(),
      hour: hour,
      minute: minute,
      durationMinutes: durationMinutes,
      reminders: <Reminder>[
        for (final int minutesBefore in defaultReminders)
          Reminder(id: _uuid.v7(), minutesBefore: minutesBefore, enabled: true),
      ],
    );
    state = draft;
  }

  Future<void> openInstance(EventInstance instance) async {
    final Event? master = await ref
        .read(eventRepositoryProvider)
        .byId(instance.eventId);
    if (master == null) return;
    state = buildDraftFromInstance(
      revision: ++_revision,
      master: master,
      instance: instance,
      dates: ref.read(civilDatesProvider),
    );
  }

  // ------------------------------------------------------------- 结构化字段

  void setAllDay(bool value) =>
      patch((EventDraft draft) => applyAllDay(draft, value));

  void setStart(DateTime value) =>
      patch((EventDraft draft) => applyStart(draft, value));

  void setEnd(DateTime value) =>
      patch((EventDraft draft) => applyEnd(draft, value));

  void setCalendar(String calendarId) =>
      patch((EventDraft draft) => draft.copyWith(calendarId: calendarId));

  void setRecurrence(RecurrenceSpec spec) {
    final String? rrule = spec.toRrule(timeZone: ref.read(appTimeZoneProvider));
    patch(
      (EventDraft draft) => rrule == null
          ? draft.copyWith(clearRrule: true)
          : draft.copyWith(rrule: rrule),
    );
  }

  RecurrenceSpec recurrenceSpec() {
    final EventDraft? draft = state;
    if (draft == null) return const RecurrenceSpec();
    return RecurrenceSpec.parse(
      draft.rrule,
      timeZone: ref.read(appTimeZoneProvider),
    );
  }

  void addReminder(int minutesBefore) {
    patch(
      (EventDraft draft) => draft.copyWith(
        reminders: <Reminder>[
          ...draft.reminders,
          Reminder(id: _uuid.v7(), minutesBefore: minutesBefore, enabled: true),
        ],
      ),
    );
  }

  void removeReminder(String id) {
    patch(
      (EventDraft draft) => draft.copyWith(
        reminders: draft.reminders
            .where((Reminder reminder) => reminder.id != id)
            .toList(growable: false),
      ),
    );
  }

  void toggleReminder(String id) {
    patch(
      (EventDraft draft) => draft.copyWith(
        reminders: <Reminder>[
          for (final Reminder reminder in draft.reminders)
            reminder.id == id
                ? reminder.copyWith(enabled: !reminder.enabled)
                : reminder,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 提交

  /// 返回 null 表示成功，否则是给用户看的错误文案。
  Future<String?> save({
    required EditScope scope,
    String? title,
    String? description,
    String? location,
  }) async {
    final EventDraft? draft = state;
    if (draft == null) return null;
    final String finalTitle = (title ?? draft.title).trim();
    if (finalTitle.isEmpty) return '请输入事件标题';
    if (draft.calendarId.isEmpty) return '还没有可用的日历';

    final String timeZone = ref.read(appTimeZoneProvider);
    final String notes = (description ?? draft.description).trim();
    final String place = (location ?? draft.location).trim();
    final String? descriptionValue = notes.isEmpty ? null : notes;
    final String? locationValue = place.isEmpty ? null : place;

    final ({EventTimes? times, String? error}) resolved = resolveEventTimes(
      draft,
      ref.read(civilDatesProvider),
    );
    if (resolved.error != null) return resolved.error;
    final EventTimes times = resolved.times!;

    final EventRepository repo = ref.read(eventRepositoryProvider);
    try {
      if (draft.master == null) {
        await repo.create(
          calendarId: draft.calendarId,
          title: finalTitle,
          startUtc: times.startUtc,
          endUtc: times.endUtc,
          timezone: timeZone,
          isAllDay: draft.isAllDay,
          allDayStartDate: times.allDayStartDate,
          allDayEndDate: times.allDayEndDate,
          description: descriptionValue,
          location: locationValue,
          rrule: draft.rrule,
          reminders: draft.reminders,
        );
      } else if (scope == EditScope.thisOnly &&
          draft.master!.isRecurring &&
          draft.instance != null) {
        await repo.modifyOccurrence(
          event: draft.master!,
          occurrenceStartUtc: draft.instance!.occurrenceStartUtc,
          startUtc: times.startUtc,
          endUtc: times.endUtc,
          title: finalTitle,
          // modifyOccurrence 用 null 表示“沿用 master”，因此空备注无法清空。
          description: descriptionValue,
          location: locationValue,
          reminders: draft.reminders,
          isAllDay: draft.isAllDay,
          allDayStartDate: times.allDayStartDate,
          allDayEndDate: times.allDayEndDate,
        );
      } else {
        await repo.update(
          draft.master!.copyWith(
            calendarId: draft.calendarId,
            title: finalTitle,
            description: descriptionValue,
            clearDescription: descriptionValue == null,
            location: locationValue,
            clearLocation: locationValue == null,
            startUtc: times.startUtc,
            endUtc: times.endUtc,
            timezone: timeZone,
            isAllDay: draft.isAllDay,
            allDayStartDate: times.allDayStartDate,
            allDayEndDate: times.allDayEndDate,
            clearAllDayDates: !draft.isAllDay,
            rrule: draft.rrule,
            clearRrule: draft.rrule == null,
            reminders: draft.reminders,
          ),
        );
      }
      state = null;
      return null;
    } catch (error) {
      return '保存失败：$error';
    }
  }

  /// 返回 null 表示成功，否则是错误文案。
  Future<String?> delete({required EditScope scope}) async {
    final EventDraft? draft = state;
    if (draft == null) return null;
    final Event? master = draft.master;
    if (master == null) {
      state = null;
      return null;
    }
    final EventRepository repo = ref.read(eventRepositoryProvider);
    try {
      if (scope == EditScope.thisOnly &&
          master.isRecurring &&
          draft.instance != null) {
        await repo.deleteOccurrence(
          event: master,
          occurrenceStartUtc: draft.instance!.occurrenceStartUtc,
        );
      } else {
        await repo.delete(master.id);
      }
      state = null;
      return null;
    } catch (error) {
      return '删除失败：$error';
    }
  }

  Future<String> _defaultCalendarId() async {
    final List<Calendar>? cached = ref.read(calendarsProvider).value;
    final List<Calendar> calendars =
        cached ?? await ref.read(calendarRepositoryProvider).list();
    if (calendars.isEmpty) return '';
    final Calendar calendar =
        calendars.firstWhereOrNull((Calendar item) => item.isDefault) ??
        calendars.first;
    return calendar.id;
  }
}

final NotifierProvider<EventEditorController, EventDraft?>
eventEditorControllerProvider =
    NotifierProvider<EventEditorController, EventDraft?>(
      EventEditorController.new,
    );
