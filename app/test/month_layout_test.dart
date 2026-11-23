import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/civil_dates.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';
import 'package:goodday/features/month/month_layout.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();
  final CivilDates dates = CivilDates(timeZone: 'Asia/Shanghai');

  setUpAll(TimeZoneService.ensureInitialized);

  int at(int month, int day, int hour, [int minute = 0]) =>
      zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: 2026,
        month: month,
        day: day,
        hour: hour,
        minute: minute,
      );

  EventInstance inst(
    String title,
    int startUtc,
    int endUtc, {
    bool isAllDay = false,
  }) {
    return EventInstance(
      eventId: title,
      occurrenceStartUtc: startUtc,
      startUtc: startUtc,
      endUtc: endUtc,
      title: title,
      timezone: 'Asia/Shanghai',
      isAllDay: isAllDay,
      reminders: const <Reminder>[],
      status: EventStatus.confirmed,
      fromOverride: false,
    );
  }

  // 2026-03-02 是周一，这一周是 3/2 – 3/8。
  final DateTime weekStart = DateTime.utc(2026, 3, 2);

  group('单周分段', () {
    test('单日事件占 1 格，跨天事件横跨多格', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          inst('单日', at(3, 3, 9), at(3, 3, 10)),
          inst('跨三天', at(3, 4, 20), at(3, 6, 2)),
        ],
        weekStart: weekStart,
        dates: dates,
      );
      final MonthSegment single = layout.visible.firstWhere(
        (MonthSegment s) => s.instance.title == '单日',
      );
      expect(single.startCol, 1);
      expect(single.endCol, 2);
      expect(single.span, 1);

      final MonthSegment multi = layout.visible.firstWhere(
        (MonthSegment s) => s.instance.title == '跨三天',
      );
      expect(multi.startCol, 2);
      expect(multi.endCol, 5);
      expect(multi.continuesBefore, isFalse);
      expect(multi.continuesAfter, isFalse);
    });

    test('跨周事件在两侧被裁剪并标记延续', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[inst('长事件', at(2, 27, 12), at(3, 4, 12))],
        weekStart: weekStart,
        dates: dates,
      );
      final MonthSegment segment = layout.visible.single;
      expect(segment.startCol, 0);
      expect(segment.endCol, 3);
      expect(segment.continuesBefore, isTrue);
      expect(segment.continuesAfter, isFalse);
    });

    test('结束时间正好 00:00 不计入次日', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[inst('到午夜', at(3, 3, 22), at(3, 4, 0))],
        weekStart: weekStart,
        dates: dates,
      );
      expect(layout.visible.single.endCol, 2);
    });

    test('不同日期的事件共用一栏（同一格才需要分行）', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          inst('周一', at(3, 2, 9), at(3, 2, 10)),
          inst('周二', at(3, 3, 14), at(3, 3, 15)),
        ],
        weekStart: weekStart,
        dates: dates,
      );
      expect(layout.visible.map((MonthSegment s) => s.lane), <int>[0, 0]);
    });
  });

  group('栏位分配与溢出', () {
    test('同一天的事件全部分到不同栏', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          inst('A', at(3, 2, 9), at(3, 2, 10)),
          inst('B', at(3, 2, 9), at(3, 2, 11)),
          inst('C', at(3, 2, 9), at(3, 2, 9, 30)),
        ],
        weekStart: weekStart,
        dates: dates,
      );
      final Set<int> lanes = layout.visible
          .map((MonthSegment s) => s.lane)
          .toSet();
      expect(lanes, <int>{0, 1, 2});
      expect(layout.overflow.every((int n) => n == 0), isTrue);
    });

    test('超出 maxLanes 的分段计入当天 +N', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          for (int i = 0; i < 5; i++) inst('事件$i', at(3, 3, 9), at(3, 3, 10)),
        ],
        weekStart: weekStart,
        dates: dates,
        maxLanes: 2,
      );
      expect(layout.visible.length, 2);
      expect(layout.overflow[1], 3);
      expect(layout.overflow[0], 0);
    });

    test('跨格事件超出栏位时，覆盖到的每一格都 +1', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          inst('跨天1', at(3, 2, 9), at(3, 4, 10)),
          inst('跨天2', at(3, 2, 9), at(3, 4, 10)),
          inst('跨天3', at(3, 2, 9), at(3, 4, 10)),
        ],
        weekStart: weekStart,
        dates: dates,
        maxLanes: 2,
      );
      expect(layout.visible.length, 2);
      expect(layout.overflow[0], 1);
      expect(layout.overflow[1], 1);
      expect(layout.overflow[2], 1);
      expect(layout.overflow[3], 0);
    });

    test('重叠时先放开始更早的，再放更长的', () {
      final MonthWeekLayout layout = layoutMonthWeek(
        instances: <EventInstance>[
          inst('晚但长', at(3, 3, 8), at(3, 5, 8)),
          inst('早但短', at(3, 2, 23), at(3, 3, 1)),
        ],
        weekStart: weekStart,
        dates: dates,
      );
      final MonthSegment earlier = layout.visible.firstWhere(
        (MonthSegment s) => s.instance.title == '早但短',
      );
      expect(earlier.lane, 0);
      expect(earlier.startCol, 0);
      final MonthSegment later = layout.visible.firstWhere(
        (MonthSegment s) => s.instance.title == '晚但长',
      );
      expect(later.lane, 1);
    });
  });

  test('这一周之外的事件被忽略', () {
    final MonthWeekLayout layout = layoutMonthWeek(
      instances: <EventInstance>[inst('下周', at(3, 10, 9), at(3, 10, 10))],
      weekStart: weekStart,
      dates: dates,
    );
    expect(layout.visible, isEmpty);
    expect(layout.overflow, List<int>.filled(7, 0));
  });
}
