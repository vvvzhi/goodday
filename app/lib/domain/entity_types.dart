import 'package:meta/meta.dart';

/// 服务端同步实体类型（`SyncOp.entity` / `Change.entity`）。
enum EntityType {
  calendar('calendar'),
  event('event'),
  eventOverride('event_override'),
  tag('tag');

  const EntityType(this.wireName);

  /// 线上使用的下划线命名；本地枚举名保持 Dart 风格。
  final String wireName;

  static EntityType fromWire(String value) {
    for (final EntityType type in EntityType.values) {
      if (type.wireName == value) return type;
    }
    throw FormatException('unknown entity type "$value"');
  }
}

/// 本地行同步状态。
///
/// * [pending] —— 本地已写入、outbox 里还有未确认的操作；
/// * [synced] —— 服务端已确认（或刚从服务端拉取）。
enum SyncState {
  pending('pending'),
  synced('synced');

  const SyncState(this.wireName);

  final String wireName;

  static SyncState fromWire(String value) {
    for (final SyncState state in SyncState.values) {
      if (state.wireName == value) return state;
    }
    throw FormatException('unknown sync state "$value"');
  }
}

/// 同步 op 的种类。
enum SyncOpKind {
  upsert('upsert'),
  delete('delete');

  const SyncOpKind(this.wireName);

  final String wireName;

  static SyncOpKind fromWire(String value) {
    for (final SyncOpKind kind in SyncOpKind.values) {
      if (kind.wireName == value) return kind;
    }
    throw FormatException('unknown sync op "$value"');
  }
}

/// 事件状态。
enum EventStatus {
  confirmed('confirmed'),
  tentative('tentative'),
  cancelled('cancelled');

  const EventStatus(this.wireName);

  final String wireName;

  static EventStatus fromWire(String value) {
    for (final EventStatus status in EventStatus.values) {
      if (status.wireName == value) return status;
    }
    throw FormatException('unknown event status "$value"');
  }
}

/// 重复系列例外的种类。
enum OverrideKind {
  modified('modified'),
  deleted('deleted');

  const OverrideKind(this.wireName);

  final String wireName;

  static OverrideKind fromWire(String value) {
    for (final OverrideKind kind in OverrideKind.values) {
      if (kind.wireName == value) return kind;
    }
    throw FormatException('unknown override kind "$value"');
  }
}

/// 一个仍未确认的本地写操作。
@immutable
class PendingChange {
  const PendingChange({
    required this.clientOpId,
    required this.entity,
    required this.kind,
    required this.entityId,
    required this.clientUpdatedAt,
    this.baseRev,
    this.payload,
  });

  /// 幂等键（uuidv7）。重推必须换新的 `clientOpId`，否则服务端会当作重放。
  final String clientOpId;
  final EntityType entity;
  final SyncOpKind kind;
  final String entityId;

  /// 客户端“所知”的该行 rev；新建为 null。
  final int? baseRev;

  /// 本地写入时刻（UTC 毫秒），冲突时用于 LWW 比较。
  final int clientUpdatedAt;

  /// `upsert` 的 payload（严格形状，不含 rev/deletedAt）；`delete` 为 null。
  final Map<String, Object?>? payload;

  PendingChange copyWith({
    String? clientOpId,
    int? baseRev,
    int? clientUpdatedAt,
    Map<String, Object?>? payload,
    bool clearBaseRev = false,
  }) {
    return PendingChange(
      clientOpId: clientOpId ?? this.clientOpId,
      entity: entity,
      kind: kind,
      entityId: entityId,
      baseRev: clearBaseRev ? null : (baseRev ?? this.baseRev),
      clientUpdatedAt: clientUpdatedAt ?? this.clientUpdatedAt,
      payload: payload ?? this.payload,
    );
  }
}
