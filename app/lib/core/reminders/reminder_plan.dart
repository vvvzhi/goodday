import 'package:meta/meta.dart';

import '../../domain/domain.dart';
import '../time/time_formatter.dart';
import 'notification_id.dart';

/// 窗口长度：每次只保证 `[now, now + 14d]` 内的提醒已经交给系统。
const Duration reminderWindow = Duration(days: 14);

/// 触发时间至少要比「现在」晚这么多，才算还能调度。
///
/// Windows 平台的 `zonedSchedule` 对“过去时间”会直接抛 [ArgumentError]，
/// 而从算出计划到真正进原生层有几十毫秒延迟，所以留一点余量。
const int minimumTriggerLeadMillis = 1000;

/// 一条待调度的提醒。
///
/// 纯数据对象：不碰插件、不碰数据库，方便直接单测与 diff。
@immutable
class PlannedReminder {
  const PlannedReminder({
    required this.notificationId,
    required this.eventId,
    required this.occurrenceStartUtc,
    required this.reminderIndex,
    required this.triggerUtc,
    required this.startUtc,
    required this.endUtc,
    required this.title,
    required this.body,
    required this.isAllDay,
  });

  /// 稳定 id，见 [notificationIdFor]。
  final int notificationId;

  /// master event id（重复日程的多个实例共享）。
  final String eventId;

  /// 该实例的 RECURRENCE-ID（UTC 毫秒）。
  final int occurrenceStartUtc;

  /// 提醒在 `EventInstance.reminders` 里的原始下标。
  final int reminderIndex;

  /// 通知触发时刻（UTC 毫秒）。
  final int triggerUtc;

  /// 事件开始/结束（UTC 毫秒），仅用于 diff 指纹与诊断展示。
  final int startUtc;
  final int endUtc;

  final String title;
  final String body;
  final bool isAllDay;

  /// 点通知时回传给业务的 payload。
  String get payload => 'event:$eventId';

  /// 内容指纹：标题/正文/时间任一变化都要重新调度（同一 id 覆盖）。
  int get fingerprint => reminderFingerprint(
    title: title,
    body: body,
    startUtc: startUtc,
    endUtc: endUtc,
    triggerUtc: triggerUtc,
  );

  @override
  String toString() =>
      'PlannedReminder(#$notificationId $eventId@$occurrenceStartUtc '
      'trigger=$triggerUtc)';
}

/// 内容指纹（FNV-1a 32 位）。只用于“是否需要重新调度”的相等判断。
int reminderFingerprint({
  required String title,
  required String body,
  required int startUtc,
  required int endUtc,
  required int triggerUtc,
}) {
  const int offset = 0x811C9DC5;
  const int prime = 0x01000193;
  final String key =
      '$title\u0000$body\u0000$startUtc\u0000$endUtc\u0000$triggerUtc';
  int hash = offset;
  for (final int unit in key.codeUnits) {
    hash = ((hash ^ unit) * prime) & 0xFFFFFFFF;
  }
  return hash;
}

/// 从展开后的实例生成窗口内的提醒计划。
///
/// 规则：
/// * `status == cancelled` 的实例不提醒；
/// * 只取 `triggerUtc` 在 `(now, now + window]` 内的提醒，过期的直接丢；
/// * 一个实例多个提醒 → 多条计划，id 用提醒下标区分，不互相覆盖；
/// * 重复日程只处理**展开后**落在窗口内的实例（展开由 `LocalStore` 负责，
///   这里绝不碰 RRULE）；
/// * 同一 id 只保留一条（数据异常时的兜底）。
List<PlannedReminder> buildReminderPlan({
  required List<EventInstance> instances,
  required int nowUtc,
  required TimeFormatter formatter,
  Duration window = reminderWindow,
}) {
  final int windowEndUtc = nowUtc + window.inMilliseconds;
  final int earliestTrigger = nowUtc + minimumTriggerLeadMillis;
  final Map<int, PlannedReminder> byId = <int, PlannedReminder>{};

  for (final EventInstance instance in instances) {
    if (instance.status == EventStatus.cancelled) continue;

    final String title = instance.title.trim().isEmpty
        ? '未命名日程'
        : instance.title.trim();
    final String body = _describe(instance, formatter);

    for (int index = 0; index < instance.reminders.length; index++) {
      final Reminder reminder = instance.reminders[index];
      if (!reminder.enabled) continue;

      final int triggerUtc =
          instance.startUtc - reminder.minutesBefore * 60 * 1000;
      if (triggerUtc < earliestTrigger) continue;
      if (triggerUtc > windowEndUtc) continue;

      final int id = notificationIdFor(
        eventId: instance.eventId,
        occurrenceStartUtc: instance.occurrenceStartUtc,
        reminderIndex: index,
      );
      byId[id] = PlannedReminder(
        notificationId: id,
        eventId: instance.eventId,
        occurrenceStartUtc: instance.occurrenceStartUtc,
        reminderIndex: index,
        triggerUtc: triggerUtc,
        startUtc: instance.startUtc,
        endUtc: instance.endUtc,
        title: title,
        body: body,
        isAllDay: instance.isAllDay,
      );
    }
  }

  final List<PlannedReminder> plan = byId.values.toList(growable: false)
    ..sort((PlannedReminder a, PlannedReminder b) {
      final int byTrigger = a.triggerUtc.compareTo(b.triggerUtc);
      return byTrigger != 0
          ? byTrigger
          : a.notificationId.compareTo(b.notificationId);
    });
  return plan;
}

String _describe(EventInstance instance, TimeFormatter formatter) {
  if (instance.isAllDay) {
    final String? start = instance.allDayStartDate;
    final String? end = instance.allDayEndDate;
    if (start != null && end != null) {
      return '全天 · ${formatter.formatAllDayRange(start, end)}';
    }
  }
  return formatter.formatRange(instance.startUtc, instance.endUtc);
}
