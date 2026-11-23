import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/auth/auth_gateway.dart';
import 'package:goodday/core/auth/auth_service.dart';
import 'package:goodday/core/auth/token_store.dart';
import 'package:goodday_api/goodday_api.dart';

void main() {
  group('AuthService', () {
    test('登录成功后保存会话并上报设备信息', () async {
      final _FakeTokenStore tokens = _FakeTokenStore();
      final _FakeGateway gateway = _FakeGateway(loginTokens: _authTokens());
      final AuthService service = _service(gateway, tokens);

      final AuthResult result = await service.login(
        baseUrl: ' https://goodday.example.com/ ',
        email: ' u@example.com ',
        password: 'password1',
        deviceName: ' 我的电脑 ',
      );

      expect(result.session.userId, 'user-1');
      expect(result.session.deviceId, 'device-1');
      expect(result.session.accessToken, 'access-1');
      expect(result.user.defaultTimezone, 'Asia/Shanghai');
      expect(tokens.saved?.refreshToken, 'refresh-1');
      expect(gateway.lastBaseUrl, 'https://goodday.example.com');
      expect(gateway.lastEmail, 'u@example.com');
      expect(gateway.lastDevice?.id, 'device-1');
      expect(gateway.lastDevice?.name, '我的电脑');
      expect(gateway.lastDevice?.platform, DevicePlatform.windows);
    });

    test('注册时带上账号默认时区', () async {
      final _FakeTokenStore tokens = _FakeTokenStore();
      final _FakeGateway gateway = _FakeGateway(registerTokens: _authTokens());

      await _service(gateway, tokens).register(
        baseUrl: 'https://goodday.example.com',
        email: 'u@example.com',
        password: 'password1',
        deviceName: '手机',
        defaultTimezone: 'Europe/Berlin',
      );

      expect(gateway.registerCalls, 1);
      expect(gateway.loginCalls, 0);
      expect(gateway.lastDefaultTimezone, 'Europe/Berlin');
    });

    test('刷新轮换令牌；并发调用只打一次网络', () async {
      final _FakeTokenStore tokens = _FakeTokenStore(_session());
      final Completer<void> gate = Completer<void>();
      final _FakeGateway gateway = _FakeGateway(
        refreshTokens: _authTokens(access: 'access-2', refresh: 'refresh-2'),
        refreshGate: gate.future,
      );
      final AuthService service = _service(gateway, tokens);

      final Future<bool> first = service.refresh();
      final Future<bool> second = service.refresh();
      gate.complete();

      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(gateway.refreshCalls, 1);
      expect(tokens.saved?.accessToken, 'access-2');
      expect(tokens.saved?.refreshToken, 'refresh-2');
      expect(gateway.lastRefreshToken, 'refresh-1');
      expect(gateway.lastDeviceId, 'device-1');
    });

    test('没有登录态或服务器地址时刷新直接失败', () async {
      final _FakeGateway gateway = _FakeGateway(refreshTokens: _authTokens());
      final AuthService noSession = _service(gateway, _FakeTokenStore());

      expect(await noSession.refresh(), isFalse);

      final AuthService noServer = AuthService(
        gateway: gateway,
        tokens: _FakeTokenStore(_session()),
        baseUrl: () => '',
        deviceId: 'device-1',
      );
      expect(await noServer.refresh(), isFalse);
      expect(gateway.refreshCalls, 0);
    });

    test('登出即使服务端失败也清除本地令牌', () async {
      final _FakeTokenStore tokens = _FakeTokenStore(_session());
      final _FakeGateway gateway = _FakeGateway()
        ..logoutError = DioException(
          requestOptions: RequestOptions(),
          type: DioExceptionType.connectionError,
        );

      await _service(gateway, tokens).logout();

      expect(gateway.logoutCalls, 1);
      expect(tokens.cleared, isTrue);
      expect(await tokens.read(), isNull);
    });

    test('登录失败抛出可展示的中文错误', () async {
      final _FakeGateway gateway = _FakeGateway()
        ..loginError = _httpError(401, 'invalid_credentials');

      await expectLater(
        _service(gateway, _FakeTokenStore()).login(
          baseUrl: 'https://goodday.example.com',
          email: 'u@example.com',
          password: 'wrong-password',
          deviceName: 'PC',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (AuthFailure error) => error.message,
            'message',
            '邮箱或密码不正确',
          ),
        ),
      );
    });

    test('空服务器地址在发请求前就报错', () async {
      final _FakeGateway gateway = _FakeGateway();

      await expectLater(
        _service(gateway, _FakeTokenStore()).login(
          baseUrl: '   ',
          email: 'u@example.com',
          password: 'password1',
          deviceName: 'PC',
        ),
        throwsA(isA<AuthFailure>()),
      );
      expect(gateway.loginCalls, 0);
    });
  });

  group('describeDioAuthError', () {
    test('按服务端错误码翻译', () {
      expect(
        describeDioAuthError(_httpError(401, 'invalid_credentials')),
        '邮箱或密码不正确',
      );
      expect(
        describeDioAuthError(_httpError(409, 'email_taken')),
        '该邮箱已注册，请直接登录',
      );
      expect(
        describeDioAuthError(_httpError(429, 'rate_limited')),
        '尝试次数过多，请稍后再试',
      );
      expect(
        describeDioAuthError(_httpError(401, 'token_revoked')),
        '登录已过期，请重新登录',
      );
    });

    test('无响应时区分网络与超时', () {
      expect(
        describeDioAuthError(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.connectionError,
          ),
        ),
        contains('无法连接服务器'),
      );
      expect(
        describeDioAuthError(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.connectionTimeout,
          ),
        ),
        contains('超时'),
      );
    });

    test('5xx 与未知状态码有兜底文案', () {
      expect(
        describeDioAuthError(_httpError(503, 'internal')),
        '服务器暂时不可用，请稍后再试',
      );
      expect(describeDioAuthError(_statusOnlyError(418)), '请求失败（HTTP 418）');
    });
  });
}

