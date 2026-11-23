import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/app.dart';
import 'package:goodday/core/auth/token_store.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/settings/app_settings.dart';
import 'package:goodday/core/sync/sync_status.dart';
import 'package:goodday/main.dart' as bootstrap;
import 'package:integration_test/integration_test.dart';
import 'package:uuid/uuid.dart';

/// Windows 桌面端到端测试：真实 `flutter_secure_storage`（DPAPI）+ 真实
/// sqlite + 真实 `DioSyncTransport` → 本地 `wrangler dev` 的 Worker。
///
/// 前置（在 `backend/`）：
///   npx wrangler dev --port 8787 --ip 127.0.0.1
///
/// 运行（在 `app/`）：
///   flutter test integration_test -d windows
///
/// 覆盖：登录页注册 → 会话落盘 → 同步引擎启动 → 本地事件 push 到服务端 →
/// 设置页退出登录（含服务端拉黑 refreshToken）→ 重新登录复用同一设备名额。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const String baseUrl = 'http://127.0.0.1:8787';
  const String password = 'e2e-password-1';

  // 每次跑用新的设备 id：服务端按 (user, device) 记账，设备 id 被别的账号占用会
  // 直接 409 `device_id_taken`。同一个测试内保持固定，才能验证「重新登录复用名额」。
  final String deviceId = const Uuid().v7();
  final String email =
      'e2e-${DateTime.now().millisecondsSinceEpoch}@example.com';
  final String title = 'E2E 事件 ${DateTime.now().microsecondsSinceEpoch}';

  late ProviderContainer container;
  final TokenStore tokens = TokenStore();

  setUpAll(() async {
    // 上一轮失败可能留下令牌：登录态和设置都要从干净状态开始。
    await tokens.clear();
  });

  tearDownAll(() async {
    await tokens.clear();
    container.dispose();
  });

  testWidgets('登录注册 → 同步 → 退出 → 重新登录', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MemorySettingsStore settingsStore = MemorySettingsStore(
      AppSettings(serverBaseUrl: baseUrl, deviceId: deviceId),
    );

    container = await bootstrap.bootstrapContainer(
      settingsStore: settingsStore,
      tokenStore: tokens,
      // 端到端用内存库，避免污染本机真实数据目录（sqlite 仍是同一个原生实现）。
      additionalOverrides: <Override>[
        appDatabaseProvider.overrideWith((Ref ref) {
          final AppDatabase db = AppDatabase.memory();
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GoodDayApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 未登录：顶部状态条是「本地模式」。
    expect(find.textContaining('本地模式'), findsOneWidget);

    // ---------------------------------------------------------------- 注册登录
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    expect(find.text('未登录 · 纯本地模式'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '登录 / 注册'));
    await tester.pumpAndSettle();
    expect(find.text('登录已有账号'), findsOneWidget);

    // 服务器地址来自设置，已被预填（设置页在下面一层也有一份同样的值）。
    expect(find.text(baseUrl), findsWidgets);

    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, '邮箱'), email);
    await tester.enterText(find.widgetWithText(TextFormField, '密码'), password);
    await tester.tap(find.widgetWithText(FilledButton, '注册并登录'));

    // 注册要跑 PBKDF2（Worker 上 310k 轮），给它足够时间。
    await _pumpUntilFound(
      tester,
      find.text('退出登录'),
      const Duration(seconds: 30),
    );

    final AuthSession? session = container.read(authSessionProvider);
    expect(session, isNotNull, reason: '注册成功后应写入登录态');
    expect(session!.userId, isNotEmpty);
    expect(session.deviceId, deviceId, reason: '应复用本机持久化的设备 id');
    expect(container.read(syncEnabledProvider), isTrue);
    expect(settingsStore.current.serverBaseUrl, baseUrl);

    // 令牌确实进了系统安全存储（Windows DPAPI）。
    expect((await tokens.read())?.refreshToken, session.refreshToken);

    // 回到主界面：状态条不再是本地模式。
    // 不用 `tester.pageBack()`：它按英文 "Back" 提示找按钮，中文 locale 下是「返回」。
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('本地模式'), findsNothing);

    // ------------------------------------------------------------------ 同步
    final String calendarId =
        (await container.read(localStoreProvider).calendars()).first.id;
    final int start = DateTime.now().millisecondsSinceEpoch;
    await container
        .read(eventRepositoryProvider)
        .create(
          calendarId: calendarId,
          title: title,
          startUtc: start,
          endUtc: start + 30 * 60 * 1000,
          timezone: 'Asia/Shanghai',
        );

    await _syncUntilDone(container);

    // 服务端确实收到了这条事件（直接查 Worker，不经过客户端）。
    final List<String> remoteTitles = await _remoteEventTitles(
      baseUrl: baseUrl,
      accessToken: session.accessToken,
    );
    expect(remoteTitles, contains(title));

    // -------------------------------------------------------------- 退出登录
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '退出登录'));

    await _pumpUntilFound(
      tester,
      find.text('未登录 · 纯本地模式'),
      const Duration(seconds: 20),
    );

    expect(container.read(authSessionProvider), isNull);
    expect(await tokens.read(), isNull);
    expect(find.textContaining('本地模式'), findsWidgets);

    // 服务端已拉黑旧 refreshToken。
    final Response<dynamic> refresh = await Dio().post<dynamic>(
      '$baseUrl/v1/auth/refresh',
      data: <String, Object?>{
        'refreshToken': session.refreshToken,
        'deviceId': deviceId,
      },
      options: Options(validateStatus: (int? status) => true),
    );
    expect(refresh.statusCode, 401);
    expect((refresh.data as Map<String, Object?>)['code'], 'token_revoked');

    // ---------------------------------------------------------- 重新登录
    await tester.tap(find.widgetWithText(FilledButton, '登录 / 注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, '邮箱'), email);
    await tester.enterText(find.widgetWithText(TextFormField, '密码'), password);
    await tester.tap(find.widgetWithText(FilledButton, '登录'));

    await _pumpUntilFound(
      tester,
      find.text('退出登录'),
      const Duration(seconds: 30),
    );

    final AuthSession? again = container.read(authSessionProvider);
    expect(again?.userId, session.userId, reason: '同一账号应返回同一个 userId');
    expect(again?.deviceId, deviceId, reason: '不应新增设备名额');

    // 同一账号只占 1 台设备。
    final Response<dynamic> devices = await Dio().get<dynamic>(
      '$baseUrl/v1/devices',
      options: Options(
        headers: <String, Object?>{
          'Authorization': 'Bearer ${again!.accessToken}',
        },
      ),
    );
    final List<Object?> list =
        (devices.data as Map<String, Object?>)['devices']! as List<Object?>;
    expect(list, hasLength(1));

    // 重新登录后同步恢复。
    await _syncUntilDone(container);
  });
}

