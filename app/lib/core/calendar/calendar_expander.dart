import 'package:rrule/rrule.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/domain.dart';
import '../time/time_zone_service.dart';

/// RRULE 展开器：**只在内存中**把重复规则展开成 [EventInstance]。
///
/// 关键约定（见 `docs/01-architecture.md` 与 AGENTS.md）：
/// * 服务端不展开、DB 不落展开结果，任何视图/提醒都从这里取实例；
/// * `rrule` 包只支持“无时区”的 UTC 语义，所以展开时把
///   `event.timezone` 的**墙上时间当作 UTC** 喂给 `rrule`，
///   再把每个 occurrence 用 `timezone` 包映射回真实 UTC —— 这样每天 09:00
///   的会议在夏令时切换后仍然是 09:00（而不是 08:00/10:00）；
/// * `UNTIL` 从规则串里剥离，改为按**真实 UTC**过滤，避免偏移差导致误判；
/// * override 按 `(eventId, occurrenceStartUtc)` 覆盖主规则；被删除的实例
///   直接剔除，被改时间的实例以 override 快照为准（`fromOverride = true`）。
class CalendarExpander {
  const CalendarExpander({
    this.maxInstances = 500,
    TimeZoneService service = const TimeZoneService(),
  }) : _service = service;

  /// 单次展开的实例上限，防止坏数据/超大窗口拖垮 UI。
  final int maxInstances;
  final TimeZoneService _service;

  /// 批量展开并合并成按开始时间排序的实例列表。
  List<EventInstance> expand({
    required List<Event> events,
    required List<EventOverride> overrides,
    required int startUtc,
    required int endUtc,
  }) {
    if (endUtc <= startUtc) return const <EventInstance>[];
    final List<EventInstance> all = <EventInstance>[];
    for (final Event event in events) {
      all.addAll(
        expandEvent(
          event: event,
          overrides: overrides,
          startUtc: startUtc,
          endUtc: endUtc,
        ),
      );
      if (all.length >= maxInstances) break;
    }
    all.sort(_compareInstances);
    if (all.length > maxInstances) return all.sublist(0, maxInstances);
    return all;
  }

  /// 展开单个 master；窗口是 UTC 毫秒半开区间 `[startUtc, endUtc)`。
  List<EventInstance> expandEvent({
    required Event event,
    required List<EventOverride> overrides,
    required int startUtc,
    required int endUtc,
  }) {
    if (event.isDeleted || endUtc <= startUtc) return const <EventInstance>[];

    final List<EventOverride> eventOverrides = overrides
        .where((EventOverride o) => o.eventId == event.id && !o.isDeleted)
        .toList(growable: false);
    final Map<int, EventOverride> byOccurrence = <int, EventOverride>{
      for (final EventOverride o in eventOverrides) o.occurrenceStartUtc: o,
    };

    final List<EventInstance> result = <EventInstance>[];

    if (event.isRecurring) {
      for (final _Occurrence occ in _occurrences(event, startUtc, endUtc)) {
        if (byOccurrence.containsKey(occ.startUtc)) continue;
        result.add(_fromMaster(event, occ));
        if (result.length >= maxInstances) break;
      }
    } else if (!byOccurrence.containsKey(event.startUtc) &&
        event.startUtc < endUtc &&
        event.endUtc > startUtc) {
      result.add(
        _fromMaster(
          event,
          _Occurrence(
            startUtc: event.startUtc,
            endUtc: event.endUtc,
            allDayStartDate: event.allDayStartDate,
            allDayEndDate: event.allDayEndDate,
          ),
        ),
      );
    }

    for (final EventOverride override in eventOverrides) {
      if (override.kind != OverrideKind.modified) continue;
      final EventInstance instance = _fromOverride(event, override);
      if (!instance.overlaps(startUtc, endUtc)) continue;
      result.add(instance);
    }

    result.sort(_compareInstances);
    if (result.length > maxInstances) return result.sublist(0, maxInstances);
    return result;
  }

  // --------------------------------------------------------------- internals

