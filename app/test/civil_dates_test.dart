import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/civil_dates.dart';
import 'package:goodday/core/time/time_zone_service.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();

  setUpAll(TimeZoneService.ensureInitialized);

  final CivilDates shanghai = CivilDates(timeZone: 'Asia/Shanghai');
  final CivilDates newYork = CivilDates(timeZone: 'America/New_York');

  group('月/周/日网格的日期换算', () {
    test('本月 1 日是周一时，6×7 网格起点就是 1 日', () {
      // 2026-06-01 是周一。
      final DateTime start = shanghai.monthGridStart(DateTime.utc(2026, 6, 17));
      expect(start, DateTime.utc(2026, 6, 1));
      expect(
        List<DateTime>.generate(42, (int i) => shanghai.addDays(start, i)).last,
        DateTime.utc(2026, 7, 12),
      );
    });

    test('月视图固定 42 天，且最后一行总是覆盖到次月', () {
      final DateTime start = shanghai.monthGridStart(DateTime.utc(2026, 2, 10));
      expect(start, DateTime.utc(2026, 1, 26));
      expect(shanghai.addDays(start, 41), DateTime.utc(2026, 3, 8));
    });

    test('startOfWeek 以周一为起点（周日回退 6 天）', () {
      // 2026-03-08 是周日。
      expect(
        shanghai.startOfWeek(DateTime.utc(2026, 3, 8)),
        DateTime.utc(2026, 3, 2),
      );
      expect(
        shanghai.startOfWeek(DateTime.utc(2026, 3, 9)),
        DateTime.utc(2026, 3, 9),
      );
    });

    test('addMonths 会夹到目标月的最后一天', () {
      expect(
        shanghai.addMonths(DateTime.utc(2026, 1, 31), 1),
        DateTime.utc(2026, 2, 28),
      );
      expect(
        shanghai.addMonths(DateTime.utc(2026, 3, 31), -1),
        DateTime.utc(2026, 2, 28),
      );
      expect(
        shanghai.addMonths(DateTime.utc(2026, 12, 15), 1),
        DateTime.utc(2027, 1, 15),
      );
    });

    test('dayDifference 只看日期，跨月/跨年都正确', () {
      expect(
        shanghai.dayDifference(
          DateTime.utc(2026, 12, 30),
          DateTime.utc(2027, 1, 2),
        ),
        3,
      );
      expect(
        shanghai.dayDifference(
          DateTime.utc(2026, 3, 9),
          DateTime.utc(2026, 3, 2),
        ),
        -7,
      );
    });
  });

  group('UTC ↔ 墙上时间', () {
    test('startOfDayUtc 用事件时区而不是设备时区', () {
      // 上海 2026-03-08 00:00 = UTC 2026-03-07 16:00。
      expect(
        shanghai.startOfDayUtc(DateTime.utc(2026, 3, 8)),
        DateTime.utc(2026, 3, 7, 16).millisecondsSinceEpoch,
      );
      // 纽约 2026-03-08 00:00 = UTC 05:00（EST）。
      expect(
        newYork.startOfDayUtc(DateTime.utc(2026, 3, 8)),
        DateTime.utc(2026, 3, 8, 5).millisecondsSinceEpoch,
      );
    });

    test('DST 切换后纽约仍是当地 00:00 而不是偏移 23/25 小时', () {
      final int before = newYork.startOfDayUtc(DateTime.utc(2026, 3, 7));
      final int after = newYork.startOfDayUtc(DateTime.utc(2026, 3, 9));
      expect((after - before) ~/ Duration.millisecondsPerHour, 47);
    });

    test('civilFromUtc 保留到分钟的墙上时间', () {
      final int utc = zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: 2026,
        month: 3,
        day: 8,
        hour: 9,
        minute: 30,
      );
      expect(shanghai.civilFromUtc(utc), DateTime.utc(2026, 3, 8, 9, 30));
      expect(shanghai.fromUtc(utc), DateTime.utc(2026, 3, 8));
    });
  });

  group('跨天事件', () {
    int at(int month, int day, int hour) => zones.wallTimeToUtcMillis(
      'Asia/Shanghai',
      year: 2026,
      month: month,
      day: day,
      hour: hour,
    );

    test('lastDayOf：结束时间正好 00:00 时归前一天', () {
      final int start = at(3, 8, 22);
      expect(shanghai.lastDayOf(start, at(3, 9, 0)), DateTime.utc(2026, 3, 8));
      expect(shanghai.lastDayOf(start, at(3, 9, 1)), DateTime.utc(2026, 3, 9));
    });

    test('clipToDay 把事件裁剪到当天并保持右开区间', () {
      final (int, int) clipped = shanghai.clipToDay(
        at(3, 8, 22),
        at(3, 9, 10),
        DateTime.utc(2026, 3, 9),
      );
      expect(clipped.$1, shanghai.startOfDayUtc(DateTime.utc(2026, 3, 9)));
      expect(clipped.$2, at(3, 9, 10));
    });

    test('clipToDay 对完全在当天内的事件原样返回', () {
      final int start = at(3, 8, 9);
      final int end = at(3, 8, 10);
      final (int, int) clipped = shanghai.clipToDay(
        start,
        end,
        DateTime.utc(2026, 3, 8),
      );
      expect(clipped.$1, start);
      expect(clipped.$2, end);
    });
  });
}
