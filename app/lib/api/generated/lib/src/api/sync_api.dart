//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

import 'dart:async';

// ignore: unused_import
import 'dart:convert';
import 'package:goodday_api/src/deserialize.dart';
import 'package:dio/dio.dart';

import 'package:goodday_api/src/model/cursor_too_old_error.dart';
import 'package:goodday_api/src/model/error.dart';
import 'package:goodday_api/src/model/pull_response.dart';
import 'package:goodday_api/src/model/push_request.dart';
import 'package:goodday_api/src/model/push_response.dart';

class SyncApi {

  final Dio _dio;

  const SyncApi(this._dio);

  /// 增量拉取（rev &gt; since 的全部变更，按 rev 升序）
  /// 数据源是服务端的 &#x60;change_log&#x60;（追加式变更流），&#x60;since&#x60; 是游标语义： 返回 &#x60;rev &gt; since&#x60; 的变更，按 &#x60;rev&#x60; 升序。  * 返回空页时 &#x60;nextCursor&#x60; 与请求的 &#x60;since&#x60; **相同**，&#x60;hasMore&#x3D;false&#x60;。 * &#x60;op&#x3D;&#39;delete&#39;&#x60; 的变更表现为 &#x60;deleted: true&#x60; + &#x60;data: null&#x60;。 * 同一实体在一个窗口内被多次修改会出现多条变更，客户端按 &#x60;rev&#x60; 升序回放。 * 游标推进规则：客户端必须在本地事务提交后才把 &#x60;nextCursor&#x60; 写入本地。  若 &#x60;since &lt; oldestAvailableRev&#x60;（&#x60;change_log&#x60; 已过 180 天保留期）返回 &#x60;409 cursor_too_old&#x60;，客户端应清空本地库并以 &#x60;since&#x3D;0&#x60; 全量重拉。 
  ///
  /// Parameters:
  /// * [since] - 已应用的最大 rev；省略等价于 0（全量）
  /// * [limit] 
  /// * [cancelToken] - A [CancelToken] that can be used to cancel the operation
  /// * [headers] - Can be used to add additional headers to the request
  /// * [extras] - Can be used to add flags to the request
  /// * [validateStatus] - A [ValidateStatus] callback that can be used to determine request success based on the HTTP status of the response
  /// * [onSendProgress] - A [ProgressCallback] that can be used to get the send progress
  /// * [onReceiveProgress] - A [ProgressCallback] that can be used to get the receive progress
  ///
  /// Returns a [Future] containing a [Response] with a [PullResponse] as data
  /// Throws [DioException] if API call or serialization fails
  Future<Response<PullResponse>> pullChanges({ 
    int? since = 0,
    int? limit = 200,
    CancelToken? cancelToken,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? extra,
    ValidateStatus? validateStatus,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    final _path = r'/v1/sync';
    final _options = Options(
      method: r'GET',
      headers: <String, dynamic>{
        ...?headers,
      },
      extra: <String, dynamic>{
        'secure': <Map<String, String>>[
          {
            'type': 'http',
            'scheme': 'bearer',
            'name': 'bearerAuth',
          },
        ],
        ...?extra,
      },
      validateStatus: validateStatus,
    );

    final _queryParameters = <String, dynamic>{
      if (since != null) r'since': since,
      if (limit != null) r'limit': limit,
    };

    final _response = await _dio.request<Object>(
      _path,
      options: _options,
      queryParameters: _queryParameters,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );

    PullResponse? _responseData;

    try {
final rawData = _response.data;
_responseData = rawData == null ? null : deserialize<PullResponse, PullResponse>(rawData, 'PullResponse', growable: true);

    } catch (error, stackTrace) {
      throw DioException(
        requestOptions: _response.requestOptions,
        response: _response,
        type: DioExceptionType.unknown,
        error: error,
        stackTrace: stackTrace,
      );
    }

    return Response<PullResponse>(
      data: _responseData,
      headers: _response.headers,
      isRedirect: _response.isRedirect,
      requestOptions: _response.requestOptions,
      redirects: _response.redirects,
      statusCode: _response.statusCode,
      statusMessage: _response.statusMessage,
      extra: _response.extra,
    );
  }

  /// 批量推送变更（逐条幂等 + baseRev 乐观并发）
  /// * 单次 ≤ 200 条 ops，请求体 ≤ 256KB。 * 按数组顺序应用；每条成功的 op 分配一个独立 rev。 * 单条失败不影响其他 op（逐条结果）。 * 相同 &#x60;clientOpId&#x60; 在 30 天内重放返回 &#x60;duplicate&#x60; 与原始结果，**不再写任何行**。 * &#x60;atomic: true&#x60; 时改为全有或全无（用于\&quot;此次及以后\&quot;拆分）：先预检全部 &#x60;baseRev&#x60;，   任一 op 不通过则 &#x60;committed: false&#x60; 且不写任何行。 
  ///
  /// Parameters:
  /// * [pushRequest] 
  /// * [cancelToken] - A [CancelToken] that can be used to cancel the operation
  /// * [headers] - Can be used to add additional headers to the request
  /// * [extras] - Can be used to add flags to the request
  /// * [validateStatus] - A [ValidateStatus] callback that can be used to determine request success based on the HTTP status of the response
  /// * [onSendProgress] - A [ProgressCallback] that can be used to get the send progress
  /// * [onReceiveProgress] - A [ProgressCallback] that can be used to get the receive progress
  ///
  /// Returns a [Future] containing a [Response] with a [PushResponse] as data
  /// Throws [DioException] if API call or serialization fails
  Future<Response<PushResponse>> pushChanges({ 
    required PushRequest pushRequest,
    CancelToken? cancelToken,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? extra,
    ValidateStatus? validateStatus,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    final _path = r'/v1/sync';
    final _options = Options(
      method: r'POST',
      headers: <String, dynamic>{
        ...?headers,
      },
      extra: <String, dynamic>{
        'secure': <Map<String, String>>[
          {
            'type': 'http',
            'scheme': 'bearer',
            'name': 'bearerAuth',
          },
        ],
        ...?extra,
      },
      contentType: 'application/json',
      validateStatus: validateStatus,
    );

    dynamic _bodyData;

    try {
_bodyData=jsonEncode(pushRequest);
    } catch(error, stackTrace) {
      throw DioException(
         requestOptions: _options.compose(
          _dio.options,
          _path,
        ),
        type: DioExceptionType.unknown,
        error: error,
        stackTrace: stackTrace,
      );
    }

    final _response = await _dio.request<Object>(
      _path,
      data: _bodyData,
      options: _options,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );

    PushResponse? _responseData;

    try {
final rawData = _response.data;
_responseData = rawData == null ? null : deserialize<PushResponse, PushResponse>(rawData, 'PushResponse', growable: true);

    } catch (error, stackTrace) {
      throw DioException(
        requestOptions: _response.requestOptions,
        response: _response,
        type: DioExceptionType.unknown,
        error: error,
        stackTrace: stackTrace,
      );
    }

    return Response<PushResponse>(
      data: _responseData,
      headers: _response.headers,
      isRedirect: _response.isRedirect,
      requestOptions: _response.requestOptions,
      redirects: _response.redirects,
      statusCode: _response.statusCode,
      statusMessage: _response.statusMessage,
      extra: _response.extra,
    );
  }

}
