import 'package:meta/meta.dart';

import 'reminder_manifest.dart';
import 'reminder_plan.dart';

/// 计划与既有清单的差集：新增/更新哪些、取消哪些。
@immutable
class ReminderDiff {
  const ReminderDiff({required this.toSchedule, required this.toCancel});

  static const ReminderDiff empty = ReminderDiff(
    toSchedule: <PlannedReminder>[],
    toCancel: <ScheduledReminderRecord>[],
  );

  /// 需要写入系统的提醒（新建 + 内容变化后覆盖）。
  final List<PlannedReminder> toSchedule;

  /// 需要取消的旧提醒（事件被删/改时间/关闭提醒/滑出窗口）。
  final List<ScheduledReminderRecord> toCancel;

  bool get isEmpty => toSchedule.isEmpty && toCancel.isEmpty;

  @override
  String toString() =>
      'ReminderDiff(schedule=${toSchedule.length}, cancel=${toCancel.length})';
}

/// 计算差集。
///
/// * 计划里有、清单里没有 → 新增；
/// * id 相同但指纹不同（标题/时间被改）→ 重新调度同一 id（原地覆盖）；
/// * 清单里有、计划里没有 → 取消（过期、被删、提醒被关掉）。
///
/// 只比较 id 不做「先取消再新建」：`zonedSchedule` 对同一 id 本身就是替换语义，
/// 这样在 Windows 上也不会因为一次 edit 留下两条计划任务。
ReminderDiff diffReminderPlan({
  required List<PlannedReminder> desired,
  required List<ScheduledReminderRecord> scheduled,
}) {
  final Map<int, ScheduledReminderRecord> existing =
      <int, ScheduledReminderRecord>{
        for (final ScheduledReminderRecord record in scheduled)
          record.notificationId: record,
      };
  final Set<int> desiredIds = <int>{
    for (final PlannedReminder reminder in desired) reminder.notificationId,
  };

  final List<PlannedReminder> toSchedule = <PlannedReminder>[];
  for (final PlannedReminder reminder in desired) {
    final ScheduledReminderRecord? previous = existing[reminder.notificationId];
    if (previous == null || previous.fingerprint != reminder.fingerprint) {
      toSchedule.add(reminder);
    }
  }

  final List<ScheduledReminderRecord> toCancel = <ScheduledReminderRecord>[
    for (final ScheduledReminderRecord record in scheduled)
      if (!desiredIds.contains(record.notificationId)) record,
  ];

  if (toSchedule.isEmpty && toCancel.isEmpty) return ReminderDiff.empty;
  return ReminderDiff(toSchedule: toSchedule, toCancel: toCancel);
}