AuthService _service(AuthGateway gateway, TokenStore tokens) {
  return AuthService(
    gateway: gateway,
    tokens: tokens,
    baseUrl: () => 'https://goodday.example.com',
    deviceId: 'device-1',
    platform: () => DevicePlatform.windows,
  );
}

AuthTokens _authTokens({
  String access = 'access-1',
  String refresh = 'refresh-1',
}) {
  return AuthTokens(
    accessToken: access,
    refreshToken: refresh,
    accessExpiresAt: 1700000000000,
    refreshExpiresAt: 1700000000000 + 86400000,
    user: User(
      id: 'user-1',
      email: 'u@example.com',
      defaultTimezone: 'Asia/Shanghai',
      createdAt: 1600000000000,
    ),
    device: Device(
      id: 'device-1',
      name: 'PC',
      platform: DevicePlatform.windows,
      lastSeenAt: 1700000000000,
      createdAt: 1600000000000,
    ),
  );
}

AuthSession _session() {
  return const AuthSession(
    userId: 'user-1',
    deviceId: 'device-1',
    accessToken: 'access-1',
    refreshToken: 'refresh-1',
    accessExpiresAt: 1700000000000,
    refreshExpiresAt: 1700086400000,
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

DioException _statusOnlyError(int status) {
  final RequestOptions options = RequestOptions(path: '/v1/auth/login');
  return DioException(
    requestOptions: options,
    response: Response<dynamic>(requestOptions: options, statusCode: status),
    type: DioExceptionType.badResponse,
  );
}

class _FakeTokenStore extends TokenStore {
  _FakeTokenStore([this.saved]);

  AuthSession? saved;
  bool cleared = false;

  @override
  Future<AuthSession?> read() async => saved;

  @override
  Future<void> save(AuthSession session) async {
    saved = session;
  }

  @override
  Future<void> clear() async {
    cleared = true;
    saved = null;
  }
}

class _FakeGateway implements AuthGateway {
  _FakeGateway({
    this.loginTokens,
    this.registerTokens,
    this.refreshTokens,
    this.refreshGate,
  });

  final AuthTokens? loginTokens;
  final AuthTokens? registerTokens;
  final AuthTokens? refreshTokens;
  final Future<void>? refreshGate;

  DioException? loginError;
  DioException? logoutError;

  int loginCalls = 0;
  int registerCalls = 0;
  int refreshCalls = 0;
  int logoutCalls = 0;

  String? lastBaseUrl;
  String? lastEmail;
  String? lastDefaultTimezone;
  String? lastRefreshToken;
  String? lastDeviceId;
  DeviceRegistration? lastDevice;

  @override
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  }) async {
    loginCalls++;
    lastBaseUrl = baseUrl;
    lastEmail = email;
    lastDevice = device;
    if (loginError != null) throw loginError!;
    return loginTokens!;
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
    lastBaseUrl = baseUrl;
    lastEmail = email;
    lastDevice = device;
    lastDefaultTimezone = defaultTimezone;
    return registerTokens!;
  }

  @override
  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  }) async {
    refreshCalls++;
    lastBaseUrl = baseUrl;
    lastRefreshToken = refreshToken;
    lastDeviceId = deviceId;
    if (refreshGate != null) await refreshGate;
    return refreshTokens!;
  }

  @override
  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  }) async {
    logoutCalls++;
    if (logoutError != null) throw logoutError!;
  }
}
