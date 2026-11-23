import '../../core/time/civil_dates.dart';
import '../../domain/domain.dart';
import 'event_draft.dart';

/// 草稿的构造与提交换算，纯函数集合（便于单测，不依赖 Riverpod）。
///
/// 所有日期都用“墙上时间”的 `DateTime.utc` 承载（只读 Y/M/D/H/M），
/// 真正落库的 UTC 毫秒只在 [EventTimes] 里出现。

/// `2026-03-08`（纯日期字符串，不是展示格式）。
String plainDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-'
      '${two(date.day)}';
}

/// 解析服务端的 `YYYY-MM-DD`（可能是带时间的 ISO 串）。
DateTime parsePlainDate(String value) {
  final DateTime parsed = DateTime.parse(value);
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

/// 新建草稿：默认 1 小时，非全天。
EventDraft buildNewDraft({
  required int revision,
  required DateTime day,
  required String calendarId,
  int hour = 9,
  int minute = 0,
  int durationMinutes = 60,
  List<Reminder> reminders = const <Reminder>[],
}) {
  final DateTime date = DateTime.utc(day.year, day.month, day.day);
  final DateTime start = DateTime.utc(
    date.year,
    date.month,
    date.day,
    hour,
    minute,
  );
  return EventDraft(
    revision: revision,
    title: '',
    description: '',
    location: '',
    start: start,
    end: start.add(Duration(minutes: durationMinutes)),
    isAllDay: false,
    allDayStart: date,
    allDayEnd: DateTime.utc(date.year, date.month, date.day + 1),
    calendarId: calendarId,
    rrule: null,
    reminders: reminders,
  );
}

/// 从已有事件（可能是重复系列的某一次）构造草稿。
EventDraft buildDraftFromInstance({
  required int revision,
  required Event master,
  required EventInstance instance,
  required CivilDates dates,
}) {
  final DateTime start = dates.civilFromUtc(instance.startUtc);
  final DateTime end = dates.civilFromUtc(instance.endUtc);

  DateTime allDayStart;
  DateTime allDayEnd;
  if (instance.allDayStartDate != null && instance.allDayEndDate != null) {
    allDayStart = parsePlainDate(instance.allDayStartDate!);
    allDayEnd = parsePlainDate(instance.allDayEndDate!);
  } else {
    allDayStart = dates.fromUtc(instance.startUtc);
    allDayEnd = dates.addDays(allDayStart, 1);
  }
  if (!allDayEnd.isAfter(allDayStart)) {
    allDayEnd = dates.addDays(allDayStart, 1);
  }

  return EventDraft(
    revision: revision,
    master: master,
    instance: instance,
    title: instance.title,
    description: instance.description ?? '',
    location: instance.location ?? '',
    start: start,
    end: end.isAfter(start) ? end : start.add(const Duration(hours: 1)),
    isAllDay: instance.isAllDay,
    allDayStart: allDayStart,
    allDayEnd: allDayEnd,
    calendarId: master.calendarId,
    rrule: master.rrule,
    reminders: List<Reminder>.unmodifiable(instance.reminders),
  );
}

/// 切换全天：以当前的开始/结束日推导全天日期区间（右开）。
EventDraft applyAllDay(EventDraft draft, bool value) {
  if (value == draft.isAllDay) return draft;
  if (value) {
    final DateTime first = DateTime.utc(
      draft.start.year,
      draft.start.month,
      draft.start.day,
    );
    final DateTime lastDay = DateTime.utc(
      draft.end.year,
      draft.end.month,
      draft.end.day,
    );
    final DateTime endExclusive = lastDay.isAfter(first)
        ? DateTime.utc(lastDay.year, lastDay.month, lastDay.day + 1)
        : DateTime.utc(first.year, first.month, first.day + 1);
    return draft.copyWith(
      isAllDay: true,
      allDayStart: first,
      allDayEnd: endExclusive,
    );
  }
  final DateTime start = DateTime.utc(
    draft.allDayStart.year,
    draft.allDayStart.month,
    draft.allDayStart.day,
    9,
  );
  return draft.copyWith(
    isAllDay: false,
    start: start,
    end: start.add(const Duration(hours: 1)),
  );
}

/// 改开始时间：全天模式下只改日期，定时模式下保持时长。
EventDraft applyStart(EventDraft draft, DateTime value) {
  if (draft.isAllDay) {
    final DateTime day = DateTime.utc(value.year, value.month, value.day);
    final DateTime end = draft.allDayEnd.isAfter(day)
        ? draft.allDayEnd
        : DateTime.utc(day.year, day.month, day.day + 1);
    return draft.copyWith(allDayStart: day, allDayEnd: end);
  }
  final DateTime start = DateTime.utc(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
  );
  final DateTime end = draft.end.isAfter(start)
      ? draft.end
      : start.add(Duration(minutes: draft.durationMinutes));
  return draft.copyWith(start: start, end: end);
}

/// 改结束时间：全天模式下结束日按右开区间 +1 天。
EventDraft applyEnd(EventDraft draft, DateTime value) {
  if (draft.isAllDay) {
    final DateTime day = DateTime.utc(value.year, value.month, value.day);
    final DateTime endExclusive = DateTime.utc(
      day.year,
      day.month,
      day.day + 1,
    );
    return draft.copyWith(
      allDayEnd: endExclusive.isAfter(draft.allDayStart)
          ? endExclusive
          : DateTime.utc(
              draft.allDayStart.year,
              draft.allDayStart.month,
              draft.allDayStart.day + 1,
            ),
    );
  }
  final DateTime end = DateTime.utc(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
  );
  return draft.copyWith(
    end: end.isAfter(draft.start)
        ? end
        : draft.start.add(Duration(minutes: draft.durationMinutes)),
  );
}

/// 提交时要写库的时间字段。
class EventTimes {
  const EventTimes({
    required this.startUtc,
    required this.endUtc,
    this.allDayStartDate,
    this.allDayEndDate,
  });

  final int startUtc;
  final int endUtc;
  final String? allDayStartDate;
  final String? allDayEndDate;
}

/// 草稿的墙上时间 → UTC 毫秒；非法区间返回错误文案。
({EventTimes? times, String? error}) resolveEventTimes(
  EventDraft draft,
  CivilDates dates,
) {
  if (draft.isAllDay) {
    final DateTime start = DateTime.utc(
      draft.allDayStart.year,
      draft.allDayStart.month,
      draft.allDayStart.day,
    );
    DateTime end = DateTime.utc(
      draft.allDayEnd.year,
      draft.allDayEnd.month,
      draft.allDayEnd.day,
    );
    if (!end.isAfter(start)) end = start.add(const Duration(days: 1));
    return (
      times: EventTimes(
        startUtc: dates.startOfDayUtc(start),
        endUtc: dates.startOfDayUtc(end),
        allDayStartDate: plainDate(start),
        allDayEndDate: plainDate(end),
      ),
      error: null,
    );
  }

  final int startUtc = dates.wallTimeToUtc(draft.start);
  final int endUtc = dates.wallTimeToUtc(draft.end);
  if (endUtc <= startUtc) {
    return (times: null, error: '结束时间必须晚于开始时间');
  }
  return (times: EventTimes(startUtc: startUtc, endUtc: endUtc), error: null);
}
