import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../calendar/calendar_expander.dart';
import '../db/connection.dart';
import '../db/database.dart';
import '../db/local_store.dart';
import '../time/platform_time_zone.dart';
import '../time/time_zone_service.dart';
import 'local_notification_gateway.dart';
import 'reminder_manifest.dart';
import 'reminder_scheduler.dart';

/// WorkManager 的唯一任务名（注册与测试都用它）。
const String reminderPeriodicTaskName = 'goodday.reminder.refresh';

/// WorkManager 的后台入口（必须在顶层并标注 `vm:entry-point`）。
///
/// 真正触发通知的不是这个任务，而是前台调度器写入 AlarmManager 的
/// `zonedSchedule`；这里只负责“每 6 小时把窗口往后推”，把 `now+14d`
/// 新进入窗口的提醒补进系统。
@pragma('vm:entry-point')
void reminderCallbackDispatcher() {
  Workmanager().executeTask((
    String taskName,
    Map<String, dynamic>? inputData,
  ) async {
    if (taskName != reminderPeriodicTaskName) return true;
    return refreshRemindersInBackground();
  });
}

/// 后台重算一次窗口。返回 `true` 让 WorkManager 认为任务成功。
///
/// 后台 isolate 里**不能**申请权限、不能用 UI，只能读写本地库 + 调通知插件。
Future<bool> refreshRemindersInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  TimeZoneService.ensureInitialized();

  AppDatabase? database;
  try {
    database = AppDatabase(openAppConnection());
    final LocalStore store = LocalStore(
      database,
      expander: const CalendarExpander(),
    );
    const ReminderManifest manifest = FileReminderManifest();
    final ReminderManifestData snapshot = await manifest.read();
    final String zone = snapshot.timeZone.isEmpty || snapshot.timeZone == 'UTC'
        ? platformDefaultTimeZone()
        : snapshot.timeZone;

    final ReminderScheduler scheduler = ReminderScheduler(
      store: store,
      gateway: LocalNotificationGateway(),
      manifest: manifest,
      timeZone: () => zone,
    );
    // 不调 start()：后台只算一轮，不要订阅数据流、也不要 6h 定时器。
    final ReminderSyncResult result = await scheduler.syncNow();
    scheduler.dispose();
    return result.ok;
  } on Object catch (error) {
    debugPrint('后台提醒重算失败：$error');
    // 返回 false 让 WorkManager 按退避策略重试。
    return false;
  } finally {
    await database?.close();
  }
}

/// 注册 Android 的 6 小时周期任务。
class AndroidBackgroundRefresh {
  const AndroidBackgroundRefresh();

  Future<void> ensureRegistered({
    Duration frequency = const Duration(hours: 6),
  }) async {
    if (!Platform.isAndroid) return;
    await Workmanager().initialize(reminderCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      reminderPeriodicTaskName,
      reminderPeriodicTaskName,
      frequency: frequency,
      // 首次延迟 1 小时：冷启动那一轮由前台调度器负责，避免重复计算。
      initialDelay: const Duration(hours: 1),
      constraints: Constraints(networkType: NetworkType.notRequired),
      // keep：每次启动都重注册时不要重置已有周期，否则频繁冷启动会永远等不到触发。
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  /// 调试/诊断用：取消周期任务。
  Future<void> cancel() async {
    if (!Platform.isAndroid) return;
    await Workmanager().cancelByUniqueName(reminderPeriodicTaskName);
  }
}
