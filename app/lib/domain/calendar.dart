import 'package:meta/meta.dart';

import 'json.dart';

/// 日历（服务端 `Calendar`）。
///
/// 本地存储额外带 `rev` / `syncState` / `clientOpId`（见 Drift 表），
/// 领域模型只保留业务字段，避免同步元数据泄漏到 UI。
@immutable
class Calendar {
  const Calendar({
    required this.id,
    required this.name,
    required this.color,
    required this.sortOrder,
    required this.isVisible,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Calendar.fromJson(Map<String, Object?> json) {
    return Calendar(
      id: readString(json, 'id'),
      name: readString(json, 'name'),
      color: readString(json, 'color'),
      sortOrder: readInt(json, 'sortOrder'),
      isVisible: readBool(json, 'isVisible'),
      isDefault: readBool(json, 'isDefault'),
      createdAt: readInt(json, 'createdAt'),
      updatedAt: readInt(json, 'updatedAt'),
      deletedAt: readIntOrNull(json, 'deletedAt'),
    );
  }

  final String id;
  final String name;
  final String color;
  final int sortOrder;
  final bool isVisible;
  final bool isDefault;

  /// UTC 毫秒。
  final int createdAt;
  final int updatedAt;

  /// 服务端墓碑时间；非 null 表示已删除。
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// 推送 payload：`calendarPayloadSchema` 是 strict 的，且**不接受** `deletedAt`/`rev`。
  Map<String, Object?> toWireJson() => <String, Object?>{
    'id': id,
    'name': name,
    'color': color,
    'sortOrder': sortOrder,
    'isVisible': isVisible,
    'isDefault': isDefault,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  Calendar copyWith({
    String? id,
    String? name,
    String? color,
    int? sortOrder,
    bool? isVisible,
    bool? isDefault,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Calendar(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      isVisible: isVisible ?? this.isVisible,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Calendar &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.sortOrder == sortOrder &&
      other.isVisible == isVisible &&
      other.isDefault == isDefault &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    color,
    sortOrder,
    isVisible,
    isDefault,
    createdAt,
    updatedAt,
    deletedAt,
  );

  @override
  String toString() => 'Calendar($id, "$name")';
}
