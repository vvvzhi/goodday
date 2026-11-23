import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/calendar/calendar_expander.dart';
import 'package:goodday/core/time/time_formatter.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();
  const CalendarExpander expander = CalendarExpander();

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

  Event event({
    String id = 'e1',
    required int startUtc,
    required int endUtc,
    String timezone = 'America/New_York',
    String? rrule,
    bool isAllDay = false,
    String? allDayStartDate,
    String? allDayEndDate,
    String title = 'standup',
  }) {
    return Event(
      id: id,
      calendarId: 'cal1',
      title: title,
      startUtc: startUtc,
      endUtc: endUtc,
      timezone: timezone,
      isAllDay: isAllDay,
      allDayStartDate: allDayStartDate,
      allDayEndDate: allDayEndDate,
      rrule: rrule,
      tagIds: const <String>[],
      reminders: const <Reminder>[],
      status: EventStatus.confirmed,
      createdAt: 0,
      updatedAt: 0,
    );
  }

  group('RRULE + 夏令时', () {
    test('每天 09:00 在 DST 切换后仍保持墙上时间', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final Event master = event(
        startUtc: wall('America/New_York', 2026, 3, 6, 9),
        endUtc: wall('America/New_York', 2026, 3, 6, 10),
        rrule: 'FREQ=DAILY;COUNT=10',
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: const <EventOverride>[],
        startUtc: DateTime.utc(2026, 3, 5).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 3, 12).millisecondsSinceEpoch,
      );

      expect(
        instances.map((EventInstance i) => formatter.formatDate(i.startUtc)),
        <String>[
          '2026-03-06',
          '2026-03-07',
          '2026-03-08',
          '2026-03-09',
          '2026-03-10',
          '2026-03-11',
        ],
      );
      for (final EventInstance instance in instances) {
        expect(formatter.formatTime(instance.startUtc), '09:00');
      }
      expect(formatter.formatOffset(instances[1].startUtc), '-05:00');
      expect(formatter.formatOffset(instances[2].startUtc), '-04:00');
    });

    test('全天重复事件按当地日期顺延（含 DST）', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final Event master = event(
        startUtc: wall('America/New_York', 2026, 3, 2),
        endUtc: wall('America/New_York', 2026, 3, 3),
        rrule: 'FREQ=WEEKLY;COUNT=3',
        isAllDay: true,
        allDayStartDate: '2026-03-02',
        allDayEndDate: '2026-03-03',
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: const <EventOverride>[],
        startUtc: DateTime.utc(2026, 3, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 3, 30).millisecondsSinceEpoch,
      );

      expect(instances.map((EventInstance i) => i.allDayStartDate), <String>[
        '2026-03-02',
        '2026-03-09',
        '2026-03-16',
      ]);
      for (final EventInstance instance in instances) {
        expect(formatter.formatTime(instance.startUtc), '00:00');
      }
    });
  });

  group('UNTIL 与窗口裁剪', () {
    test('UNTIL 按真实 UTC 截止，重复规则不再产生 4 月的实例', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final Event master = event(
        startUtc: wall('America/New_York', 2026, 3, 2, 9),
        endUtc: wall('America/New_York', 2026, 3, 2, 10),
        rrule: 'FREQ=WEEKLY;BYDAY=MO;UNTIL=20260331T235959Z',
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: const <EventOverride>[],
        startUtc: DateTime.utc(2026, 3, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 4, 30).millisecondsSinceEpoch,
      );

      expect(instances, hasLength(5));
      expect(formatter.formatDate(instances.last.startUtc), '2026-03-30');
      expect(
        instances.every(
          (EventInstance i) => formatter.formatTime(i.startUtc) == '09:00',
        ),
        isTrue,
      );
    });

    test('窗口是半开区间，结束时刻上的实例不包含', () {
      final Event master = event(
        startUtc: wall('America/New_York', 2026, 3, 6, 9),
        endUtc: wall('America/New_York', 2026, 3, 6, 10),
        rrule: 'FREQ=DAILY;COUNT=10',
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: const <EventOverride>[],
        startUtc: DateTime.utc(2026, 3, 6).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 3, 8).millisecondsSinceEpoch,
      );

      expect(instances, hasLength(2));
      expect(instances.map((EventInstance i) => i.occurrenceStartUtc), <int>[
        wall('America/New_York', 2026, 3, 6, 9),
        wall('America/New_York', 2026, 3, 7, 9),
      ]);
    });

    test('上限 maxInstances 生效', () {
      const CalendarExpander capped = CalendarExpander(maxInstances: 3);
      final Event master = event(
        startUtc: wall('America/New_York', 2026, 3, 6, 9),
        endUtc: wall('America/New_York', 2026, 3, 6, 10),
        rrule: 'FREQ=DAILY;COUNT=100',
      );

      final List<EventInstance> instances = capped.expandEvent(
        event: master,
        overrides: const <EventOverride>[],
        startUtc: DateTime.utc(2026, 3, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 6, 1).millisecondsSinceEpoch,
      );
      expect(instances, hasLength(3));
    });
  });

  group('override 例外', () {
    test('改时间：该次出现整体替换，fromOverride = true', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final int seriesStart = wall('America/New_York', 2026, 3, 2, 9);
      final Event master = event(
        startUtc: seriesStart,
        endUtc: seriesStart + const Duration(hours: 1).inMilliseconds,
        rrule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
      );
      final int occurrence = wall('America/New_York', 2026, 3, 9, 9);

      final EventOverride override = EventOverride(
        id: 'o1',
        eventId: master.id,
        occurrenceStartUtc: occurrence,
        kind: OverrideKind.modified,
        isAllDay: false,
        title: 'standup（改期）',
        startUtc: wall('America/New_York', 2026, 3, 9, 11),
        endUtc: wall('America/New_York', 2026, 3, 9, 12),
        timezone: 'America/New_York',
        createdAt: 0,
        updatedAt: 0,
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: <EventOverride>[override],
        startUtc: DateTime.utc(2026, 3, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 4, 1).millisecondsSinceEpoch,
      );

      expect(instances, hasLength(4));
      final EventInstance changed = instances.firstWhere(
        (EventInstance i) => i.occurrenceStartUtc == occurrence,
      );
      expect(changed.fromOverride, isTrue);
      expect(changed.overrideId, 'o1');
      expect(formatter.formatDateTime(changed.startUtc), '2026-03-09 11:00');
      expect(changed.title, 'standup（改期）');

      // 其它三次仍按主规则 09:00。
      final List<EventInstance> others = instances
          .where((EventInstance i) => i.occurrenceStartUtc != occurrence)
          .toList();
      expect(
        others.every(
          (EventInstance i) => formatter.formatTime(i.startUtc) == '09:00',
        ),
        isTrue,
      );
      expect(others.every((EventInstance i) => !i.fromOverride), isTrue);
    });

    test('删除某一次：等价 EXDATE，实例消失且总数减一', () {
      final int seriesStart = wall('America/New_York', 2026, 3, 2, 9);
      final Event master = event(
        startUtc: seriesStart,
        endUtc: seriesStart + const Duration(hours: 1).inMilliseconds,
        rrule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
      );
      final EventOverride deleted = EventOverride(
        id: 'o2',
        eventId: master.id,
        occurrenceStartUtc: wall('America/New_York', 2026, 3, 16, 9),
        kind: OverrideKind.deleted,
        isAllDay: false,
        createdAt: 0,
        updatedAt: 0,
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: <EventOverride>[deleted],
        startUtc: DateTime.utc(2026, 3, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 4, 1).millisecondsSinceEpoch,
      );

      expect(instances, hasLength(3));
      expect(
        instances.any(
          (EventInstance i) =>
              i.occurrenceStartUtc == deleted.occurrenceStartUtc,
        ),
        isFalse,
      );
    });

    test('原始 occurrence 在窗口外的 override 只要落到窗口内就出现', () {
      final TimeFormatter formatter = TimeFormatter(
        timeZone: 'America/New_York',
      );
      final int seriesStart = wall('America/New_York', 2026, 1, 5, 9);
      final Event master = event(
        startUtc: seriesStart,
        endUtc: seriesStart + const Duration(hours: 1).inMilliseconds,
        rrule: 'FREQ=WEEKLY;BYDAY=MO',
      );
      final EventOverride moved = EventOverride(
        id: 'o3',
        eventId: master.id,
        occurrenceStartUtc: seriesStart,
        kind: OverrideKind.modified,
        isAllDay: false,
        title: '一月的会议挪到三月',
        startUtc: wall('America/New_York', 2026, 3, 9, 15),
        endUtc: wall('America/New_York', 2026, 3, 9, 16),
        timezone: 'America/New_York',
        createdAt: 0,
        updatedAt: 0,
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: master,
        overrides: <EventOverride>[moved],
        startUtc: DateTime.utc(2026, 3, 8).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 3, 10).millisecondsSinceEpoch,
      );

      final EventInstance movedInstance = instances.firstWhere(
        (EventInstance i) => i.overrideId == 'o3',
      );
      expect(movedInstance.fromOverride, isTrue);
      expect(
        formatter.formatDateTime(movedInstance.startUtc),
        '2026-03-09 15:00',
      );
    });

    test('单次事件也能被 override 覆盖', () {
      final int start = wall('Europe/Berlin', 2026, 5, 1, 10);
      final Event single = event(
        startUtc: start,
        endUtc: start + const Duration(hours: 1).inMilliseconds,
        timezone: 'Europe/Berlin',
      );
      final EventOverride override = EventOverride(
        id: 'o4',
        eventId: single.id,
        occurrenceStartUtc: start,
        kind: OverrideKind.modified,
        isAllDay: false,
        title: '改到下午',
        startUtc: wall('Europe/Berlin', 2026, 5, 1, 16),
        endUtc: wall('Europe/Berlin', 2026, 5, 1, 17),
        timezone: 'Europe/Berlin',
        createdAt: 0,
        updatedAt: 0,
      );

      final List<EventInstance> instances = expander.expandEvent(
        event: single,
        overrides: <EventOverride>[override],
        startUtc: DateTime.utc(2026, 5, 1).millisecondsSinceEpoch,
        endUtc: DateTime.utc(2026, 5, 2).millisecondsSinceEpoch,
      );

      expect(instances, hasLength(1));
      expect(instances.single.fromOverride, isTrue);
      expect(instances.single.startUtc, override.startUtc);
    });
  });
}
