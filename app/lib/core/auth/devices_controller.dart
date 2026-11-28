import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goodday_api/goodday_api.dart';

import '../auth/account_gateway.dart';
import '../auth/token_store.dart';
import '../providers.dart';
import '../settings/app_settings.dart';

/// 账号与设备管理（P1-4）。
///
/// 只在设置页打开时拉数据：`GET /v1/devices` 不是同步流的一部分，
/// 没必要在启动时就请求。

/// 账号/设备接口。`main()` 不覆盖时用真实 HTTP 实现（组件测试覆盖成假的）。
final Provider<AccountGateway> accountGatewayProvider =
    Provider<AccountGateway>((Ref ref) => HttpAccountGateway());

/// 拉取所需的上下文：地址、令牌、本机 device id。
@immutable
class AccountRequestContext {
  const AccountRequestContext({
    required this.baseUrl,
    required this.accessToken,
    required this.deviceId,
  });

  final String baseUrl;
  final String accessToken;

  /// 本机设备 id（用来在列表里标出「这台设备」，并禁掉自我踢出）。
  final String deviceId;

  bool get isUsable => baseUrl.isNotEmpty && accessToken.isNotEmpty;
}

/// 设备列表状态。
@immutable
class DevicesState {
  const DevicesState({
    this.devices = const <DeviceSummary>[],
    this.profile,
    this.loading = false,
    this.error,
  });

  final List<DeviceSummary> devices;
  final AccountProfile? profile;
  final bool loading;
  final String? error;

  DevicesState copyWith({
    List<DeviceSummary>? devices,
    AccountProfile? profile,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return DevicesState(
      devices: devices ?? this.devices,
      profile: profile ?? this.profile,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// 设置页设备区的控制器。写操作成功后重新拉一次列表，保证界面与服务端一致
/// （例如踢掉设备后它立刻从列表消失）。
class DevicesController extends Notifier<DevicesState> {
  @override
  DevicesState build() => const DevicesState();

  Future<AccountRequestContext?> _context() async {
    final String baseUrl = normalizeBaseUrl(
      ref.read(serverConfigProvider).baseUrl,
    );
    final AuthSession? session = await ref.read(tokenStoreProvider).read();
    if (baseUrl.isEmpty || session == null) return null;
    return AccountRequestContext(
      baseUrl: baseUrl,
      accessToken: session.accessToken,
      deviceId: session.deviceId,
    );
  }

  /// 带一次 401 自愈的请求：access token 有效期短，设置页开久了必然过期。
  /// 刷新成功后用新令牌重试一次，仍失败才把错误交给 UI。
  Future<T> _withAuth<T>(Future<T> Function(AccountRequestContext) call) async {
    final AccountRequestContext? context = await _context();
    if (context == null || !context.isUsable) {
      throw const AccountUnavailable();
    }
    try {
      return await call(context);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
      if (!await _renewSession()) rethrow;
      final AccountRequestContext? renewed = await _context();
      if (renewed == null || !renewed.isUsable) rethrow;
      return call(renewed);
    }
  }

  /// 调 `AuthService.refresh()`（并发合并由它自己保证）。
  /// 未覆盖 `authServiceProvider`（例如组件测试）时按刷新失败处理。
  Future<bool> _renewSession() async {
    try {
      return await ref.read(authServiceProvider).refresh();
    } on Object {
      return false;
    }
  }

  /// 刷新设备列表与账号资料。`silent` 为真时不显示 loading（踢设备后重拉用）。
  Future<void> refresh({bool silent = false}) async {
    if (!silent) state = state.copyWith(loading: true, clearError: true);
    try {
      final List<Device> devices = await _withAuth<List<Device>>(
        (AccountRequestContext context) => ref
            .read(accountGatewayProvider)
            .listDevices(
              baseUrl: context.baseUrl,
              accessToken: context.accessToken,
            ),
      );
      final User user = await _withAuth<User>(
        (AccountRequestContext context) => ref
            .read(accountGatewayProvider)
            .getMe(baseUrl: context.baseUrl, accessToken: context.accessToken),
      );
      state = DevicesState(
        devices: devices.map(DeviceSummary.fromDevice).toList(growable: false),
        profile: AccountProfile.fromUser(user),
      );
    } on AccountUnavailable {
      state = const DevicesState();
    } on Object catch (error) {
      state = state.copyWith(
        loading: false,
        error: describeAccountError(error),
      );
    }
  }

  /// 踢掉某台设备。返回是否成功（失败原因写进 `state.error`）。
  Future<bool> revoke(String deviceId) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      await _withAuth<void>(
        (AccountRequestContext context) => ref
            .read(accountGatewayProvider)
            .revokeDevice(
              baseUrl: context.baseUrl,
              accessToken: context.accessToken,
              deviceId: deviceId,
            ),
      );
    } on Object catch (error) {
      state = state.copyWith(
        loading: false,
        error: describeAccountError(error),
      );
      return false;
    }
    await refresh(silent: true);
    return true;
  }

  /// 改显示名称。返回是否成功。
  Future<bool> updateDisplayName(String? displayName) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final User user = await _withAuth<User>(
        (AccountRequestContext context) => ref
            .read(accountGatewayProvider)
            .patchMe(
              baseUrl: context.baseUrl,
              accessToken: context.accessToken,
              displayName: displayName,
            ),
      );
      state = state.copyWith(
        loading: false,
        profile: AccountProfile.fromUser(user),
      );
      return true;
    } on Object catch (error) {
      state = state.copyWith(
        loading: false,
        error: describeAccountError(error),
      );
      return false;
    }
  }
}

/// 没有可用登录态（未登录 / 地址为空），不该报成网络错误。
class AccountUnavailable implements Exception {
  const AccountUnavailable();

  @override
  String toString() => '未登录或服务器地址为空';
}

final NotifierProvider<DevicesController, DevicesState> devicesProvider =
    NotifierProvider<DevicesController, DevicesState>(DevicesController.new);

/// 把设备/账号接口的异常翻成中文（错误码见 `openapi.yaml` 的 `Error.code`）。
String describeAccountError(Object error) {
  if (error is DioException) {
    final Response<dynamic>? response = error.response;
    final Object? data = response?.data;
    String? code;
    if (data is Map<Object?, Object?> && data['code'] is String) {
      code = data['code']! as String;
    }
    switch (code) {
      case 'device_not_found':
        return '该设备已不在列表里（可能已在别处移除）';
      case 'unauthorized':
      case 'token_expired':
      case 'token_invalid':
      case 'token_revoked':
        return '登录已过期，请重新登录后再试';
      case 'bad_request':
        return '请求参数不合法';
    }
    final int status = response?.statusCode ?? 0;
    if (status == 401) return '登录已过期，请重新登录后再试';
    if (status == 404) return '该设备已不在列表里';
    if (status >= 500) return '服务器暂时不可用，请稍后再试';
    if (status == 0) return '无法连接服务器，请检查网络';
    return '操作失败（HTTP $status）';
  }
  return '操作失败：$error';
}
