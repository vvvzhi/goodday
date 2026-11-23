import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/auth/auth_gateway.dart';
import 'package:goodday/core/auth/auth_service.dart';
import 'package:goodday/core/auth/token_store.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/settings/app_settings.dart';
import 'package:goodday/features/auth/login_page.dart';
import 'package:goodday_api/goodday_api.dart';

void main() {
  const AppSettings defaults = AppSettings(
    serverBaseUrl: 'https://goodday.example.com',
    deviceId: 'device-1',
    deviceName: '测试机',
  );

  Future<({ProviderContainer container, _FakeTokenStore tokens})> pumpLogin(
    WidgetTester tester, {
    required _FakeGateway gateway,
    MemorySettingsStore? store,
    AppSettings settings = defaults,
  }) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final _FakeTokenStore tokens = _FakeTokenStore();
    final MemorySettingsStore settingsStore =
        store ?? MemorySettingsStore(settings);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(settingsStore),
        tokenStoreProvider.overrideWithValue(tokens),
        serverConfigProvider.overrideWithValue(ServerConfig('')),
        authServiceProvider.overrideWithValue(
          AuthService(
            gateway: gateway,
            tokens: tokens,
            baseUrl: () => 'https://goodday.example.com',
            deviceId: 'device-1',
            platform: () => DevicePlatform.windows,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(appSettingsProvider.notifier).load(settings);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: _Opener()),
      ),
    );
    await tester.tap(find.text('打开登录页'));
    await tester.pumpAndSettle();

    return (container: container, tokens: tokens);
  }

  testWidgets('登录成功后保存设置与会话，并采用账号默认时区', (WidgetTester tester) async {
    final MemorySettingsStore store = MemorySettingsStore(defaults);
    final _FakeGateway gateway = _FakeGateway(tokens: _authTokens());
    final ({ProviderContainer container, _FakeTokenStore tokens}) harness =
        await pumpLogin(tester, gateway: gateway, store: store);

    await tester.enterText(
      find.widgetWithText(TextFormField, '邮箱'),
      'u@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '密码'),
      'password1',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsNothing);
    expect(harness.container.read(authSessionProvider)?.userId, 'user-1');
    expect(harness.tokens.saved?.refreshToken, 'refresh-1');
    expect(store.current.serverBaseUrl, 'https://goodday.example.com');
    expect(store.current.deviceName, '测试机');
    expect(store.current.timeZone, 'Asia/Shanghai');
    expect(harness.container.read(appTimeZoneProvider), 'Asia/Shanghai');
    expect(gateway.lastDevice?.id, 'device-1');
  });

  testWidgets('密码错误时留在登录页并展示中文错误', (WidgetTester tester) async {
    final _FakeGateway gateway = _FakeGateway(tokens: _authTokens())
      ..error = _httpError(401, 'invalid_credentials');
    final ({ProviderContainer container, _FakeTokenStore tokens}) harness =
        await pumpLogin(tester, gateway: gateway);

    await tester.enterText(
      find.widgetWithText(TextFormField, '邮箱'),
      'u@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '密码'),
      'wrong-password',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('邮箱或密码不正确'), findsOneWidget);
    expect(harness.container.read(authSessionProvider), isNull);
    expect(harness.tokens.saved, isNull);
  });

  testWidgets('注册模式要求密码至少 8 位', (WidgetTester tester) async {
    final _FakeGateway gateway = _FakeGateway(tokens: _authTokens());
    await pumpLogin(tester, gateway: gateway);

    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, '邮箱'),
      'u@example.com',
    );
    await tester.enterText(find.widgetWithText(TextFormField, '密码'), '123');
    await tester.tap(find.widgetWithText(FilledButton, '注册并登录'));
    await tester.pumpAndSettle();

    expect(find.text('密码至少 8 位'), findsOneWidget);
    expect(gateway.registerCalls, 0);
    expect(gateway.loginCalls, 0);
  });

  testWidgets('服务器地址格式不合法时不发请求', (WidgetTester tester) async {
    final _FakeGateway gateway = _FakeGateway(tokens: _authTokens());
    await pumpLogin(tester, gateway: gateway);

    await tester.enterText(
      find.widgetWithText(TextFormField, '服务器地址'),
      'goodday.example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '邮箱'),
      'u@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '密码'),
      'password1',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.text('地址需以 http:// 或 https:// 开头'), findsOneWidget);
    expect(gateway.loginCalls, 0);
  });
}

class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => LoginPage.show(context),
          child: const Text('打开登录页'),
        ),
      ),
    );
  }
}

class _FakeTokenStore extends TokenStore {
  AuthSession? saved;

  @override
  Future<AuthSession?> read() async => saved;

  @override
  Future<void> save(AuthSession session) async {
    saved = session;
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

class _FakeGateway implements AuthGateway {
  _FakeGateway({required this.tokens});

  final AuthTokens tokens;
  DioException? error;

  int loginCalls = 0;
  int registerCalls = 0;
  DeviceRegistration? lastDevice;

  @override
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  }) async {
    loginCalls++;
    lastDevice = device;
    if (error != null) throw error!;
    return tokens;
  }

  @override
  Future<AuthTokens> register({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
    String? defaultTimezone,
  }) async {
    registerCalls++;
    lastDevice = device;
    return tokens;
  }

  @override
  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  }) async {
    return tokens;
  }

  @override
  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  }) async {}
}

AuthTokens _authTokens() {
  return AuthTokens(
    accessToken: 'access-1',
    refreshToken: 'refresh-1',
    accessExpiresAt: 1700000000000,
    refreshExpiresAt: 1700086400000,
    user: User(
      id: 'user-1',
      email: 'u@example.com',
      defaultTimezone: 'Asia/Shanghai',
      createdAt: 1600000000000,
    ),
    device: Device(
      id: 'device-1',
      name: '测试机',
      platform: DevicePlatform.windows,
      lastSeenAt: 1700000000000,
      createdAt: 1600000000000,
    ),
  );
}

DioException _httpError(int status, String code) {
  final RequestOptions options = RequestOptions(path: '/v1/auth/login');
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
