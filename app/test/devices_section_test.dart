import 'package:dio/dio.dart';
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
import 'package:goodday/features/settings/devices_section.dart';
import 'package:goodday_api/goodday_api.dart';

void main() {
  setUpAll(TimeZoneService.ensureInitialized);

  const AuthSession session = AuthSession(
    userId: 'user-1',
    deviceId: 'device-self',
    accessToken: 'access-token',
    refreshToken: 'refresh-token',
    accessExpiresAt: 0,
    refreshExpiresAt: 0,
  );

  Device device({
    required String id,
    required String name,
    DevicePlatform platform = DevicePlatform.windows,
    String? appVersion,
    int lastSeenAt = 1700000000000,
    int? revokedAt,
  }) {
    return Device(
      id: id,
      name: name,
      platform: platform,
      appVersion: appVersion,
      lastSeenAt: lastSeenAt,
      createdAt: 1600000000000,
      revokedAt: revokedAt,
    );
  }

  Future<ProviderContainer> pumpSection(
    WidgetTester tester, {
    required _FakeAccountGateway gateway,
    AuthSession? authSession = session,
    TokenStore? tokenStore,
    AuthService? authService,
  }) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final ProviderContainer container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(MemorySettingsStore()),
        tokenStoreProvider.overrideWithValue(
          tokenStore ?? _FakeTokenStore(authSession),
        ),
        serverConfigProvider.overrideWithValue(
          ServerConfig('https://goodday.example.com'),
        ),
        accountGatewayProvider.overrideWithValue(gateway),
        // 只有 401 自愈测试需要；其余用例不触发刷新，留空即可。
        if (authService != null)
          authServiceProvider.overrideWithValue(authService),
      ],
    );
    addTearDown(container.dispose);
    if (authSession != null) {
      container.read(authSessionProvider.notifier).seed(authSession);
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: DevicesSection())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('列出设备，标出「这台设备」且不能自我移除', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[
        device(id: 'device-self', name: '办公电脑'),
        device(
          id: 'device-phone',
          name: '我的手机',
          platform: DevicePlatform.android,
          appVersion: '1.2.0',
        ),
      ],
    );
    await pumpSection(tester, gateway: gateway);

    expect(find.text('已登录的设备'), findsOneWidget);
    expect(find.textContaining('办公电脑'), findsOneWidget);
    expect(find.textContaining('这台设备'), findsOneWidget);
    expect(find.textContaining('我的手机'), findsOneWidget);
    // 只有非本机那台有「移除」。
    expect(find.widgetWithText(TextButton, '移除'), findsOneWidget);
    // 本机那台显示锁图标。
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.byIcon(Icons.desktop_windows_outlined), findsOneWidget);
    expect(find.byIcon(Icons.smartphone), findsOneWidget);
    expect(find.textContaining('v1.2.0'), findsOneWidget);
  });

  testWidgets('移除设备：确认后调 DELETE 并刷新列表', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[
        device(id: 'device-self', name: '办公电脑'),
        device(id: 'device-phone', name: '我的手机'),
      ],
    );
    final ProviderContainer container = await pumpSection(
      tester,
      gateway: gateway,
    );

    await tester.tap(find.widgetWithText(TextButton, '移除'));
    await tester.pumpAndSettle();
    expect(find.text('移除设备'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '移除'));
    await tester.pumpAndSettle();

    expect(gateway.revokedIds, <String>['device-phone']);
    expect(find.text('已移除「我的手机」'), findsOneWidget);
    // 列表重新拉过，被踢的设备已消失。
    final DevicesState state = container.read(devicesProvider);
    expect(state.devices.map((DeviceSummary d) => d.id), <String>[
      'device-self',
    ]);
    expect(gateway.listCalls, 2, reason: '移除后要重拉一次');
  });

  testWidgets('移除设备：取消时什么都不做', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[
        device(id: 'device-self', name: '办公电脑'),
        device(id: 'device-phone', name: '我的手机'),
      ],
    );
    await pumpSection(tester, gateway: gateway);

    await tester.tap(find.widgetWithText(TextButton, '移除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();

    expect(gateway.revokedIds, isEmpty);
    expect(find.textContaining('我的手机'), findsOneWidget);
  });

  testWidgets('接口失败时显示中文错误，列表保持原样', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[device(id: 'device-self', name: '办公电脑')],
    )..listError = _httpError(401, 'token_expired');
    final ProviderContainer container = await pumpSection(
      tester,
      gateway: gateway,
    );

    expect(find.text('登录已过期，请重新登录后再试'), findsOneWidget);
    expect(container.read(devicesProvider).devices, isEmpty);
  });

  testWidgets('移除失败时 snapshot 提示原因，设备仍在列表里', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[
        device(id: 'device-self', name: '办公电脑'),
        device(id: 'device-phone', name: '我的手机'),
      ],
    )..revokeError = _httpError(404, 'device_not_found');
    await pumpSection(tester, gateway: gateway);

    await tester.tap(find.widgetWithText(TextButton, '移除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '移除'));
    await tester.pumpAndSettle();

    expect(find.text('该设备已不在列表里（可能已在别处移除）'), findsWidgets);
    expect(find.textContaining('我的手机'), findsOneWidget);
  });

  testWidgets('改显示名称：保存后更新账号资料区', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[device(id: 'device-self', name: '办公电脑')],
    );
    final ProviderContainer container = await pumpSection(
      tester,
      gateway: gateway,
    );
    expect(find.text('u@example.com'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '改显示名称'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '显示名称'), '小明');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(gateway.patchedDisplayNames, <String?>['小明']);
    expect(container.read(devicesProvider).profile?.displayName, '小明');
  });

  testWidgets('未登录时不发请求，也不显示设备区内容', (WidgetTester tester) async {
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[device(id: 'device-self', name: '办公电脑')],
    );
    await pumpSection(tester, gateway: gateway, authSession: null);

    expect(gateway.listCalls, 0);
    expect(find.text('已登录的设备'), findsOneWidget);
    expect(find.text('还没有拿到设备列表'), findsOneWidget);
  });

  testWidgets('access token 过期：自动刷新一次并用新令牌重试', (WidgetTester tester) async {
    final _MutableTokenStore tokens = _MutableTokenStore(session);
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[device(id: 'device-self', name: '办公电脑')],
    )..rejectAccessTokens = <String>{'access-token'};
    final ProviderContainer container = await pumpSection(
      tester,
      gateway: gateway,
      tokenStore: tokens,
      authService: AuthService(
        gateway: _RefreshOnlyAuthGateway(tokens, newAccessToken: 'token-2'),
        tokens: tokens,
        baseUrl: () => 'https://goodday.example.com',
        deviceId: 'device-self',
        platform: () => DevicePlatform.windows,
      ),
    );

    // 第一次 401 → 刷新 → 用新令牌重试成功（第二次 listDevices + getMe）。
    expect(gateway.seenAccessTokens, <String>[
      'access-token',
      'token-2',
      'token-2',
    ]);
    expect(gateway.listCalls, 2);
    final DevicesState state = container.read(devicesProvider);
    expect(state.error, isNull);
    expect(state.devices, hasLength(1));
  });

  testWidgets('刷新也失败时展示「登录已过期」', (WidgetTester tester) async {
    final _MutableTokenStore tokens = _MutableTokenStore(session);
    final _FakeAccountGateway gateway = _FakeAccountGateway(
      devices: <Device>[device(id: 'device-self', name: '办公电脑')],
    )..rejectAccessTokens = <String>{'access-token'};
    final ProviderContainer container = await pumpSection(
      tester,
      gateway: gateway,
      tokenStore: tokens,
      authService: AuthService(
        gateway: _RefreshOnlyAuthGateway(
          tokens,
          error: _httpError(401, 'token_revoked'),
        ),
        tokens: tokens,
        baseUrl: () => 'https://goodday.example.com',
        deviceId: 'device-self',
        platform: () => DevicePlatform.windows,
      ),
    );

    expect(find.text('登录已过期，请重新登录后再试'), findsOneWidget);
    expect(container.read(devicesProvider).devices, isEmpty);
  });
}

