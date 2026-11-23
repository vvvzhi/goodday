import 'package:timezone/timezone.dart' as tz;

import 'time_zone_service.dart';

/// 唯一的展示时间格式化入口（AGENTS.md：禁止裸 `DateTime.toString`）。
///
/// 所有入参都是 **UTC 毫秒**，内部按 [timeZone]（IANA 名）渲染。
class TimeFormatter {
  TimeFormatter({
    required this.timeZone,
    TimeZoneService service = const TimeZoneService(),
  }) : _service = service;

  final String timeZone;
  final TimeZoneService _service;

  static const List<String> _weekdays = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  static const List<String> _narrowWeekdays = <String>[
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '日',
  ];

  /// UTC 毫秒 → 事件时区的墙上时间。
  tz.TZDateTime local(int utcMillis) => _service.toZoned(utcMillis, timeZone);

  /// `2026-03-08`
  String formatDate(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${_pad(t.year, 4)}-${_pad(t.month, 2)}-${_pad(t.day, 2)}';
  }

  /// `09:05`
  String formatTime(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${_pad(t.hour, 2)}:${_pad(t.minute, 2)}';
  }

  /// `09:05:30`
  String formatTimeWithSeconds(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${_pad(t.hour, 2)}:${_pad(t.minute, 2)}:${_pad(t.second, 2)}';
  }

  /// `2026-03-08 09:05`
  String formatDateTime(int utcMillis) =>
      '${formatDate(utcMillis)} ${formatTime(utcMillis)}';

  /// `周日 2026-03-08`
  String formatWeekdayDate(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${_weekdays[t.weekday - 1]} ${formatDate(utcMillis)}';
  }

  /// `2026年3月`
  String formatMonth(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${_pad(t.year, 4)}年${t.month}月';
  }

  /// `3月8日`
  String formatMonthDay(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${t.month}月${t.day}日';
  }

  /// `3月8日 周日`
  String formatMonthDayWeekday(int utcMillis) =>
      '${formatMonthDay(utcMillis)} ${formatWeekday(utcMillis)}';

  /// `周日` / `周一` …（周一起始）。
  String formatWeekday(int utcMillis) =>
      _weekdays[local(utcMillis).weekday - 1];

  /// 月视图表头用的单字星期：`一` … `日`。
  String formatWeekdayNarrow(int utcMillis) =>
      _narrowWeekdays[local(utcMillis).weekday - 1];

  /// 日历格里的日号：`8`。
  String formatDayNumber(int utcMillis) => '${local(utcMillis).day}';

  /// `09:05–10:05`（同一天内的时间段）。
  String formatTimeRange(int startUtcMillis, int endUtcMillis) =>
      '${formatTime(startUtcMillis)}–${formatTime(endUtcMillis)}';

  /// `2026-03-08 09:05 – 10:05`，跨天时两端都带日期。
  String formatRange(int startUtcMillis, int endUtcMillis) {
    final String startDate = formatDate(startUtcMillis);
    final String endDate = formatDate(endUtcMillis);
    if (startDate == endDate) {
      return '$startDate ${formatTime(startUtcMillis)}–${formatTime(endUtcMillis)}';
    }
    return '${formatDateTime(startUtcMillis)} – ${formatDateTime(endUtcMillis)}';
  }

  /// 全天事件：`YYYY-MM-DD`，右开区间跨天时展示成一段。
  String formatAllDayRange(String startDate, String endDateExclusive) {
    final DateTime end = DateTime.parse(endDateExclusive);
    // 右开区间：结束日期减一天才是“最后一天”。
    final DateTime lastDay = end.subtract(const Duration(days: 1));
    final String last = _formatPlainDate(lastDay);
    if (last == startDate) return startDate;
    return '$startDate – $last';
  }

  /// `+08:00` / `-04:00`（该时刻的实时偏移，跨夏令时会变）。
  String formatOffset(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    final int minutes = t.timeZoneOffset.inMinutes;
    final String sign = minutes < 0 ? '-' : '+';
    final int abs = minutes.abs();
    return '$sign${_pad(abs ~/ 60, 2)}:${_pad(abs % 60, 2)}';
  }

  /// `2026-03-08T09:05:00+08:00`（导出 ICS / 调试用）。
  String formatIso(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return '${formatDate(utcMillis)}T'
        '${_pad(t.hour, 2)}:${_pad(t.minute, 2)}:${_pad(t.second, 2)}'
        '${formatOffset(utcMillis)}';
  }

  /// 当地日序号（同一时区内按天去重用），不参与存储。
  int localDayOrdinal(int utcMillis) {
    final tz.TZDateTime t = local(utcMillis);
    return DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/
        86400000;
  }

  static String _pad(int value, int width) =>
      value.abs().toString().padLeft(width, '0');

  static String _formatPlainDate(DateTime date) =>
      '${_pad(date.year, 4)}-${_pad(date.month, 2)}-${_pad(date.day, 2)}';
}
