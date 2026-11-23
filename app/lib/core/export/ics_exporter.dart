import 'dart:convert';

import '../time/time_zone_service.dart';
import '../../domain/domain.dart';

/// 把本地事件导出成 RFC 5545（`.ics`）。
///
/// 设计取舍：
/// * **时间一律用 UTC**（`DTSTART:20260501T010000Z`），全天事件用
///   `DTEND;VALUE=DATE`；这样不需要输出 VTIMEZONE 块，任何日历客户端都能读。
/// * **重复规则原样导出**：`rrule` 字段本身就是 RFC 5545 语法，直接写
///   `RRULE:`，不重新展开（展开是客户端的职责）。
/// * **例外**：`kind == modified` 的 override 变成带 `RECURRENCE-ID` 的
///   独立 VEVENT；`kind == deleted` 的 override 汇总成 master 上的 `EXDATE`。
/// * 纯函数：只依赖传入的事件与 [TimeZoneService]（全天事件需要按时区取日期），
///   方便单测。
String buildIcs({
  required List<Event> events,
  required Map<String, List<EventOverride>> overridesByEvent,
  String calendarName = 'GoodDay',
  TimeZoneService timeZoneService = const TimeZoneService(),
}) {
  final StringBuffer out = StringBuffer();
  void line(String value) => out.write(foldIcsLine(value));

  line('BEGIN:VCALENDAR');
  line('VERSION:2.0');
  line('PRODID:-//GoodDay//GoodDay Calendar//CN');
  line('CALSCALE:GREGORIAN');
  line('METHOD:PUBLISH');
  line('X-WR-CALNAME:${escapeIcsText(calendarName)}');

  for (final Event event in events) {
    final List<EventOverride> overrides =
        overridesByEvent[event.id] ?? const <EventOverride>[];
    final List<EventOverride> deleted = overrides
        .where((EventOverride o) => o.kind == OverrideKind.deleted)
        .toList(growable: false);
    final List<EventOverride> modified = overrides
        .where((EventOverride o) => o.kind == OverrideKind.modified)
        .toList(growable: false);

    line('BEGIN:VEVENT');
    line('UID:${event.id}@goodday');
    line('DTSTAMP:${_utc(event.updatedAt)}');
    _writeSpan(
      line,
      startUtc: event.startUtc,
      endUtc: event.endUtc,
      isAllDay: event.isAllDay,
      allDayStartDate: event.allDayStartDate,
      allDayEndDate: event.allDayEndDate,
      timeZone: event.timezone,
      zones: timeZoneService,
    );
    line('SUMMARY:${escapeIcsText(_displayTitle(event.title))}');
    if ((event.description ?? '').trim().isNotEmpty) {
      line('DESCRIPTION:${escapeIcsText(event.description!.trim())}');
    }
    if ((event.location ?? '').trim().isNotEmpty) {
      line('LOCATION:${escapeIcsText(event.location!.trim())}');
    }
    if (event.rrule != null && event.rrule!.trim().isNotEmpty) {
      line('RRULE:${event.rrule!.trim()}');
    }
    line('STATUS:${_status(event.status)}');
    for (final EventOverride override in deleted) {
      final String stamp = _stamp(
        override.occurrenceStartUtc,
        isAllDay: event.isAllDay,
        timeZone: event.timezone,
        zones: timeZoneService,
      );
      line(event.isAllDay ? 'EXDATE;VALUE=DATE:$stamp' : 'EXDATE:$stamp');
    }
    line('END:VEVENT');

    for (final EventOverride override in modified) {
      final int startUtc = override.startUtc ?? event.startUtc;
      final int endUtc = override.endUtc ?? event.endUtc;
      final bool isAllDay = override.isAllDay;
      line('BEGIN:VEVENT');
      line('UID:${event.id}@goodday');
      line('DTSTAMP:${_utc(override.updatedAt)}');
      line(
        'RECURRENCE-ID${isAllDay ? ';VALUE=DATE' : ''}:'
        '${_stamp(override.occurrenceStartUtc, isAllDay: isAllDay, timeZone: override.timezone ?? event.timezone, zones: timeZoneService)}',
      );
      _writeSpan(
        line,
        startUtc: startUtc,
        endUtc: endUtc,
        isAllDay: isAllDay,
        allDayStartDate: override.allDayStartDate,
        allDayEndDate: override.allDayEndDate,
        timeZone: override.timezone ?? event.timezone,
        zones: timeZoneService,
      );
      line(
        'SUMMARY:${escapeIcsText(_displayTitle(override.title ?? event.title))}',
      );
      final String? description = override.description ?? event.description;
      if ((description ?? '').trim().isNotEmpty) {
        line('DESCRIPTION:${escapeIcsText(description!.trim())}');
      }
      final String? location = override.location ?? event.location;
      if ((location ?? '').trim().isNotEmpty) {
        line('LOCATION:${escapeIcsText(location!.trim())}');
      }
      line('END:VEVENT');
    }
  }

  line('END:VCALENDAR');
  return out.toString();
}

