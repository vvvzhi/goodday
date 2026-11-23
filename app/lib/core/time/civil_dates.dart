import 'time_zone_service.dart';

/// 视图网格用的“墙上日期”运算。
///
/// 这里的 [DateTime] 一律是 **UTC 类型**，但只承载 `year/month/day`
/// （以及时间编辑器里的 `hour/minute`），不参与任何 `toLocal()` 换算。
/// 真正的 UTC 毫秒边界统一由 [startOfDayUtc] / [endOfDayUtc] 经
/// `TimeZoneService` 换算，保证与事件时区一致。
class CivilDates {
  const CivilDates({
    required this.timeZone,
    this.weekStart = DateTime.monday,
    TimeZoneService service = const TimeZoneService(),
  }) : _service = service;

  final String timeZone;

  /// 一周起始日：`DateTime.monday`(1) … `DateTime.sunday`(7)，来自设置页。
  final int weekStart;

  final TimeZoneService _service;

  /// UTC 毫秒 → 该时区的“日”（无时间分量）。
  DateTime fromUtc(int utcMillis) {
    final local = _service.toZoned(utcMillis, timeZone);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// UTC 毫秒 → 该时区的墙上时间（带到分钟）。
  DateTime civilFromUtc(int utcMillis) {
    final local = _service.toZoned(utcMillis, timeZone);
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  /// 当天 00:00 的 UTC 毫秒。
  int startOfDayUtc(DateTime civil) => _service.wallTimeToUtcMillis(
    timeZone,
    year: civil.year,
    month: civil.month,
    day: civil.day,
  );

  /// 墙上时间（到分钟）→ UTC 毫秒。
  int wallTimeToUtc(DateTime civil) => _service.wallTimeToUtcMillis(
    timeZone,
    year: civil.year,
    month: civil.month,
    day: civil.day,
    hour: civil.hour,
    minute: civil.minute,
  );

  /// 次日 00:00（右开区间的终点）。
  int endOfDayUtc(DateTime civil) => startOfDayUtc(addDays(civil, 1));

  /// 日历天运算，自动处理跨月/跨年。
  DateTime addDays(DateTime civil, int days) =>
      DateTime.utc(civil.year, civil.month, civil.day + days);

  /// 当月 1 日。
  DateTime startOfMonth(DateTime civil) =>
      DateTime.utc(civil.year, civil.month);

  /// 当月天数。
  int daysInMonth(DateTime civil) =>
      DateTime.utc(civil.year, civil.month + 1, 0).day;

  DateTime addMonths(DateTime civil, int months) {
    final DateTime first = DateTime.utc(civil.year, civil.month + months);
    final int day = civil.day.clamp(1, daysInMonth(first));
    return DateTime.utc(first.year, first.month, day);
  }

  /// 一周起点：按设置的 [weekStart] 回退（默认周一）。
  DateTime startOfWeek(DateTime civil) =>
      addDays(civil, -((civil.weekday - weekStart) % 7));

  /// 月视图 6×7 网格的左上角。
  DateTime monthGridStart(DateTime civil) => startOfWeek(startOfMonth(civil));

  /// `to - from` 的整天数（两边都只看 Y/M/D）。
  int dayDifference(DateTime from, DateTime to) {
    final DateTime a = DateTime.utc(from.year, from.month, from.day);
    final DateTime b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 事件覆盖到的最后一天（右开区间：结束时间正好是 00:00 时归前一天）。
  DateTime lastDayOf(int startUtcMillis, int endUtcMillis) {
    final int safeEnd = endUtcMillis > startUtcMillis
        ? endUtcMillis - 1
        : startUtcMillis;
    return fromUtc(safeEnd);
  }

  /// 事件在 [day] 这一天的可见区间（已裁剪到当天，右开）。
  (int, int) clipToDay(int startUtcMillis, int endUtcMillis, DateTime day) {
    final int dayStart = startOfDayUtc(day);
    final int dayEnd = endOfDayUtc(day);
    final int start = startUtcMillis < dayStart ? dayStart : startUtcMillis;
    final int end = endUtcMillis > dayEnd ? dayEnd : endUtcMillis;
    return (start, end);
  }
}
