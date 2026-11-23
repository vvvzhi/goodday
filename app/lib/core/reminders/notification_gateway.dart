import 'package:meta/meta.dart';

/// 一条要交给系统通知中心的提醒。
@immutable
class ReminderNotification {
  const ReminderNotification({
    required this.notificationId,
    required this.triggerUtc,
    required this.timeZone,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int notificationId;

  /// 触发时刻（UTC 毫秒）。
  final int triggerUtc;

  /// IANA 时区名；`zonedSchedule` 需要它来构造 `TZDateTime`。
  final String timeZone;

  final String title;
  final String body;

  /// 点击通知时回传（`event:<eventId>`）。
  final String payload;
}

/// 通知平台的抽象（Android 走 AlarmManager，Windows 走 ToastNotifier 的计划任务）。
abstract class NotificationGateway {
  /// 幂等初始化；重复调用不应重复注册渠道。
  Future<void> initialize();

  /// 调度一条通知；同一 [ReminderNotification.notificationId] 会被覆盖。
  Future<void> schedule(ReminderNotification notification);

  /// 立刻弹一条（诊断面板“立即测试”用）。
  Future<void> show({
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  });

  Future<void> cancel(int notificationId);
}
