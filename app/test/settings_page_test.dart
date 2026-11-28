import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/auth/account_gateway.dart';
import 'package:goodday/core/auth/auth_gateway.dart';
import 'package:goodday/core/auth/auth_service.dart';
import 'package:goodday/core/auth/devices_controller.dart';
import 'package:goodday/core/auth/token_store.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/settings/app_settings.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/features/settings/settings_page.dart';
import 'package:goodday_api/goodday_api.dart';

void main() {
  setUpAll(TimeZoneService.ensureInitialized);

  const AuthSession session = AuthSession(
    userId: 'user-1',
    deviceId: 'device-1',
    accessToken: 'access-token',
    refreshToken: 'refresh-token',
    accessExpiresAt: 0,
    refreshExpiresAt: 0,
  );

  Future<ProviderContainer> pumpSettings(
    WidgetTester tester, {
    required MemorySettingsStore store,
    TokenStore? tokens,
    AppSettings settings = AppSettings.defaults,
  }) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final TokenStore tokenStore = tokens ?? _FakeTokenStore(null);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        // 始终替换掉真实安全存储：测试环境没有平台通道。
        tokenStoreProvider.overrideWithValue(tokenStore),
        authServiceProvider.overrideWithValue(
          AuthService(
            gateway: _NoopAuthGateway(),
            tokens: tokenStore,
            baseUrl: () => '',
            deviceId: 'device-1',
          ),
        ),
        // 设置页在登录态下会挂载设备管理区并请求 `GET /v1/devices`，
        // 测试里不能走真实网络。
        accountGatewayProvider.overrideWithValue(_FakeAccountGateway()),
      ],
    );
    addTearDown(container.dispose);
    container.read(appSettingsProvider.notifier).load(settings);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('展示各分组，服务器地址与账号来自已有状态', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore();
    await pumpSettings(
      tester,
      store: store,
      tokens: _FakeTokenStore(session),
      settings: const AppSettings(serverBaseUrl: 'https://goodday.example.com'),
    );

    expect(find.text('设置'), findsOneWidget);
    for (final String section in <String>['服务器', '账号', '时间', '默认提醒', '数据']) {
      expect(find.text(section), findsOneWidget, reason: '缺少分组 $section');
    }
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller?.text,
      'https://goodday.example.com',
    );
    expect(find.text('user-1'), findsOneWidget);
    expect(find.text('device-1'), findsOneWidget);
    expect(find.text('未登录 · 纯本地模式'), findsNothing);
  });

  testWidgets('未登录时显示纯本地模式', (WidgetTester tester) async {
    await pumpSettings(
      tester,
      store: MemorySettingsStore(),
      tokens: _FakeTokenStore(null),
    );

    expect(find.text('未登录 · 纯本地模式'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '退出登录'), findsNothing);
    expect(find.widgetWithText(FilledButton, '登录 / 注册'), findsOneWidget);
  });

  testWidgets('服务器地址点「保存」后落盘并去掉首尾空格', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore();
    await pumpSettings(tester, store: store);

    await tester.enterText(
      find.byType(TextField).first,
      '  https://calendar.example.com  ',
    );
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(store.current.serverBaseUrl, 'https://calendar.example.com');
  });

  testWidgets('切换每周起始日会落盘', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore();
    await pumpSettings(tester, store: store);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('周日').last);
    await tester.pumpAndSettle();

    expect(store.current.weekStart, DateTime.sunday);
  });

  testWidgets('默认提醒是多选，选中后排序落盘', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore();
    await pumpSettings(tester, store: store);

    await tester.tap(find.text('30 分钟前'));
    await tester.pumpAndSettle();

    expect(store.current.defaultReminderMinutes, <int>[15, 30]);

    await tester.tap(find.text('15 分钟前'));
    await tester.pumpAndSettle();

    expect(store.current.defaultReminderMinutes, <int>[30]);
  });

  testWidgets('时区选择器可搜索，选择后同时更新设置与时区 provider', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore();
    final ProviderContainer container = await pumpSettings(
      tester,
      store: store,
    );

    await tester.tap(find.text('时区'));
    await tester.pumpAndSettle();
    expect(find.text('选择时区'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Shanghai',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asia/Shanghai'));
    await tester.pumpAndSettle();

    expect(store.current.timeZone, 'Asia/Shanghai');
    expect(container.read(appTimeZoneProvider), 'Asia/Shanghai');
    expect(find.text('Asia/Shanghai'), findsWidgets);
  });

  testWidgets('退出登录会清除令牌并回到纯本地模式', (WidgetTester tester) async {
    final _FakeTokenStore tokens = _FakeTokenStore(session);
    await pumpSettings(tester, store: MemorySettingsStore(), tokens: tokens);

    await tester.tap(find.widgetWithText(OutlinedButton, '退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '退出登录'));
    await tester.pumpAndSettle();

    expect(tokens.cleared, isTrue);
    expect(find.text('未登录 · 纯本地模式'), findsOneWidget);
    expect(find.text('user-1'), findsNothing);
  });

  testWidgets('Windows 下展示托盘/自启开关与快捷键说明', (WidgetTester tester) async {
    await pumpSettings(tester, store: MemorySettingsStore());

    expect(find.text('关闭按钮最小化到托盘'), findsOneWidget);
    expect(find.text('开机自启'), findsOneWidget);
    expect(find.textContaining('Ctrl + Alt + N'), findsOneWidget);
  });
}

class _FakeTokenStore extends TokenStore {
  _FakeTokenStore(this._session);

  AuthSession? _session;
  bool cleared = false;

  @override
  Future<AuthSession?> read() async => _session;

  @override
  Future<void> clear() async {
    cleared = true;
    _session = null;
  }
}

class _NoopAuthGateway implements AuthGateway {
  @override
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  }) {
    throw UnimplementedError('设置页测试不登录');
  }

  @override
  Future<AuthTokens> register({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
    String? defaultTimezone,
  }) {
    throw UnimplementedError('设置页测试不注册');
  }

  @override
  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  }) {
    throw UnimplementedError('设置页测试不刷新');
  }

  @override
  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  }) async {}
}

/// 设置页只用设备区做展示，测试里给固定数据即可。
class _FakeAccountGateway implements AccountGateway {
  @override
  Future<List<Device>> listDevices({
    required String baseUrl,
    required String accessToken,
  }) async {
    return <Device>[
      Device(
        id: 'device-1',
        name: '测试机',
        platform: DevicePlatform.windows,
        appVersion: '1.1.0',
        lastSeenAt: 1700000000000,
        createdAt: 1600000000000,
        revokedAt: null,
      ),
    ];
  }

  @override
  Future<User> getMe({
    required String baseUrl,
    required String accessToken,
  }) async {
    return User(
      id: 'user-1',
      email: 'u@example.com',
      displayName: null,
      defaultTimezone: 'Asia/Shanghai',
      createdAt: 1600000000000,
    );
  }

  @override
  Future<User> patchMe({
    required String baseUrl,
    required String accessToken,
    String? displayName,
    String? defaultTimezone,
  }) async {
    return getMe(baseUrl: baseUrl, accessToken: accessToken);
  }

  @override
  Future<void> revokeDevice({
    required String baseUrl,
    required String accessToken,
    required String deviceId,
  }) async {}
}
