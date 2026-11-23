import 'package:meta/meta.dart';

import 'json.dart';

/// 标签（服务端 `Tag`）。
@immutable
class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Tag.fromJson(Map<String, Object?> json) {
    return Tag(
      id: readString(json, 'id'),
      name: readString(json, 'name'),
      color: readString(json, 'color'),
      createdAt: readInt(json, 'createdAt'),
      updatedAt: readInt(json, 'updatedAt'),
      deletedAt: readIntOrNull(json, 'deletedAt'),
    );
  }

  final String id;
  final String name;
  final String color;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// `tagPayloadSchema` 同样是 strict，且不接受 `deletedAt`。
  Map<String, Object?> toWireJson() => <String, Object?>{
    'id': id,
    'name': name,
    'color': color,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  Tag copyWith({
    String? id,
    String? name,
    String? color,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Tag(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Tag &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode =>
      Object.hash(id, name, color, createdAt, updatedAt, deletedAt);

  @override
  String toString() => 'Tag($id, "$name")';
}
