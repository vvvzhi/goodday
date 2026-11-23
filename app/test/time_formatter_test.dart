import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/time_formatter.dart';
import 'package:goodday/core/time/time_zone_service.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();

  setUpAll(TimeZoneService.ensureInitialized);

  int wall(String iana, int y, int m, int d, [int h = 0, int min = 0]) =>
      zones.wallTimeToUtcMillis(
        iana,
        year: y,
        month: m,
        day: d,
        hour: h,
        minute: min,
      );

  group('美国夏令时春季切换（America/New_York, 2026-03-08）', () {
    test('每天 09:00 的墙上时间在切换日仍是 09:00，偏移从 -05:00 变成 -04:00', () {
      final TimeFormatter before = TimeFormatter(timeZone: 'America/New_York');
      final TimeFormatter after = TimeFormatter(timeZone: 'America/New_York');

      final int beforeMillis = wall('America/New_York', 2026, 3, 7, 9);
      final int afterMillis = wall('America/New_York', 2026, 3, 8, 9);

      expect(before.formatDateTime(beforeMillis), '2026-03-07 09:00');
      expect(before.formatOffset(beforeMillis), '-05:00');
      expect(after.formatDateTime(afterMillis), '2026-03-08 09:00');
      expect(after.formatOffset(afterMillis), '-04:00');

      // 同一墙上时间，切换后 UTC 提前 1 小时。
      expect(
        afterMillis - beforeMillis,
        const Duration(hours: 24).inMilliseconds - 3600000,
      );
    });

    test('切换瞬间：UTC 06:59 还是 01:59，UTC 07:00 已是 03:00', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final int beforeJump = DateTime.utc(
        2026,
        3,
        8,
        6,
        59,
      ).millisecondsSinceEpoch;
      final int afterJump = DateTime.utc(2026, 3, 8, 7).millisecondsSinceEpoch;

      expect(formatter.formatTime(beforeJump), '01:59');
      expect(formatter.formatOffset(beforeJump), '-05:00');
      expect(formatter.formatTime(afterJump), '03:00');
      expect(formatter.formatOffset(afterJump), '-04:00');
    });
  });

  group('欧洲夏令时秋季回拨（Europe/Berlin, 2026-10-25）', () {
    test('02:30 出现两次，按各自时刻的偏移渲染', () {
      final TimeFormatter formatter = TimeFormatter(timeZone: 'Europe/Berlin');
      final int first = DateTime.utc(
        2026,
        10,
        25,
        0,
        30,
      ).millisecondsSinceEpoch; // CEST
      final int second = DateTime.utc(
        2026,
        10,
        25,
        1,
        30,
      ).millisecondsSinceEpoch; // CET

      expect(formatter.formatTime(first), '02:30');
      expect(formatter.formatOffset(first), '+02:00');
      expect(formatter.formatTime(second), '02:30');
      expect(formatter.formatOffset(second), '+01:00');
      expect(second - first, const Duration(hours: 1).inMilliseconds);
    });
  });

  group('跨年 / 跨月边界', () {
    test('UTC 2026-01-01 04:30 在纽约仍是 2025-12-31 23:30', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final int instant = DateTime.utc(
        2026,
        1,
        1,
        4,
        30,
      ).millisecondsSinceEpoch;

      expect(formatter.formatDate(instant), '2025-12-31');
      expect(formatter.formatDateTime(instant), '2025-12-31 23:30');
      expect(formatter.formatWeekdayDate(instant), '周三 2025-12-31');
    });

    test('UTC+14（Pacific/Kiritimati）跨月：02-28T20:00Z 是 03-01 10:00 当地', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'Pacific/Kiritimati',
      );
      final int instant = DateTime.utc(2026, 2, 28, 20).millisecondsSinceEpoch;

      expect(formatter.formatDateTime(instant), '2026-03-01 10:00');
      expect(formatter.formatOffset(instant), '+14:00');

      final int endOfMonth = DateTime.utc(
        2026,
        2,
        28,
        9,
        59,
      ).millisecondsSinceEpoch;
      expect(formatter.formatDateTime(endOfMonth), '2026-02-28 23:59');
    });
  });

  group('区间与全天格式化', () {
    test('同日区间只显示一次日期', () {
      final TimeFormatter formatter = TimeFormatter(timeZone: 'Asia/Shanghai');
      final int start = wall('Asia/Shanghai', 2026, 5, 1, 9);
      final int end = wall('Asia/Shanghai', 2026, 5, 1, 10);
      expect(formatter.formatRange(start, end), '2026-05-01 09:00–10:00');
    });

    test('跨日区间两端都带日期', () {
      final TimeFormatter formatter = TimeFormatter(timeZone: 'Asia/Shanghai');
      final int start = wall('Asia/Shanghai', 2026, 5, 1, 23);
      final int end = wall('Asia/Shanghai', 2026, 5, 2, 1);
      expect(
        formatter.formatRange(start, end),
        '2026-05-01 23:00 – 2026-05-02 01:00',
      );
    });

    test('全天事件按右开区间展示', () {
      final TimeFormatter formatter = TimeFormatter(timeZone: 'Asia/Shanghai');
      expect(
        formatter.formatAllDayRange('2026-05-01', '2026-05-02'),
        '2026-05-01',
      );
      expect(
        formatter.formatAllDayRange('2026-05-01', '2026-05-03'),
        '2026-05-01 – 2026-05-02',
      );
    });

    test('ISO 输出带实时偏移（含 DST）', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final int summer = wall('America/New_York', 2026, 7, 1, 9);
      expect(formatter.formatIso(summer), '2026-07-01T09:00:00-04:00');
    });
  });
}
