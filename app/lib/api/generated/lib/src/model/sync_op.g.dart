// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_op.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$SyncOpCWProxy {
  SyncOp clientOpId(String clientOpId);

  SyncOp entity(EntityType entity);

  SyncOp op(SyncOpKind op);

  SyncOp id(String id);

  SyncOp baseRev(int? baseRev);

  SyncOp clientUpdatedAt(int clientUpdatedAt);

  SyncOp data(SyncOpData? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `SyncOp(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// SyncOp(...).copyWith(id: 12, name: "My name")
  /// ````
  SyncOp call({
    String clientOpId,
    EntityType entity,
    SyncOpKind op,
    String id,
    int? baseRev,
    int clientUpdatedAt,
    SyncOpData? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfSyncOp.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfSyncOp.copyWith.fieldName(...)`
class _$SyncOpCWProxyImpl implements _$SyncOpCWProxy {
  const _$SyncOpCWProxyImpl(this._value);

  final SyncOp _value;

  @override
  SyncOp clientOpId(String clientOpId) => this(clientOpId: clientOpId);

  @override
  SyncOp entity(EntityType entity) => this(entity: entity);

  @override
  SyncOp op(SyncOpKind op) => this(op: op);

  @override
  SyncOp id(String id) => this(id: id);

  @override
  SyncOp baseRev(int? baseRev) => this(baseRev: baseRev);

  @override
  SyncOp clientUpdatedAt(int clientUpdatedAt) =>
      this(clientUpdatedAt: clientUpdatedAt);

  @override
  SyncOp data(SyncOpData? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `SyncOp(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// SyncOp(...).copyWith(id: 12, name: "My name")
  /// ````
  SyncOp call({
    Object? clientOpId = const $CopyWithPlaceholder(),
    Object? entity = const $CopyWithPlaceholder(),
    Object? op = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? baseRev = const $CopyWithPlaceholder(),
    Object? clientUpdatedAt = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return SyncOp(
      clientOpId: clientOpId == const $CopyWithPlaceholder()
          ? _value.clientOpId
          // ignore: cast_nullable_to_non_nullable
          : clientOpId as String,
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as EntityType,
      op: op == const $CopyWithPlaceholder()
          ? _value.op
          // ignore: cast_nullable_to_non_nullable
          : op as SyncOpKind,
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      baseRev: baseRev == const $CopyWithPlaceholder()
          ? _value.baseRev
          // ignore: cast_nullable_to_non_nullable
          : baseRev as int?,
      clientUpdatedAt: clientUpdatedAt == const $CopyWithPlaceholder()
          ? _value.clientUpdatedAt
          // ignore: cast_nullable_to_non_nullable
          : clientUpdatedAt as int,
      data: data == const $CopyWithPlaceholder()
          ? _value.data
          // ignore: cast_nullable_to_non_nullable
          : data as SyncOpData?,
    );
  }
}

extension $SyncOpCopyWith on SyncOp {
  /// Returns a callable class that can be used as follows: `instanceOfSyncOp.copyWith(...)` or like so:`instanceOfSyncOp.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$SyncOpCWProxy get copyWith => _$SyncOpCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncOp _$SyncOpFromJson(Map<String, dynamic> json) =>
    $checkedCreate('SyncOp', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const [
          'clientOpId',
          'entity',
          'op',
          'id',
          'baseRev',
          'clientUpdatedAt',
        ],
      );
      final val = SyncOp(
        clientOpId: $checkedConvert('clientOpId', (v) => v as String),
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$EntityTypeEnumMap, v),
        ),
        op: $checkedConvert('op', (v) => $enumDecode(_$SyncOpKindEnumMap, v)),
        id: $checkedConvert('id', (v) => v as String),
        baseRev: $checkedConvert('baseRev', (v) => (v as num?)?.toInt()),
        clientUpdatedAt: $checkedConvert(
          'clientUpdatedAt',
          (v) => (v as num).toInt(),
        ),
        data: $checkedConvert(
          'data',
          (v) =>
              v == null ? null : SyncOpData.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$SyncOpToJson(SyncOp instance) => <String, dynamic>{
  'clientOpId': instance.clientOpId,
  'entity': _$EntityTypeEnumMap[instance.entity]!,
  'op': _$SyncOpKindEnumMap[instance.op]!,
  'id': instance.id,
  'baseRev': instance.baseRev,
  'clientUpdatedAt': instance.clientUpdatedAt,
  'data': ?instance.data?.toJson(),
};

const _$EntityTypeEnumMap = {
  EntityType.calendar: 'calendar',
  EntityType.event: 'event',
  EntityType.eventOverride: 'event_override',
  EntityType.tag: 'tag',
};

const _$SyncOpKindEnumMap = {
  SyncOpKind.upsert: 'upsert',
  SyncOpKind.delete: 'delete',
};
