import '../../domain/entity_types.dart';

/// 一次 push 里的单条 op（纯 JSON，和 `openapi.yaml` 的 `SyncOp` 对齐）。
class RemoteOp {
  const RemoteOp({
    required this.clientOpId,
    required this.entity,
    required this.kind,
    required this.id,
    required this.clientUpdatedAt,
    this.baseRev,
    this.data,
  });

  final String clientOpId;
  final EntityType entity;
  final SyncOpKind kind;
  final String id;
  final int? baseRev;
  final int clientUpdatedAt;
  final Map<String, Object?>? data;

  Map<String, Object?> toJson() => <String, Object?>{
    'clientOpId': clientOpId,
    'entity': entity.wireName,
    'op': kind.wireName,
    'id': id,
    'baseRev': baseRev,
    'clientUpdatedAt': clientUpdatedAt,
    if (data != null) 'data': data,
  };
}

/// `SyncOpResult.status`。
enum RemoteOpStatus {
  applied('applied'),
  duplicate('duplicate'),
  conflict('conflict'),
  rejected('rejected');

  const RemoteOpStatus(this.wireName);

  final String wireName;

  static RemoteOpStatus fromWire(String value) {
    for (final RemoteOpStatus status in RemoteOpStatus.values) {
      if (status.wireName == value) return status;
    }
    throw FormatException('unknown op status "$value"');
  }
}

class RemoteOpResult {
  const RemoteOpResult({
    required this.clientOpId,
    required this.status,
    this.rev,
    this.currentRev,
    this.serverDocument,
    this.reason,
  });

  final String clientOpId;
  final RemoteOpStatus status;

  /// applied / duplicate 时是新版本号。
  final int? rev;

  /// conflict 时服务端当前 rev。
  final int? currentRev;

  /// conflict 时服务端当前文档（墓碑为 null）。
  final Map<String, Object?>? serverDocument;
  final String? reason;
}

class RemotePushResult {
  const RemotePushResult({
    required this.cursor,
    required this.serverTime,
    required this.committed,
    required this.results,
  });

  final int cursor;
  final int serverTime;
  final bool committed;
  final List<RemoteOpResult> results;
}

/// `Change`：pull 的一条变更（`deleted == true` 时 `data == null`）。
class RemoteChange {
  const RemoteChange({
    required this.entity,
    required this.id,
    required this.rev,
    required this.deleted,
    this.data,
  });

  final EntityType entity;
  final String id;
  final int rev;
  final bool deleted;
  final Map<String, Object?>? data;
}

class RemotePullPage {
  const RemotePullPage({
    required this.nextCursor,
    required this.hasMore,
    required this.oldestAvailableRev,
    required this.serverTime,
    required this.changes,
  });

  final int nextCursor;
  final bool hasMore;
  final int oldestAvailableRev;
  final int serverTime;
  final List<RemoteChange> changes;
}

/// 传输层异常：`statusCode` 为 HTTP 状态码，`code` 是服务端 `Error.code`。
class SyncHttpException implements Exception {
  const SyncHttpException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  bool get isUnauthorized => statusCode == 401;

  /// 游标过期：调用方需要清空本地库并 `since = 0` 全量重拉。
  bool get isCursorTooOld => statusCode == 409 && code == 'cursor_too_old';

  @override
  String toString() => 'SyncHttpException($statusCode $code): $message';
}

/// 网络不可用 / 超时 / DNS 失败等可重试错误。
class SyncNetworkException implements Exception {
  const SyncNetworkException(this.message);

  final String message;

  @override
  String toString() => 'SyncNetworkException: $message';
}

/// 同步引擎依赖的最小传输接口。用纯 JSON 交换，和生成的 DTO 解耦。
///
/// 抽象方法不能带默认值，所以可选参数用可空类型表达；实现侧补默认值。
abstract interface class SyncTransport {
  Future<RemotePullPage> pull({required int since, int? limit});

  Future<RemotePushResult> push({
    required String deviceId,
    required List<RemoteOp> ops,
    bool? atomic,
  });
}