class _FakeTokenStore extends TokenStore {
  _FakeTokenStore(this._session);

  final AuthSession? _session;

  @override
  Future<AuthSession?> read() async => _session;
}

class _FakeAccountGateway implements AccountGateway {
  _FakeAccountGateway({required List<Device> devices})
    : _devices = <Device>[...devices];

  List<Device> _devices;
  String _displayName = '';
  DioException? listError;
  DioException? revokeError;

  /// 这些 access token 一律回 401（模拟 access token 过期）。
  Set<String> rejectAccessTokens = <String>{};

  int listCalls = 0;
  final List<String> seenAccessTokens = <String>[];
  final List<String> revokedIds = <String>[];
  final List<String?> patchedDisplayNames = <String?>[];

  void _checkToken(String accessToken) {
    seenAccessTokens.add(accessToken);
    if (rejectAccessTokens.contains(accessToken)) {
      throw _httpError(401, 'token_expired');
    }
  }

  @override
  Future<List<Device>> listDevices({
    required String baseUrl,
    required String accessToken,
  }) async {
    listCalls++;
    _checkToken(accessToken);
    if (listError != null) throw listError!;
    return _devices;
  }

  @override
  Future<User> getMe({
    required String baseUrl,
    required String accessToken,
  }) async {
    _checkToken(accessToken);
    if (listError != null) throw listError!;
    return User(
      id: 'user-1',
      email: 'u@example.com',
      displayName: _displayName.isEmpty ? null : _displayName,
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
    _checkToken(accessToken);
    patchedDisplayNames.add(displayName);
    _displayName = displayName ?? '';
    return User(
      id: 'user-1',
      email: 'u@example.com',
      displayName: _displayName.isEmpty ? null : _displayName,
      defaultTimezone: defaultTimezone ?? 'Asia/Shanghai',
      createdAt: 1600000000000,
    );
  }

  @override
  Future<void> revokeDevice({
    required String baseUrl,
    required String accessToken,
    required String deviceId,
  }) async {
    _checkToken(accessToken);
    if (revokeError != null) throw revokeError!;
    revokedIds.add(deviceId);
    _devices = _devices
        .where((Device device) => device.id != deviceId)
        .toList(growable: false);
  }
}

/// 可整体替换会话的令牌存储（刷新后 access token 会变）。
class _MutableTokenStore extends TokenStore {
  _MutableTokenStore(this.session);

