import 'package:dio/dio.dart';
import 'package:goodday_api/goodday_api.dart';

/// 认证相关的网络边界（登录 / 注册 / 刷新 / 登出）。
///
/// 抽成接口是为了让 `AuthService` 与登录页的测试不依赖真实 HTTP；
/// 生产实现见 [HttpAuthGateway]，直接使用 `openapi.yaml` 生成的 `AuthApi`。
abstract interface class AuthGateway {
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  });

  Future<AuthTokens> register({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
    String? defaultTimezone,
  });

  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  });

  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  });
}

/// 用生成的 `AuthApi` 发请求；`baseUrl` 由调用方按当前设置传入。
class HttpAuthGateway implements AuthGateway {
  HttpAuthGateway({Dio Function(String baseUrl)? dioFactory})
    : _dioFactory = dioFactory ?? _defaultDio;

  final Dio Function(String baseUrl) _dioFactory;

  static Dio _defaultDio(String baseUrl) {
    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
  }

  @override
  Future<AuthTokens> login({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
  }) async {
    final Response<AuthTokens> response = await AuthApi(_dioFactory(baseUrl))
        .login(
          loginRequest: LoginRequest(
            email: email,
            password: password,
            device: device,
          ),
        );
    return _requireTokens(response.data);
  }

  @override
  Future<AuthTokens> register({
    required String baseUrl,
    required String email,
    required String password,
    required DeviceRegistration device,
    String? defaultTimezone,
  }) async {
    final Response<AuthTokens> response = await AuthApi(_dioFactory(baseUrl))
        .register(
          registerRequest: RegisterRequest(
            email: email,
            password: password,
            device: device,
            defaultTimezone: defaultTimezone,
          ),
        );
    return _requireTokens(response.data);
  }

  @override
  Future<AuthTokens> refresh({
    required String baseUrl,
    required String refreshToken,
    String? deviceId,
  }) async {
    final Response<AuthTokens> response = await AuthApi(_dioFactory(baseUrl))
        .refreshToken(
          refreshRequest: RefreshRequest(
            refreshToken: refreshToken,
            deviceId: deviceId,
          ),
        );
    return _requireTokens(response.data);
  }

  @override
  Future<void> logout({
    required String baseUrl,
    required String accessToken,
    required String refreshToken,
  }) async {
    await AuthApi(_dioFactory(baseUrl)).logout(
      logoutRequest: LogoutRequest(refreshToken: refreshToken),
      headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
    );
  }

  static AuthTokens _requireTokens(AuthTokens? tokens) {
    if (tokens == null) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.badResponse,
        message: '认证响应缺少令牌',
      );
    }
    return tokens;
  }
}