/// 导出的文件名，例如 `goodday-20260501-0930.ics`（UTC）。
String icsFileName(int nowUtc) {
  final DateTime now = DateTime.fromMillisecondsSinceEpoch(nowUtc, isUtc: true);
  String two(int value) => value.toString().padLeft(2, '0');
  return 'goodday-${now.year}${two(now.month)}${two(now.day)}'
      '-${two(now.hour)}${two(now.minute)}.ics';
}

/// RFC 5545 文本转义：`\` `;` `,` 和换行。
String escapeIcsText(String value) {
  final String escaped = value
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,');
  return escaped
      .replaceAll('\r\n', '\\n')
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '\\n');
}

/// 折行：每行不超过 75 个八位组，续行以单个空格开头（RFC 5545 §3.1）。
String foldIcsLine(String line) {
  final List<int> bytes = utf8.encode(line);
  if (bytes.length <= 75) return '$line\r\n';

  final StringBuffer buffer = StringBuffer();
  int index = 0;
  int limit = 75;
  bool first = true;
  while (index < bytes.length) {
    int end = index + limit;
    if (end >= bytes.length) {
      buffer
        ..write(first ? '' : ' ')
        ..write(utf8.decode(bytes.sublist(index)))
        ..write('\r\n');
      break;
    }
    // 不要把多字节字符从中间切开。
    while (end > index && (bytes[end] & 0xC0) == 0x80) {
      end--;
    }
    buffer
      ..write(first ? '' : ' ')
      ..write(utf8.decode(bytes.sublist(index, end)))
      ..write('\r\n');
    first = false;
    limit = 74;
    index = end;
  }
  return buffer.toString();
}

// ------------------------------------------------------------------ 内部工具

void _writeSpan(
  void Function(String) line, {
  required int startUtc,
  required int endUtc,
  required bool isAllDay,
  required String? allDayStartDate,
  required String? allDayEndDate,
  required String timeZone,
  required TimeZoneService zones,
}) {
  if (isAllDay) {
    final String start =
        allDayStartDate ?? _dateOnly(startUtc, timeZone, zones);
    String end = allDayEndDate ?? _dateOnly(endUtc, timeZone, zones);
    if (end.compareTo(start) <= 0) {
      end = _addOneDay(start);
    }
    line('DTSTART;VALUE=DATE:${start.replaceAll('-', '')}');
    line('DTEND;VALUE=DATE:${end.replaceAll('-', '')}');
    return;
  }
  line('DTSTART:${_utc(startUtc)}');
  line('DTEND:${_utc(endUtc)}');
}

/// 实例的“原始开始时刻”→ ICS 里的日期（全天）或 UTC 时间戳（定时）。
String _stamp(
  int occurrenceStartUtc, {
  required bool isAllDay,
  required String timeZone,
  required TimeZoneService zones,
}) {
  if (!isAllDay) return _utc(occurrenceStartUtc);
  return _dateOnly(occurrenceStartUtc, timeZone, zones).replaceAll('-', '');
}

String _dateOnly(int utcMillis, String timeZone, TimeZoneService zones) {
  final DateTime local = zones.toZoned(utcMillis, timeZone);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year.toString().padLeft(4, '0')}-${two(local.month)}-'
      '${two(local.day)}';
}

String _addOneDay(String yyyyMmDd) {
  final DateTime date = DateTime.parse(yyyyMmDd);
  final DateTime next = DateTime.utc(date.year, date.month, date.day + 1);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${next.year.toString().padLeft(4, '0')}-${two(next.month)}-'
      '${two(next.day)}';
}

String _utc(int utcMillis) {
  final DateTime time = DateTime.fromMillisecondsSinceEpoch(
    utcMillis,
    isUtc: true,
  );
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}${two(time.month)}'
      '${two(time.day)}T${two(time.hour)}${two(time.minute)}'
      '${two(time.second)}Z';
}

String _displayTitle(String title) =>
    title.trim().isEmpty ? '未命名日程' : title.trim();

String _status(EventStatus status) {
  switch (status) {
    case EventStatus.confirmed:
      return 'CONFIRMED';
    case EventStatus.tentative:
      return 'TENTATIVE';
    case EventStatus.cancelled:
      return 'CANCELLED';
  }
}
