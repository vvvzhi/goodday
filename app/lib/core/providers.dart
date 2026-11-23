import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/calendar/calendar_expander.dart';
import '../core/auth/auth_service.dart';
import '../core/auth/token_store.dart';
import '../core/db/connection.dart';
import '../core/db/database.dart';
import '../core/db/local_store.dart';
import '../core/reminders/reminder_scheduler.dart';
import '../core/repositories/calendar_repository.dart';
import '../core/repositories/event_repository.dart';
import '../core/settings/app_settings.dart';
import '../core/sync/connectivity_monitor.dart';
import '../core/sync/sync_engine.dart';
import '../core/sync/sync_status.dart';
import '../core/sync/sync_transport.dart';
import '../core/time/time_formatter.dart';
import '../core/time/time_zone_service.dart';
import '../domain/domain.dart';

/// ------------------------------------------------------------------ 基础设施

final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((
  Ref ref,
) {
  final AppDatabase database = AppDatabase(openAppConnection());
  ref.onDispose(database.close);
  return database;
});

final Provider<LocalStore> localStoreProvider = Provider<LocalStore>((Ref ref) {
  return LocalStore(
    ref.watch(appDatabaseProvider),
    expander: const CalendarExpander(),
  );
});

/// 由 `main()` 用真实实现覆盖（依赖生成的客户端与登录态）。
final Provider<SyncTransport> syncTransportProvider = Provider<SyncTransport>(
  (Ref ref) =>
      throw UnimplementedError('syncTransportProvider 需要在 ProviderScope 覆盖'),
);

/// 客户端生成并持久化的设备 id（uuidv7）。
final Provider<String> deviceIdProvider = Provider<String>(
  (Ref ref) =>
      throw UnimplementedError('deviceIdProvider 需要在 ProviderScope 覆盖'),
);

/// 当前进程使用的后端地址。
///
/// `main()` 覆盖成固定实例。登录页成功后修改 [baseUrl]，同步引擎下一次请求
/// 立即使用新地址，不需要重启；设置页手工改地址仍提示重启，避免用旧令牌
/// 请求另一台服务器。
class ServerConfig {
  ServerConfig(this.baseUrl);

  String baseUrl;
}

final Provider<ServerConfig> serverConfigProvider = Provider<ServerConfig>(
  (Ref ref) => ServerConfig(normalizeBaseUrl(envApiBaseUrl)),
);

/// 登录 / 注册 / 刷新 / 登出。`main()` 用真实实现覆盖（依赖 Dio 与设备 id）。
final Provider<AuthService> authServiceProvider = Provider<AuthService>(
  (Ref ref) =>
      throw UnimplementedError('authServiceProvider 需要在 ProviderScope 覆盖'),
);

/// 本进程内的登录态。`main()` 启动时用安全存储里的会话 seed；
/// 登录页 / 设置页在登录、退出后更新它，同步引擎据此启停。
class AuthSessionController extends Notifier<AuthSession?> {
  @override
  AuthSession? build() => null;

  void seed(AuthSession? session) => state = session;

  void setSession(AuthSession session) => state = session;

  void clear() => state = null;
}

final NotifierProvider<AuthSessionController, AuthSession?>
authSessionProvider = NotifierProvider<AuthSessionController, AuthSession?>(
  AuthSessionController.new,
);

/// 是否启用远端同步。
///
/// 需要同时满足「有登录态」与「配置了服务器地址」；未登录时 UI 只读写本地库，
/// 不创建 [SyncEngine]，因此不需要覆盖 `syncTransportProvider` / `deviceIdProvider`。
final Provider<bool> syncEnabledProvider = Provider<bool>((Ref ref) {
  if (ref.watch(authSessionProvider) == null) return false;
  return resolveServerBaseUrl(ref.watch(appSettingsProvider)).isNotEmpty;
});

final Provider<ConnectivityMonitor> connectivityMonitorProvider =
    Provider<ConnectivityMonitor>((Ref ref) => ConnectivityPlusMonitor());

final Provider<SyncEngine> syncEngineProvider = Provider<SyncEngine>((Ref ref) {
  final SyncEngine engine = SyncEngine(
    transport: ref.watch(syncTransportProvider),
    store: ref.watch(localStoreProvider),
    connectivity: ref.watch(connectivityMonitorProvider),
    deviceId: ref.watch(deviceIdProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

/// UI 顶部同步状态条：offline / syncing / synced / error(message)。
final StreamProvider<SyncStatus> syncStatusProvider =
    StreamProvider<SyncStatus>((Ref ref) {
      if (!ref.watch(syncEnabledProvider)) {
        return Stream<SyncStatus>.value(const SyncStatusOffline());
      }
      return ref.watch(syncEngineProvider).statusStream;
    });

/// -------------------------------------------------------------------- 时区

/// 用户在设置页选择的 IANA 时区；默认 UTC，启动时用账号 `defaultTimezone` 覆盖。
class AppTimeZone extends Notifier<String> {
  @override
  String build() => TimeZoneService.utc;

  void update(String ianaName) => state = ianaName;
}

final NotifierProvider<AppTimeZone, String> appTimeZoneProvider =
    NotifierProvider<AppTimeZone, String>(AppTimeZone.new);

final Provider<TimeFormatter> timeFormatterProvider = Provider<TimeFormatter>((
  Ref ref,
) {
  return TimeFormatter(timeZone: ref.watch(appTimeZoneProvider));
});

/// ------------------------------------------------------------------ 仓储门面

/// 本机登录态（`refreshToken` 走 `flutter_secure_storage`）。
///
/// 用 provider 包一层，设置页在组件测试里可以换成假的存储，
/// 避免测试环境触发平台通道。
final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>(
  (Ref ref) => TokenStore(),
);

final Provider<CalendarRepository> calendarRepositoryProvider =
    Provider<CalendarRepository>(
      (Ref ref) => CalendarRepository(ref.watch(localStoreProvider)),
    );

final Provider<TagRepository> tagRepositoryProvider = Provider<TagRepository>(
  (Ref ref) => TagRepository(ref.watch(localStoreProvider)),
);

final Provider<EventRepository> eventRepositoryProvider =
    Provider<EventRepository>(
      (Ref ref) => EventRepository(ref.watch(localStoreProvider)),
    );

final StreamProvider<List<Calendar>> calendarsProvider =
    StreamProvider<List<Calendar>>(
      (Ref ref) => ref.watch(calendarRepositoryProvider).watchAll(),
    );

final StreamProvider<List<Tag>> tagsProvider = StreamProvider<List<Tag>>(
  (Ref ref) => ref.watch(tagRepositoryProvider).watchAll(),
);

/// ---------------------------------------------------------------- 本地提醒

/// 提醒调度器的持有者。
///
/// 默认 `null`：调度器依赖 `flutter_local_notifications` / WorkManager 等
/// 平台通道，只有在 `main()` 里才装配（见 `_startReminders`）。这样组件
/// 测试即使打开诊断面板也不会触发 `MissingPluginException`。
class ReminderSchedulerHolder extends Notifier<ReminderScheduler?> {
  @override
  ReminderScheduler? build() => null;

  void attach(ReminderScheduler scheduler) => state = scheduler;
}

final NotifierProvider<ReminderSchedulerHolder, ReminderScheduler?>
reminderSchedulerProvider =
    NotifierProvider<ReminderSchedulerHolder, ReminderScheduler?>(
      ReminderSchedulerHolder.new,
    );
