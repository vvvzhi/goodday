import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:goodday_api/goodday_api.dart';

import '../settings/app_settings.dart';
import 'auth_gateway.dart';
import 'token_store.dart';

/// 认证失败：`message` 可直接展示给用户。
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 登录 / 注册成功后的结果（会话用于本地持久化，`user` 用于取账号默认时区）。
class AuthResult {
  const AuthResult({required this.session, required this.user});

  final AuthSession session;
  final User user;
}

/// 登录、注册、刷新与登出。
///
/// 只依赖 [AuthGateway] 与 [TokenStore]，因此可以在测试里完全离线运行。
class AuthService {
  AuthService({
    required AuthGateway gateway,
    required TokenStore tokens,
    required String Function() baseUrl,
    required String deviceId,
    DevicePlatform Function()? platform,
  }) : _gateway = gateway,
       _tokens = tokens,
       _baseUrl = baseUrl,
       _deviceId = deviceId,
       _platform = platform ?? defaultDevicePlatform;

  final AuthGateway _gateway;
  final TokenStore _tokens;
  final String Function() _baseUrl;
  final String _deviceId;
  final DevicePlatform Function() _platform;

  Future<bool>? _refreshing;

  Future<AuthResult> login({
    required String baseUrl,
    required String email,
    required String password,
    required String deviceName,
  }) {
    return _authenticate(
      baseUrl: baseUrl,
      email: email,
      password: password,
      deviceName: deviceName,
      register: false,
    );
  }

  Future<AuthResult> register({
    required String baseUrl,
    required String email,
    required String password,
    required String deviceName,
    String? defaultTimezone,
  }) {
    return _authenticate(
      baseUrl: baseUrl,
      email: email,
      password: password,
      deviceName: deviceName,
      register: true,
      defaultTimezone: defaultTimezone,
    );
  }

  /// 401 时由同步传输层调用；成功则把轮换后的令牌写回安全存储。
  ///
  /// 并发请求共用同一个刷新 Future：服务端会轮换并拉黑旧 refreshToken，
  /// 两个并发刷新必然有一个拿到 `token_revoked`。
  Future<bool> refresh() {
    final Future<bool>? existing = _refreshing;
    if (existing != null) return existing;
    final Future<bool> started = _refresh();
    _refreshing = started;
    return started.whenComplete(() {
      if (identical(_refreshing, started)) _refreshing = null;
    });
  }

  /// 先尽力通知服务端拉黑 refreshToken，再清除本地登录态（离线也能退出）。
  Future<void> logout() async {
    final AuthSession? session = await _tokens.read();
    if (session != null && session.refreshToken.isNotEmpty) {
      final String base = normalizeBaseUrl(_baseUrl());
      if (base.isNotEmpty) {
        try {
          await _gateway.logout(
            baseUrl: base,
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
          );
        } on Object catch (error) {
          debugPrint('服务端注销失败（本地仍会清除登录态）：$error');
        }
      }
    }
    await _tokens.clear();
  }

  // ---------------------------------------------------------------- internals

  Future<AuthResult> _authenticate({
    required String baseUrl,
    required String email,
    required String password,
    required String deviceName,
    required bool register,
    String? defaultTimezone,
  }) async {
    final String base = normalizeBaseUrl(baseUrl);
    if (base.isEmpty) throw const AuthFailure('请填写服务器地址');
    if (_deviceId.isEmpty) throw const AuthFailure('本机设备标识缺失，请重启应用后重试');

    final DeviceRegistration device = DeviceRegistration(
      id: _deviceId,
      name: deviceName.trim(),
      platform: _platform(),
    );

    try {
      final AuthTokens tokens = register
          ? await _gateway.register(
              baseUrl: base,
              email: email.trim(),
              password: password,
              device: device,
              defaultTimezone: defaultTimezone,
            )
          : await _gateway.login(
              baseUrl: base,
              email: email.trim(),
              password: password,
              device: device,
            );
      final AuthSession session = _sessionOf(tokens);
      await _tokens.save(session);
      return AuthResult(session: session, user: tokens.user);
    } on DioException catch (error) {
      throw AuthFailure(describeDioAuthError(error));
    }
  }

  Future<bool> _refresh() async {
    final AuthSession? session = await _tokens.read();
    if (session == null || session.refreshToken.isEmpty) return false;
    final String base = normalizeBaseUrl(_baseUrl());
    if (base.isEmpty) return false;

    try {
      final AuthTokens tokens = await _gateway.refresh(
        baseUrl: base,
        refreshToken: session.refreshToken,
        deviceId: _deviceId,
      );
      await _tokens.save(_sessionOf(tokens));
      return true;
    } on DioException catch (error) {
      debugPrint('刷新登录态失败：${describeDioAuthError(error)}');
      return false;
    } on Object catch (error) {
      debugPrint('刷新登录态失败：$error');
      return false;
    }
  }

  static AuthSession _sessionOf(AuthTokens tokens) {
    return AuthSession(
      userId: tokens.user.id,
      deviceId: tokens.device.id,
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      accessExpiresAt: tokens.accessExpiresAt,
      refreshExpiresAt: tokens.refreshExpiresAt,
    );
  }
}

/// Windows 与 Android 是仅有的两个客户端平台（见 `openapi.yaml`）。
DevicePlatform defaultDevicePlatform() {
  return Platform.isWindows ? DevicePlatform.windows : DevicePlatform.android;
}

/// 把 `DioException` 翻成可展示的中文；错误码取自 `openapi.yaml` 的 `Error.code`。
String describeDioAuthError(DioException error) {
  final Response<dynamic>? response = error.response;
  if (response == null) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return '连接服务器超时，请检查地址与网络';
      case DioExceptionType.badCertificate:
        return '服务器证书无效';
      case DioExceptionType.cancel:
        return '请求已取消';
      case DioExceptionType.connectionError:
        return '无法连接服务器，请检查服务器地址与网络';
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }
    return '网络异常：${error.message ?? error.type.name}';
  }

  final Object? data = response.data;
  String? code;
  String? message;
  if (data is Map<Object?, Object?>) {
    if (data['code'] is String) code = data['code']! as String;
    if (data['message'] is String) message = data['message']! as String;
  }

  switch (code) {
    case 'invalid_credentials':
      return '邮箱或密码不正确';
    case 'email_taken':
      return '该邮箱已注册，请直接登录';
    case 'device_id_taken':
      return '本机设备标识已被其他账号占用，请重启应用后重试';
    case 'rate_limited':
      return '尝试次数过多，请稍后再试';
    case 'token_expired':
    case 'token_invalid':
    case 'token_revoked':
      return '登录已过期，请重新登录';
    case 'unauthorized':
      return '登录状态无效，请重新登录';
    case 'bad_request':
      return message == null || message.isEmpty
          ? '请求参数不合法'
          : '请求参数不合法：$message';
  }

  final int status = response.statusCode ?? 0;
  if (status == 401) return '邮箱或密码不正确';
  if (status == 429) return '尝试次数过多，请稍后再试';
  if (status >= 500) return '服务器暂时不可用，请稍后再试';
  if (message != null && message.isNotEmpty) return message;
  return '请求失败（HTTP $status）';
}
