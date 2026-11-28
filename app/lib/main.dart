import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:uuid/uuid.dart';

import 'api/dio_sync_transport.dart';
import 'app.dart';
import 'core/auth/auth_gateway.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/token_store.dart';
import 'core/bootstrap.dart';
import 'core/desktop/windows_host.dart';
import 'core/providers.dart';
import 'core/reminders/android_background.dart';
import 'core/reminders/android_permissions.dart';
import 'core/reminders/local_notification_gateway.dart';
import 'core/reminders/reminder_manifest.dart';
import 'core/reminders/reminder_scheduler.dart';
import 'core/settings/app_settings.dart';
import 'core/time/platform_time_zone.dart';
import 'core/time/time_zone_service.dart';
import 'features/state/desktop_intents.dart';

/// 启动：
/// 1. 初始化时区数据库，读取本地设置（`app_settings.json`）；
/// 2. 有 `GOODDAY_API_BASE_URL`（或设置里的服务器地址）+ 已登录态时才装配远端
///    同步，否则纯本地运行；
/// 3. 确保有默认日历；
/// 4. 用同一个 `ProviderContainer` 驱动 UI 与同步引擎；
/// 5. 装配本地提醒（前台调度器 + Windows 托盘常驻 + Android 后台任务）。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ProviderContainer container = await bootstrapContainer();
  final AppSettings settings = container.read(appSettingsProvider);

  // Windows：最小尺寸、托盘、自启、全局快捷键。失败不阻塞启动。
  if (Platform.isWindows) {
    final WindowsHost host = WindowsHost.instance;
    host.onTodayRequested = () {
      container
          .read(desktopIntentProvider.notifier)
          .send(DesktopIntentKind.today);
    };
    host.onQuickAddRequested = () {
      container
          .read(desktopIntentProvider.notifier)
          .send(DesktopIntentKind.quickAdd);
    };
    await host.install(
      closeToTray: settings.closeToTray,
      launchAtStartup: settings.launchAtStartup,
    );
  }

  runApp(
    UncontrolledProviderScope(container: container, child: const GoodDayApp()),
  );

  // 提醒初始化放在首帧之后：Android 的权限对话框需要 Activity 已就绪。
  unawaited(_startReminders(container));
}

/// 装配 `ProviderContainer`（不创建 UI、不装托盘/提醒）。
///
/// 从 `main()` 抽出来是为了让 Windows 端到端测试（`integration_test/`）能用
/// 与正式启动完全相同的依赖装配，包括真实的 `flutter_secure_storage`、
/// sqlite 与 `DioSyncTransport`。
Future<ProviderContainer> bootstrapContainer({
  SettingsStore settingsStore = const FileSettingsStore(),
  TokenStore? tokenStore,
  List<Override> additionalOverrides = const <Override>[],
}) async {
  TimeZoneService.ensureInitialized();

  AppSettings settings = await settingsStore.read();

  final String timeZone = settings.timeZone.isNotEmpty
      ? settings.timeZone
      : platformDefaultTimeZone();

  // 设备 id 首次启动生成后固定不变（服务端按它区分设备）；写回设置文件，
  // 退出登录不会清除它，否则每次登录都会占用一个新的设备名额。
  String deviceId = settings.deviceId;
  if (deviceId.isEmpty) {
    deviceId = const Uuid().v7();
    settings = settings.copyWith(deviceId: deviceId);
    try {
      await settingsStore.write(settings);
    } on Object catch (error) {
      debugPrint('保存设备标识失败：$error');
    }
  }

  final TokenStore tokens = tokenStore ?? TokenStore();
  final AuthSession? session = await tokens.read();

  final ServerConfig server = ServerConfig(resolveServerBaseUrl(settings));
  final Dio dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  final AuthService auth = AuthService(
    gateway: HttpAuthGateway(),
    tokens: tokens,
    baseUrl: () => server.baseUrl,
    deviceId: deviceId,
  );

  final ProviderContainer container = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(settingsStore),
      tokenStoreProvider.overrideWithValue(tokens),
      serverConfigProvider.overrideWithValue(server),
      authServiceProvider.overrideWithValue(auth),
      syncTransportProvider.overrideWithValue(
        DioSyncTransport(
          dio: dio,
          accessToken: () async => (await tokens.read())?.accessToken,
          refreshAccessToken: auth.refresh,
          baseUrl: () => server.baseUrl,
        ),
      ),
      deviceIdProvider.overrideWithValue(deviceId),
      ...additionalOverrides,
    ],
  );

  container.read(appSettingsProvider.notifier).load(settings);
  container.read(appTimeZoneProvider.notifier).update(timeZone);
  container.read(authSessionProvider.notifier).seed(session);
  await ensureDefaultCalendar(container.read);

  // 登录/退出后立即启停同步，不需要重启应用。
  container.listen<AuthSession?>(authSessionProvider, (
    AuthSession? previous,
    AuthSession? next,
  ) {
    if (next == null) {
      if (previous != null) {
        unawaited(container.read(syncEngineProvider).stop());
      }
      return;
    }
    if (container.read(syncEnabledProvider)) {
      unawaited(container.read(syncEngineProvider).start());
    }
  }, fireImmediately: true);

  return container;
}

/// 装配本地提醒。任何一步失败都只记录日志，不影响日历主流程。
Future<void> _startReminders(ProviderContainer container) async {
  try {
    await WidgetsBinding.instance.endOfFrame;

    final LocalNotificationGateway gateway = LocalNotificationGateway();
    await gateway.initialize();

    final ReminderScheduler scheduler = ReminderScheduler(
      store: container.read(localStoreProvider),
      gateway: gateway,
      manifest: const FileReminderManifest(),
      timeZone: () => container.read(appTimeZoneProvider),
    );
    container.read(reminderSchedulerProvider.notifier).attach(scheduler);

    // 回前台时立刻补算一次（手机可能几天没打开过应用）。
    AppLifecycleListener(onResume: () => unawaited(scheduler.syncNow()));

    // 托盘把窗口调回前台时也补算一次（进程可能已休眠很久）。
    if (Platform.isWindows) {
      WindowsHost.instance.onWindowShown = () => unawaited(scheduler.syncNow());
    }

    await scheduler.start();

    if (Platform.isAndroid) {
      await _prepareAndroidReminders(scheduler);
    }
  } on Object catch (error, stack) {
    debugPrint('提醒初始化失败：$error\n$stack');
  }
}

/// Android：注册 6 小时后台重算 + 申请通知/精确闹钟权限。
Future<void> _prepareAndroidReminders(ReminderScheduler scheduler) async {
  try {
    await const AndroidBackgroundRefresh().ensureRegistered();
  } on Object catch (error) {
    debugPrint('注册后台提醒任务失败：$error');
  }

  final AndroidReminderPermissions permissions = AndroidReminderPermissions();
  final AndroidPermissionState state = await permissions.read();
  if (!state.notificationsOk) {
    await permissions.requestNotifications();
  }
  if (!state.exactAlarmsOk) {
    await permissions.requestExactAlarms();
  }
  // 授权后立刻按新状态再算一遍，把之前失败的调度补上。
  await scheduler.syncNow();
}