  Iterable<_Occurrence> _occurrences(
    Event event,
    int windowStart,
    int windowEnd,
  ) sync* {
    final String? ruleText = event.rrule;
    if (ruleText == null) return;
    final String timeZone = event.timezone;
    final _SplitRule split = _splitUntil(ruleText, timeZone);

    final RecurrenceRule rule;
    try {
      rule = RecurrenceRule.fromString('RRULE:${split.rule}');
    } on FormatException {
      // 规则串损坏：退化成“只有 master 那一次”，不让整个视图崩掉。
      return;
    }

    final tz.Location location = _service.resolve(timeZone);
    final tz.TZDateTime startLocal = _service.toZoned(event.startUtc, timeZone);
    final DateTime wallStart = DateTime.utc(
      startLocal.year,
      startLocal.month,
      startLocal.day,
      startLocal.hour,
      startLocal.minute,
      startLocal.second,
      startLocal.millisecond,
    );

    // 窗口两端换算成“同一条时间轴上的墙上时间”，再各放宽 2 天补偿时区偏移。
    final DateTime wallWindowStart = _wallOfUtc(
      windowStart,
      timeZone,
    ).subtract(const Duration(days: 2));
    final DateTime wallWindowEnd = _wallOfUtc(
      windowEnd,
      timeZone,
    ).add(const Duration(days: 2));
    if (wallWindowEnd.isBefore(wallStart)) return;

    final DateTime after = wallWindowStart.isBefore(wallStart)
        ? wallStart
        : wallWindowStart;
    final int duration = event.durationMillis;
    final int? allDaySpanDays = _allDaySpanDays(event);
    final DateTime masterLocalDate = DateTime.utc(
      startLocal.year,
      startLocal.month,
      startLocal.day,
    );

    for (final DateTime wall in rule.getInstances(
      start: wallStart,
      after: after,
      includeAfter: true,
      before: wallWindowEnd,
      includeBefore: true,
    )) {
      final int realStart = tz.TZDateTime(
        location,
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
        wall.second,
        wall.millisecond,
      ).millisecondsSinceEpoch;
      final int? until = split.untilMillis;
      if (until != null && realStart > until) return;
      final int realEnd = realStart + duration;
      if (realStart >= windowEnd || realEnd <= windowStart) continue;

      String? allDayStart;
      String? allDayEnd;
      if (event.isAllDay &&
          allDaySpanDays != null &&
          event.allDayStartDate != null) {
        final DateTime occurrenceDate = DateTime.utc(
          wall.year,
          wall.month,
          wall.day,
        );
        final int shiftDays = occurrenceDate.difference(masterLocalDate).inDays;
        final DateTime baseStart = DateTime.parse(event.allDayStartDate!);
        allDayStart = _formatDate(baseStart.add(Duration(days: shiftDays)));
        allDayEnd = _formatDate(
          baseStart.add(Duration(days: shiftDays + allDaySpanDays)),
        );
      }

      yield _Occurrence(
        startUtc: realStart,
        endUtc: realEnd,
        allDayStartDate: allDayStart,
        allDayEndDate: allDayEnd,
      );
    }
  }

  EventInstance _fromMaster(Event event, _Occurrence occurrence) {
    return EventInstance(
      eventId: event.id,
      occurrenceStartUtc: occurrence.startUtc,
      startUtc: occurrence.startUtc,
      endUtc: occurrence.endUtc,
      title: event.title,
      description: event.description,
      location: event.location,
      timezone: event.timezone,
      isAllDay: event.isAllDay,
      allDayStartDate: occurrence.allDayStartDate ?? event.allDayStartDate,
      allDayEndDate: occurrence.allDayEndDate ?? event.allDayEndDate,
      reminders: event.reminders,
      status: event.status,
      fromOverride: false,
      calendarId: event.calendarId,
    );
  }

