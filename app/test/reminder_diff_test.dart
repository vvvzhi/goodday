import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/reminders/reminder_diff.dart';
import 'package:goodday/core/reminders/reminder_manifest.dart';
import 'package:goodday/core/reminders/reminder_plan.dart';

void main() {
  PlannedReminder planned({
    int id = 101,
    String title = '周会',
    int trigger = 1000,
    int start = 2000,
    int end = 3000,
  }) {
    return PlannedReminder(
      notificationId: id,
      eventId: 'event-1',
      occurrenceStartUtc: start,
      reminderIndex: 0,
      triggerUtc: trigger,
      startUtc: start,
      endUtc: end,
      title: title,
      body: '2026-05-01 09:00–10:00',
      isAllDay: false,
    );
  }

  ScheduledReminderRecord recordOf(PlannedReminder reminder) {
    return ScheduledReminderRecord(
      notificationId: reminder.notificationId,
      eventId: reminder.eventId,
      occurrenceStartUtc: reminder.occurrenceStartUtc,
      triggerUtc: reminder.triggerUtc,
      fingerprint: reminder.fingerprint,
      title: reminder.title,
    );
  }

  test('空清单：全部新增，没有取消', () {
    final ReminderDiff diff = diffReminderPlan(
      desired: <PlannedReminder>[planned(), planned(id: 102, trigger: 1500)],
      scheduled: const <ScheduledReminderRecord>[],
    );

    expect(diff.toSchedule, hasLength(2));
    expect(diff.toCancel, isEmpty);
    expect(diff.isEmpty, isFalse);
  });

  test('计划与清单一致：不产生任何操作', () {
    final PlannedReminder reminder = planned();
    final ReminderDiff diff = diffReminderPlan(
      desired: <PlannedReminder>[reminder],
      scheduled: <ScheduledReminderRecord>[recordOf(reminder)],
    );

    expect(diff.isEmpty, isTrue);
  });

  test('内容变化（标题）→ 同一 id 重新调度', () {
    final PlannedReminder before = planned(title: '周会');
    final PlannedReminder after = planned(title: '周会（改到 3 楼）');
    final ReminderDiff diff = diffReminderPlan(
      desired: <PlannedReminder>[after],
      scheduled: <ScheduledReminderRecord>[recordOf(before)],
    );

    expect(diff.toCancel, isEmpty);
    expect(diff.toSchedule.single.notificationId, after.notificationId);
    expect(diff.toSchedule.single.title, '周会（改到 3 楼）');
  });

  test('计划里消失 → 取消旧通知', () {
    final PlannedReminder gone = planned();
    final ReminderDiff diff = diffReminderPlan(
      desired: const <PlannedReminder>[],
      scheduled: <ScheduledReminderRecord>[recordOf(gone)],
    );

    expect(diff.toSchedule, isEmpty);
    expect(diff.toCancel.single.notificationId, gone.notificationId);
  });
}
