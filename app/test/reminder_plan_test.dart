import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/reminders/reminder_plan.dart';
import 'package:goodday/core/time/time_formatter.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();
  final TimeFormatter formatter = TimeFormatter(timeZone: 'Asia/Shanghai');

  setUpAll(TimeZoneService.ensureInitialized);

  int wall(int y, int m, int d, [int h = 0, int min = 0]) =>
      zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: y,
        month: m,
        day: d,
        hour: h,
        minute: min,
      );

  EventInstance instance({
    required int startUtc,
    required int endUtc,
    required List<Reminder> reminders,
    int? occurrenceStartUtc,
    String title = '周会',
    EventStatus status = EventStatus.confirmed,
    bool isAllDay = false,
    String? allDayStartDate,
    String? allDayEndDate,
  }) {
    return EventInstance(
      eventId: 'event-1',
      occurrenceStartUtc: occurrenceStartUtc ?? startUtc,
      startUtc: startUtc,
      endUtc: endUtc,
      title: title,
      timezone: 'Asia/Shanghai',
      isAllDay: isAllDay,
      reminders: reminders,
      status: status,
      fromOverride: false,
      allDayStartDate: allDayStartDate,
      allDayEndDate: allDayEndDate,
    );
  }

  Reminder reminder(int minutes, {bool enabled = true, String? id}) =>
      Reminder(id: id ?? 'r$minutes', minutesBefore: minutes, enabled: enabled);

  test('一个事件的多个提醒都进入计划，并按触发时间排序', () {
    final int now = wall(2026, 5, 1, 7);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 1, 9),
          endUtc: wall(2026, 5, 1, 10),
          reminders: <Reminder>[reminder(0), reminder(15), reminder(60)],
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan, hasLength(3));
    expect(plan.map((PlannedReminder r) => r.triggerUtc).toList(), <int>[
      wall(2026, 5, 1, 8),
      wall(2026, 5, 1, 8, 45),
      wall(2026, 5, 1, 9),
    ]);
    expect(
      plan.map((PlannedReminder r) => r.notificationId).toSet(),
      hasLength(3),
    );
  });

  test('已过期的提醒不调度', () {
    final int now = wall(2026, 5, 1, 10);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 1, 9),
          endUtc: wall(2026, 5, 1, 9, 30),
          reminders: <Reminder>[reminder(15), reminder(0)],
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan, isEmpty);
  });

  test('14 天窗口之外不调度', () {
    final int now = wall(2026, 5, 1, 8);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 20, 9),
          endUtc: wall(2026, 5, 20, 10),
          reminders: <Reminder>[reminder(15)],
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan, isEmpty);
  });

  test('cancelled 与 disabled 的提醒都跳过', () {
    final int now = wall(2026, 5, 1, 8);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 1, 9),
          endUtc: wall(2026, 5, 1, 10),
          reminders: <Reminder>[reminder(15)],
          status: EventStatus.cancelled,
        ),
        instance(
          startUtc: wall(2026, 5, 1, 11),
          endUtc: wall(2026, 5, 1, 12),
          reminders: <Reminder>[reminder(15, enabled: false), reminder(30)],
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan, hasLength(1));
    expect(plan.single.triggerUtc, wall(2026, 5, 1, 10, 30));
  });

  test('正文走 TimeFormatter，包含事件时间段', () {
    final int now = wall(2026, 5, 1, 8);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 1, 9),
          endUtc: wall(2026, 5, 1, 10, 30),
          reminders: <Reminder>[reminder(15)],
          title: '  设计评审  ',
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan.single.title, '设计评审');
    expect(plan.single.body, '2026-05-01 09:00–10:30');
    expect(plan.single.payload, 'event:event-1');
  });

  test('全天事件的正文标出“全天”和日期', () {
    final int now = wall(2026, 5, 1, 8);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 2),
          endUtc: wall(2026, 5, 3),
          reminders: <Reminder>[reminder(0)],
          isAllDay: true,
          allDayStartDate: '2026-05-02',
          allDayEndDate: '2026-05-03',
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan.single.body, '全天 · 2026-05-02');
  });

  test('同一事件的两个实例各自调度，id 不冲突', () {
    final int now = wall(2026, 5, 1, 8);
    final List<PlannedReminder> plan = buildReminderPlan(
      instances: <EventInstance>[
        instance(
          startUtc: wall(2026, 5, 1, 9),
          endUtc: wall(2026, 5, 1, 10),
          occurrenceStartUtc: wall(2026, 5, 1, 9),
          reminders: <Reminder>[reminder(15)],
        ),
        instance(
          startUtc: wall(2026, 5, 8, 9),
          endUtc: wall(2026, 5, 8, 10),
          occurrenceStartUtc: wall(2026, 5, 8, 9),
          reminders: <Reminder>[reminder(15)],
        ),
      ],
      nowUtc: now,
      formatter: formatter,
    );

    expect(plan, hasLength(2));
    expect(
      plan.map((PlannedReminder r) => r.notificationId).toSet(),
      hasLength(2),
    );
  });
}