/// 反复 pump 直到 [finder] 命中；集成测试里网络/平台通道是真实异步。
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder,
  Duration timeout,
) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('等待超时：$finder');
}

/// 触发一次同步并等到 `Synced`（失败直接把状态打出来，便于定位）。
Future<void> _syncUntilDone(ProviderContainer container) async {
  final Completer<void> done = Completer<void>();
  final StreamSubscription<SyncStatus> sub = container
      .read(syncEngineProvider)
      .statusStream
      .listen((SyncStatus status) {
        switch (status) {
          case SyncStatusSynced():
            if (!done.isCompleted) done.complete();
          case SyncStatusError(:final String message):
            if (!done.isCompleted) {
              done.completeError(StateError('同步失败：$message'));
            }
          case SyncStatusOffline():
          case SyncStatusSyncing():
            break;
        }
      });
  unawaited(container.read(syncEngineProvider).syncNow());
  try {
    await done.future.timeout(const Duration(seconds: 30));
  } finally {
    await sub.cancel();
  }
}

/// 用裸 HTTP 读服务端当前所有事件标题，验证 push 真的落库。
Future<List<String>> _remoteEventTitles({
  required String baseUrl,
  required String accessToken,
}) async {
  final Response<dynamic> response = await Dio().get<dynamic>(
    '$baseUrl/v1/sync',
    queryParameters: <String, Object?>{'since': 0, 'limit': 200},
    options: Options(
      headers: <String, Object?>{'Authorization': 'Bearer $accessToken'},
    ),
  );
  final List<Object?> changes =
      (response.data as Map<String, Object?>)['changes']! as List<Object?>;
  return <String>[
    for (final Object? change in changes)
      if (change is Map<String, Object?> &&
          change['entity'] == 'event' &&
          change['data'] is Map<String, Object?>)
        '${(change['data']! as Map<String, Object?>)['title']}',
  ];
}
