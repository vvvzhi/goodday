// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ChangeCWProxy {
  Change entity(ChangeEntityEnum entity);

  Change id(String id);

  Change rev(int rev);

  Change deleted(bool deleted);

  Change data(Tag? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Change(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Change(...).copyWith(id: 12, name: "My name")
  /// ````
  Change call({
    ChangeEntityEnum entity,
    String id,
    int rev,
    bool deleted,
    Tag? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfChange.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfChange.copyWith.fieldName(...)`
class _$ChangeCWProxyImpl implements _$ChangeCWProxy {
  const _$ChangeCWProxyImpl(this._value);

  final Change _value;

  @override
  Change entity(ChangeEntityEnum entity) => this(entity: entity);

  @override
  Change id(String id) => this(id: id);

  @override
  Change rev(int rev) => this(rev: rev);

  @override
  Change deleted(bool deleted) => this(deleted: deleted);

  @override
  Change data(Tag? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Change(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Change(...).copyWith(id: 12, name: "My name")
  /// ````
  Change call({
    Object? entity = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? deleted = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return Change(
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as ChangeEntityEnum,
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      rev: rev == const $CopyWithPlaceholder()
          ? _value.rev
          // ignore: cast_nullable_to_non_nullable
          : rev as int,
      deleted: deleted == const $CopyWithPlaceholder()
          ? _value.deleted
          // ignore: cast_nullable_to_non_nullable
          : deleted as bool,
      data: data == const $CopyWithPlaceholder()
          ? _value.data
          // ignore: cast_nullable_to_non_nullable
          : data as Tag?,
    );
  }
}

extension $ChangeCopyWith on Change {
  /// Returns a callable class that can be used as follows: `instanceOfChange.copyWith(...)` or like so:`instanceOfChange.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ChangeCWProxy get copyWith => _$ChangeCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Change _$ChangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('Change', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['entity', 'id', 'rev', 'deleted']);
      final val = Change(
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$ChangeEntityEnumEnumMap, v),
        ),
        id: $checkedConvert('id', (v) => v as String),
        rev: $checkedConvert('rev', (v) => (v as num).toInt()),
        deleted: $checkedConvert('deleted', (v) => v as bool),
        data: $checkedConvert(
          'data',
          (v) => v == null ? null : Tag.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ChangeToJson(Change instance) => <String, dynamic>{
  'entity': _$ChangeEntityEnumEnumMap[instance.entity]!,
  'id': instance.id,
  'rev': instance.rev,
  'deleted': instance.deleted,
  'data': ?instance.data?.toJson(),
};

const _$ChangeEntityEnumEnumMap = {ChangeEntityEnum.tag: 'tag'};
