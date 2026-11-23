import 'package:dio/dio.dart';

import '../core/sync/sync_transport.dart';
import '../domain/entity_types.dart';

typedef AccessTokenReader = Future<String?> Function();

/// 401 时调用：返回 `true` 表示已刷新，可以重试一次。
typedef AccessTokenRefresher = Future<bool> Function();

/// `SyncTransport` 的 HTTP 实现（`GET/POST /v1/sync`）。
///
/// 为什么不用生成的 `SyncApi`：`openapi.yaml` 里 `SyncOp.data` / `Change.data`
/// 是按 `entity` 判别的 oneOf，`dart-dio` 的 json_serializable 模式会把它摊平成一个
/// 所有分支字段都 required 的类（`SyncOpData`），反序列化 calendar/tag 变更时必然
/// 缺字段抛异常。同步层本来就只需要纯 JSON，所以这里直接用 dio，DTO 的形状由
/// `openapi.yaml` 保证，手写领域模型负责与 JSON 互转（见 `lib/domain`）。
class DioSyncTransport implements SyncTransport {
  DioSyncTransport({
    required Dio dio,
    required AccessTokenReader accessToken,
    AccessTokenRefresher? refreshAccessToken,
    String Function()? baseUrl,
    this.pullPageSize = 200,
  }) : _dio = dio,
       _accessToken = accessToken,
       _refreshAccessToken = refreshAccessToken,
       _baseUrl = baseUrl;

  final Dio _dio;
  final AccessTokenReader _accessToken;
  final AccessTokenRefresher? _refreshAccessToken;

  /// 每次请求前写入 `Dio.options.baseUrl`：登录页可能在本进程内改服务器地址。
  final String Function()? _baseUrl;

  /// `GET /v1/sync` 的默认页大小（服务端上限 200）。
  final int pullPageSize;

  @override
  Future<RemotePullPage> pull({required int since, int? limit}) async {
    final Map<String, Object?> body = await _send(
      (Map<String, Object?> headers) => _dio.get<Object>(
        '/v1/sync',
        queryParameters: <String, Object?>{
          'since': since,
          'limit': limit ?? pullPageSize,
        },
        options: Options(headers: headers),
      ),
    );
    final Object? changes = body['changes'];
    if (changes is! List<Object?>) {
      throw const SyncNetworkException('pull 响应缺少 changes 数组');
    }
    return RemotePullPage(
      nextCursor: _requireInt(body, 'nextCursor'),
      hasMore: body['hasMore'] == true,
      oldestAvailableRev: _optionalInt(body, 'oldestAvailableRev') ?? 0,
      serverTime: _optionalInt(body, 'serverTime') ?? 0,
      changes: <RemoteChange>[
        for (final Object? raw in changes)
          if (raw is Map<Object?, Object?>) _changeFromJson(raw),
      ],
    );
  }

  @override
  Future<RemotePushResult> push({
    required String deviceId,
    required List<RemoteOp> ops,
    bool? atomic,
  }) async {
    final Map<String, Object?> body = await _send(
      (Map<String, Object?> headers) => _dio.post<Object>(
        '/v1/sync',
        data: <String, Object?>{
          'deviceId': deviceId,
          'ops': <Map<String, Object?>>[
            for (final RemoteOp op in ops) op.toJson(),
          ],
          // null 表示用服务端默认（false），显式 false 与省略等价。
          'atomic': ?atomic,
        },
        options: Options(headers: headers),
      ),
    );
    final Object? results = body['results'];
    if (results is! List<Object?>) {
      throw const SyncNetworkException('push 响应缺少 results 数组');
    }
    return RemotePushResult(
      cursor: _requireInt(body, 'cursor'),
      serverTime: _optionalInt(body, 'serverTime') ?? 0,
      committed: body['committed'] != false,
      results: <RemoteOpResult>[
        for (final Object? raw in results)
          if (raw is Map<Object?, Object?>) _opResultFromJson(raw),
      ],
    );
  }

  // ------------------------------------------------------------------ internals

  /// 发请求：注入 bearer token，401 时刷新并重试一次，其余错误映射成同步层异常。
  Future<Map<String, Object?>> _send(
    Future<Response<Object>> Function(Map<String, Object?> headers) request,
  ) async {
    final String? baseUrl = _baseUrl?.call();
    if (baseUrl != null && baseUrl.isNotEmpty) {
      _dio.options.baseUrl = baseUrl;
    }
    try {
      return _bodyOf(await request(await _authHeaders()));
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 && await _tryRefresh()) {
        try {
          return _bodyOf(await request(await _authHeaders()));
        } on DioException catch (retryError) {
          throw _mapError(retryError);
        }
      }
      throw _mapError(error);
    }
  }

  Future<Map<String, Object?>> _authHeaders() async {
    final String? token = await _accessToken();
    return <String, Object?>{
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<bool> _tryRefresh() async {
    final AccessTokenRefresher? refresh = _refreshAccessToken;
    if (refresh == null) return false;
    try {
      return await refresh();
    } catch (_) {
      return false;
    }
  }

  Map<String, Object?> _bodyOf(Response<Object> response) {
    final Object? data = response.data;
    if (data is Map<String, Object?>) return data;
    if (data is Map<Object?, Object?>) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> entry in data.entries)
          '${entry.key}': entry.value,
      };
    }
    throw SyncNetworkException('响应不是 JSON 对象（status ${response.statusCode}）');
  }

  Object _mapError(DioException error) {
    final Response<dynamic>? response = error.response;
    if (response != null) {
      final Object? data = response.data;
      String code = 'http_${response.statusCode}';
      String message = error.message ?? 'HTTP ${response.statusCode}';
      if (data is Map<Object?, Object?>) {
        final Object? rawCode = data['code'];
        final Object? rawMessage = data['message'];
        if (rawCode is String && rawCode.isNotEmpty) code = rawCode;
        if (rawMessage is String && rawMessage.isNotEmpty) message = rawMessage;
      }
      return SyncHttpException(
        statusCode: response.statusCode ?? 0,
        code: code,
        message: message,
      );
    }
    return SyncNetworkException(error.message ?? '${error.type}');
  }

  RemoteChange _changeFromJson(Map<Object?, Object?> json) {
    final Object? data = json['data'];
    return RemoteChange(
      entity: EntityType.fromWire('${json['entity']}'),
      id: '${json['id']}',
      rev: _requireInt(json, 'rev'),
      deleted: json['deleted'] == true,
      data: data is Map<Object?, Object?>
          ? <String, Object?>{
              for (final MapEntry<Object?, Object?> entry in data.entries)
                '${entry.key}': entry.value,
            }
          : null,
    );
  }

  RemoteOpResult _opResultFromJson(Map<Object?, Object?> json) {
    final Object? document = json['serverDocument'];
    return RemoteOpResult(
      clientOpId: '${json['clientOpId']}',
      status: RemoteOpStatus.fromWire('${json['status']}'),
      rev: _optionalInt(json, 'rev'),
      currentRev: _optionalInt(json, 'currentRev'),
      serverDocument: document is Map<Object?, Object?>
          ? <String, Object?>{
              for (final MapEntry<Object?, Object?> entry in document.entries)
                '${entry.key}': entry.value,
            }
          : null,
      reason: json['reason'] is String ? json['reason']! as String : null,
    );
  }

  static int _requireInt(Map<Object?, Object?> json, String key) {
    final int? value = _optionalInt(json, key);
    if (value == null) throw SyncNetworkException('响应缺少整数字段 $key');
    return value;
  }

  static int? _optionalInt(Map<Object?, Object?> json, String key) {
    final Object? value = json[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