  AuthSession session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> save(AuthSession value) async {
    session = value;
  }

  @override
  Future<void> clear() async {}
}

/// 只实现 `refresh()`：设备区测试不登录，只要 401 自愈这条路。
class _RefreshOnlyAuthGateway implements AuthGateway {
  _RefreshOnlyAuthGateway(this._tokens, {this.newAccessToken, this.error});

  final _MutableTokenStore _tokens;
  final String? newAccessToken;
  final DioException? error;

  @override
  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  }) async {
    if (error != null) throw error!;
    final AuthSession previous = _tokens.session;
    _tokens.session = AuthSession(
      userId: previous.userId,
      deviceId: previous.deviceId,
      accessToken: newAccessToken ?? previous.accessToken,
      refreshToken: 'refresh-2',
      accessExpiresAt: previous.accessExpiresAt,
      refreshExpiresAt: previous.refreshExpiresAt,
    );
    return AuthTokens(
      user: User(
        id: previous.userId,
        email: 'u@example.com',
        displayName: null,
        defaultTimezone: 'Asia/Shanghai',
        createdAt: 1600000000000,
      ),
      device: Device(
        id: previous.deviceId,
        name: '测试机',
        platform: DevicePlatform.windows,
        appVersion: null,
        lastSeenAt: 1700000000000,
        createdAt: 1600000000000,
        revokedAt: null,
      ),
      accessToken: _tokens.session.accessToken,
      refreshToken: 'refresh-2',
      accessExpiresAt: previous.accessExpiresAt,
      refreshExpiresAt: previous.refreshExpiresAt,
    );
  }

  @override
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AuthTokens> register({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
    String? defaultTimezone,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  }) {
    throw UnimplementedError();
  }
}

DioException _httpError(int status, String code) {
  final RequestOptions options = RequestOptions(path: '/v1/devices');
  return DioException(
    requestOptions: options,
    response: Response<dynamic>(
      requestOptions: options,
      statusCode: status,
      data: <String, Object?>{'code': code, 'message': code},
    ),
    type: DioExceptionType.badResponse,
  );
}
