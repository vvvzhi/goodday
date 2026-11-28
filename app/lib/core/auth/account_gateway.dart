import 'package:dio/dio.dart';
import 'package:goodday_api/goodday_api.dart';
import 'package:meta/meta.dart';

/// 账号/设备管理接口（`openapi.yaml` 的 `me` 与 `devices` 标签）。
///
/// 与 [AuthGateway] 同一个理由：把 HTTP 边界隔出来，UI 与组件测试
/// 都不需要真实 `Dio`。
abstract interface class AccountGateway {
  Future<User> getMe({required String baseUrl, required String accessToken});

  Future<User> patchMe({
    required String baseUrl,
    required String accessToken,
    String? displayName,
    String? defaultTimezone,
  });

  Future<List<Device>> listDevices({
    required String baseUrl,
    required String accessToken,
  });

  Future<void> revokeDevice({
    required String baseUrl,
    required String accessToken,
    required String deviceId,
  });
}

/// 本机账号资料（UI 展示用，与 `User` 分开以免到处依赖生成代码）。
@immutable
class AccountProfile {
  const AccountProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.defaultTimezone,
    required this.createdAt,
  });

  factory AccountProfile.fromUser(User user) => AccountProfile(
    id: user.id,
    email: user.email,
    displayName: user.displayName,
    defaultTimezone: user.defaultTimezone,
    createdAt: user.createdAt,
  );

  final String id;
  final String email;
  final String? displayName;
  final String defaultTimezone;
  final int createdAt;
}

/// 设备列表项（UI 用；`Device` 的 JSON 类型在生成代码里较笨重）。
@immutable
class DeviceSummary {
  const DeviceSummary({
    required this.id,
    required this.name,
    required this.platform,
    required this.appVersion,
    required this.lastSeenAt,
    required this.createdAt,
    required this.revokedAt,
  });

  factory DeviceSummary.fromDevice(Device device) => DeviceSummary(
    id: device.id,
    name: device.name,
    platform: device.platform,
    appVersion: device.appVersion,
    lastSeenAt: device.lastSeenAt,
    createdAt: device.createdAt,
    revokedAt: device.revokedAt,
  );

  final String id;
  final String name;
  final DevicePlatform platform;
  final String? appVersion;
  final int lastSeenAt;
  final int createdAt;
  final int? revokedAt;

  /// 是否属于 Windows（用于列表图标）。
  bool get isWindows => platform == DevicePlatform.windows;
}

/// 用生成的 API 发请求。
class HttpAccountGateway implements AccountGateway {
  HttpAccountGateway({Dio Function(String baseUrl)? dioFactory})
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
  Future<User> getMe({
    required String baseUrl,
    required String accessToken,
  }) async {
    final Response<User> response = await MeApi(_dioFactory(baseUrl))
        .getMe(headers: _bearer(accessToken));
    return _requireUser(response.data);
  }

  @override
  Future<User> patchMe({
    required String baseUrl,
    required String accessToken,
    String? displayName,
    String? defaultTimezone,
  }) async {
    final Response<User> response = await MeApi(_dioFactory(baseUrl)).patchMe(
      patchMeRequest: PatchMeRequest(
        // 契约里两个字段都可选；显式传 null 表示“改成空”，这里只在给了值时才传。
        displayName: displayName,
        defaultTimezone: defaultTimezone,
      ),
      headers: _bearer(accessToken),
    );
    return _requireUser(response.data);
  }

  @override
  Future<List<Device>> listDevices({
    required String baseUrl,
    required String accessToken,
  }) async {
    final Response<ListDevices200Response> response = await DevicesApi(
      _dioFactory(baseUrl),
    ).listDevices(headers: _bearer(accessToken));
    return response.data?.devices ?? const <Device>[];
  }

  @override
  Future<void> revokeDevice({
    required String baseUrl,
    required String accessToken,
    required String deviceId,
  }) async {
    await DevicesApi(_dioFactory(baseUrl))
        .revokeDevice(deviceId: deviceId, headers: _bearer(accessToken));
  }

  static Map<String, dynamic> _bearer(String accessToken) => <String, dynamic>{
    'Authorization': 'Bearer $accessToken',
  };

  static User _requireUser(User? user) {
    if (user == null) {
      throw DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.badResponse,
        message: '账号响应缺少用户信息',
      );
    }
    return user;
  }
}
