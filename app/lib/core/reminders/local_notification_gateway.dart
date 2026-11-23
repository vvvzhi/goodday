import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../time/time_zone_service.dart';
import 'notification_gateway.dart';

/// 真实的通知网关。
///
/// * Android：`zonedSchedule` → AlarmManager（`exactAllowWhileIdle`，需要
///   `SCHEDULE_EXACT_ALARM`），由系统在到点时唤醒并显示通知；
/// * Windows：同一个 `zonedSchedule`，底层是本插件的 `AddToSchedule`，
///   写进系统的计划通知表，**应用退出后仍会触发**。
///
/// 没有引入 `local_notifier`：它的通知只在进程存活时显示，无法满足
/// “退出后仍提醒”的需求，见 `app/README.md` 的选择理由。
class LocalNotificationGateway implements NotificationGateway {
  LocalNotificationGateway({
    FlutterLocalNotificationsPlugin? plugin,
    TimeZoneService service = const TimeZoneService(),
    this.appName = 'GoodDay',
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _service = service;

  /// Android 通知渠道（8.0+ 必须）。
  static const String channelId = 'goodday_reminders';
  static const String channelName = '日程提醒';
  static const String channelDescription = '根据日程的提醒时间在设备本地触发';

  /// 通知小图标（`res/drawable/ic_stat_goodday.xml`）。
  static const String androidIcon = 'ic_stat_goodday';

  /// Windows 的 AUMID，必须与打包配置里的一致。
  static const String windowsAppUserModelId = 'com.goodday.goodday';

  /// Windows 通知激活回调的 COM GUID（固定值，生成一次即可）。
  static const String windowsCallbackGuid =
      'c0e5b7b2-9c1d-4f3a-9d5e-1a2b3c4d5e6f';

  final FlutterLocalNotificationsPlugin _plugin;
  final TimeZoneService _service;
  final String appName;

  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    TimeZoneService.ensureInitialized();
    final InitializationSettings settings = InitializationSettings(
      android: const AndroidInitializationSettings(androidIcon),
      windows: Platform.isWindows
          ? WindowsInitializationSettings(
              appName: appName,
              appUserModelId: windowsAppUserModelId,
              guid: windowsCallbackGuid,
            )
          : null,
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  @override
  Future<void> schedule(ReminderNotification notification) async {
    await initialize();
    final tz.Location location = _service.resolve(notification.timeZone);
    final tz.TZDateTime when = tz.TZDateTime.from(
      DateTime.fromMillisecondsSinceEpoch(notification.triggerUtc, isUtc: true),
      location,
    );
    // Windows 实现遇到过去时间会抛 ArgumentError；这里提前跳过，
    // 由调度器在下一轮重算里补上真正还需要的提醒。
    if (!when.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      id: notification.notificationId,
      title: notification.title,
      body: notification.body,
      scheduledDate: when,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: notification.payload,
    );
  }

  @override
  Future<void> show({
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();
    await _plugin.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: _details(),
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int notificationId) async {
    await initialize();
    await _plugin.cancel(id: notificationId);
  }

  NotificationDetails _details() {
    return NotificationDetails(
      android: const AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        icon: androidIcon,
        playSound: true,
        enableVibration: true,
        // 通知到点时如果应用在前台，也走系统通知栏，避免被误认为没提醒。
        visibility: NotificationVisibility.public,
      ),
      windows: const WindowsNotificationDetails(),
    );
  }
}