  EventInstance _fromOverride(Event event, EventOverride override) {
    final int start = override.startUtc ?? override.occurrenceStartUtc;
    final int end = override.endUtc ?? (start + event.durationMillis);
    return EventInstance(
      eventId: event.id,
      occurrenceStartUtc: override.occurrenceStartUtc,
      startUtc: start,
      endUtc: end,
      title: override.title ?? event.title,
      description: override.description ?? event.description,
      location: override.location ?? event.location,
      timezone: override.timezone ?? event.timezone,
      isAllDay: override.isAllDay,
      allDayStartDate: override.allDayStartDate ?? event.allDayStartDate,
      allDayEndDate: override.allDayEndDate ?? event.allDayEndDate,
      reminders: override.reminders,
      status: event.status,
      fromOverride: true,
      overrideId: override.id,
      calendarId: event.calendarId,
    );
  }

  /// 把 UTC 毫秒换算成“目标时区的墙上时间，但类型仍标成 UTC”。
  DateTime _wallOfUtc(int utcMillis, String timeZone) {
    final tz.TZDateTime local = _service.toZoned(utcMillis, timeZone);
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
      local.millisecond,
    );
  }

  _SplitRule _splitUntil(String rule, String timeZone) {
    final List<String> parts = rule.split(';');
    final List<String> kept = <String>[];
    int? untilMillis;
    for (final String part in parts) {
      if (part.isEmpty) continue;
      if (part.toUpperCase().startsWith('UNTIL=')) {
        untilMillis = _parseUntil(part.substring('UNTIL='.length), timeZone);
        continue;
      }
      kept.add(part);
    }
    return _SplitRule(rule: kept.join(';'), untilMillis: untilMillis);
  }

  /// `UNTIL=20261231T235959Z`（UTC）或 `UNTIL=20261231`（日期）。
  /// 无 `Z` 的本地时间按事件时区的墙上时间解释。
  int? _parseUntil(String raw, String timeZone) {
    final bool isUtc = raw.toUpperCase().endsWith('Z');
    final String value = isUtc ? raw.substring(0, raw.length - 1) : raw;
    final String digits = value.replaceAll(RegExp('[-:Tt]'), '');
    if (digits.length == 8) {
      final int year = int.parse(digits.substring(0, 4));
      final int month = int.parse(digits.substring(4, 6));
      final int day = int.parse(digits.substring(6, 8));
      // 日期型 UNTIL 包含当天整天。
      return _service.wallTimeToUtcMillis(
        timeZone,
        year: year,
        month: month,
        day: day,
        hour: 23,
        minute: 59,
        second: 59,
        millisecond: 999,
      );
    }
    if (digits.length >= 14) {
      final int year = int.parse(digits.substring(0, 4));
      final int month = int.parse(digits.substring(4, 6));
      final int day = int.parse(digits.substring(6, 8));
      final int hour = int.parse(digits.substring(8, 10));
      final int minute = int.parse(digits.substring(10, 12));
      final int second = int.parse(digits.substring(12, 14));
      if (isUtc) {
        return DateTime.utc(
          year,
          month,
          day,
          hour,
          minute,
          second,
        ).millisecondsSinceEpoch;
      }
      return _service.wallTimeToUtcMillis(
        timeZone,
        year: year,
        month: month,
        day: day,
        hour: hour,
        minute: minute,
        second: second,
      );
    }
    return null;
  }

  int? _allDaySpanDays(Event event) {
    final String? startDate = event.allDayStartDate;
    final String? endDate = event.allDayEndDate;
    if (startDate == null || endDate == null) return null;
    final DateTime start = DateTime.parse(startDate);
    final DateTime end = DateTime.parse(endDate);
    final int days = end.difference(start).inDays;
    return days > 0 ? days : null;
  }

  static String _formatDate(DateTime date) {
    String pad(int value, int width) => value.toString().padLeft(width, '0');
    return '${pad(date.year, 4)}-${pad(date.month, 2)}-${pad(date.day, 2)}';
  }

  static int _compareInstances(EventInstance a, EventInstance b) {
    final int byStart = a.startUtc.compareTo(b.startUtc);
    if (byStart != 0) return byStart;
    return a.title.compareTo(b.title);
  }
}

class _Occurrence {
  const _Occurrence({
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

class _SplitRule {
  const _SplitRule({required this.rule, required this.untilMillis});

  final String rule;
  final int? untilMillis;
}
