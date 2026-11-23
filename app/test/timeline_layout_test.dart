import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/civil_dates.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';
import 'package:goodday/features/timeline/timeline_layout.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();
  final CivilDates dates = CivilDates(timeZone: 'Asia/Shanghai');
  const double hourHeight = 60;

  setUpAll(TimeZoneService.ensureInitialized);

  int at(int day, int hour, [int minute = 0]) => zones.wallTimeToUtcMillis(
    'Asia/Shanghai',
    year: 2026,
    month: 3,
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

  final DateTime day = DateTime.utc(2026, 3, 8);

  test('不重叠的事件都是单栏，top/height 按小时等比换算', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('A', at(8, 9), at(8, 10)),
        inst('B', at(8, 14), at(8, 15, 30)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    expect(blocks.length, 2);
    expect(blocks.every((TimelineBlock b) => b.columns == 1), isTrue);
    expect(blocks.first.top, 9 * hourHeight);
    expect(blocks.first.height, hourHeight);
    expect(blocks.last.height, 90);
  });

  test('重叠事件按贪心分栏，同 cluster 共享栏数', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('A', at(8, 9), at(8, 10)),
        inst('B', at(8, 9, 30), at(8, 10, 30)),
        inst('C', at(8, 12), at(8, 13)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    final TimelineBlock a = blocks.firstWhere(
      (TimelineBlock b) => b.instance.title == 'A',
    );
    final TimelineBlock b = blocks.firstWhere(
      (TimelineBlock b) => b.instance.title == 'B',
    );
    final TimelineBlock c = blocks.firstWhere(
      (TimelineBlock b) => b.instance.title == 'C',
    );
    expect(a.columns, 2);
    expect(b.columns, 2);
    expect(a.column, 0);
    expect(b.column, 1);
    // 12:00 与上午的 cluster 不重叠，单独一栏。
    expect(c.columns, 1);
    expect(c.column, 0);
  });

  test('三个事件互相重叠时分成三栏', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('A', at(8, 9), at(8, 12)),
        inst('B', at(8, 9), at(8, 11)),
        inst('C', at(8, 9), at(8, 10)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    expect(blocks.map((TimelineBlock b) => b.column).toSet(), <int>{0, 1, 2});
    expect(blocks.every((TimelineBlock b) => b.columns == 3), isTrue);
  });

  test('栏位可复用：同一 cluster 内先排长的，C 只能排到剩余栏', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('A', at(8, 9), at(8, 10)),
        inst('B', at(8, 9), at(8, 12)),
        inst('C', at(8, 10), at(8, 11)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    final TimelineBlock b = blocks.firstWhere(
      (TimelineBlock x) => x.instance.title == 'B',
    );
    final TimelineBlock c = blocks.firstWhere(
      (TimelineBlock x) => x.instance.title == 'C',
    );
    // B 更长，排第 0 栏；C 开始时 A 已结束但 B 还占着第 0 栏。
    expect(b.column, 0);
    expect(c.column, 1);
    expect(c.columns, 2);
  });

  test('不同 cluster 的栏数互不影响', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('A', at(8, 9), at(8, 12)),
        inst('B', at(8, 9), at(8, 10)),
        inst('C', at(8, 10), at(8, 11)),
        inst('D', at(8, 15), at(8, 16)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    final TimelineBlock d = blocks.firstWhere(
      (TimelineBlock x) => x.instance.title == 'D',
    );
    expect(d.columns, 1);
    expect(d.column, 0);
  });

  test('跨天事件被裁剪到当天，夜间部分从 0 点开始', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('昨夜', at(7, 22), at(8, 2)),
        inst('到明天', at(8, 23), at(9, 1)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    final TimelineBlock night = blocks.firstWhere(
      (TimelineBlock b) => b.instance.title == '昨夜',
    );
    expect(night.top, 0);
    expect(night.height, 2 * hourHeight);
    expect(night.startUtc, dates.startOfDayUtc(day));

    final TimelineBlock late_ = blocks.firstWhere(
      (TimelineBlock b) => b.instance.title == '到明天',
    );
    expect(late_.top, 23 * hourHeight);
    expect(late_.endUtc, dates.endOfDayUtc(day));
  });

  test('全天事件与其它日期的事件不进入时间轴', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[
        inst('全天', at(8, 0), at(9, 0), isAllDay: true),
        inst('明天', at(9, 9), at(9, 10)),
      ],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
    );
    expect(blocks, isEmpty);
  });

  test('过短的事件按 minHeight 托底，避免点不到', () {
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: <EventInstance>[inst('5 分钟', at(8, 9), at(8, 9, 5))],
      day: day,
      dates: dates,
      hourHeight: hourHeight,
      minHeight: 24,
    );
    expect(blocks.single.height, 24);
    expect(blocks.single.top, 9 * hourHeight);
  });
}
