import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// IANA 时区的唯一入口。
///
/// 约定：**DB 只存 UTC 毫秒**，任何“墙上时间”都只在渲染/展开时临时出现。
/// 所有需要“事件时区”的地方（展示、RRULE 展开、全天事件日期换算）都必须
/// 经过这里，禁止使用设备本地时区（`DateTime.toLocal()`）。
class TimeZoneService {
  const TimeZoneService();

  static const String utc = 'UTC';

  static bool _initialized = false;

  /// 幂等初始化 `timezone` 数据库。应用启动时调用一次即可。
  static void ensureInitialized() {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    _initialized = true;
  }

  /// 解析 IANA 时区名；未知时区回退到 UTC，避免因历史数据让整个视图崩掉。
  tz.Location resolve(String ianaName) {
    ensureInitialized();
    final String name = ianaName.trim();
    if (name.isEmpty || name == 'local') return tz.UTC;
    try {
      return tz.getLocation(name);
    } on tz.LocationNotFoundException {
      return tz.UTC;
    }
  }

  /// UTC 毫秒 → 指定时区的 `TZDateTime`（展示用“本地时间”）。
  tz.TZDateTime toZoned(int utcMillis, String ianaName) {
    final tz.Location location = resolve(ianaName);
    return tz.TZDateTime.from(
      DateTime.fromMillisecondsSinceEpoch(utcMillis, isUtc: true),
      location,
    );
  }

  /// 指定时区的墙上时间 → UTC 毫秒。
  ///
  /// 夏令时“跳过的时刻”（如纽约 2026-03-08 02:30）由 timezone 包按偏移量
  /// 向后顺延；“重复的时刻”（秋季回拨）取第一次出现。这里不做额外修正。
  int wallTimeToUtcMillis(
    String ianaName, {
    required int year,
    required int month,
    required int day,
    int hour = 0,
    int minute = 0,
    int second = 0,
    int millisecond = 0,
  }) {
    final tz.Location location = resolve(ianaName);
    final tz.TZDateTime zoned = tz.TZDateTime(
      location,
      year,
      month,
      day,
      hour,
      minute,
      second,
      millisecond,
    );
    return zoned.millisecondsSinceEpoch;
  }

  /// 某一时刻在该时区的 UTC 偏移（毫秒），用于展示 `+08:00` 之类的信息。
  int offsetMillisAt(int utcMillis, String ianaName) =>
      toZoned(utcMillis, ianaName).timeZoneOffset.inMilliseconds;

  /// 判断 IANA 名是否可用（设置页校验用）。
  bool isKnown(String ianaName) {
    ensureInitialized();
    try {
      tz.getLocation(ianaName.trim());
      return true;
    } on tz.LocationNotFoundException {
      return false;
    }
  }

  /// 全部可选的 IANA 时区名（排序后，设置页的时区选择器用）。
  List<String> availableZoneNames() {
    ensureInitialized();
    return tz.timeZoneDatabase.locations.keys.toList(growable: false)..sort();
  }
}
