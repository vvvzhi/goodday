// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tag_change.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$TagChangeCWProxy {
  TagChange entity(TagChangeEntityEnum entity);

  TagChange id(String id);

  TagChange rev(int rev);

  TagChange deleted(bool deleted);

  TagChange data(Tag? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `TagChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// TagChange(...).copyWith(id: 12, name: "My name")
  /// ````
  TagChange call({
    TagChangeEntityEnum entity,
    String id,
    int rev,
    bool deleted,
    Tag? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfTagChange.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfTagChange.copyWith.fieldName(...)`
class _$TagChangeCWProxyImpl implements _$TagChangeCWProxy {
  const _$TagChangeCWProxyImpl(this._value);

  final TagChange _value;

  @override
  TagChange entity(TagChangeEntityEnum entity) => this(entity: entity);

  @override
  TagChange id(String id) => this(id: id);

  @override
  TagChange rev(int rev) => this(rev: rev);

  @override
  TagChange deleted(bool deleted) => this(deleted: deleted);

  @override
  TagChange data(Tag? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `TagChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// TagChange(...).copyWith(id: 12, name: "My name")
  /// ````
  TagChange call({
    Object? entity = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? deleted = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return TagChange(
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as TagChangeEntityEnum,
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

extension $TagChangeCopyWith on TagChange {
  /// Returns a callable class that can be used as follows: `instanceOfTagChange.copyWith(...)` or like so:`instanceOfTagChange.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$TagChangeCWProxy get copyWith => _$TagChangeCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TagChange _$TagChangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('TagChange', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['entity', 'id', 'rev', 'deleted']);
      final val = TagChange(
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$TagChangeEntityEnumEnumMap, v),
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

Map<String, dynamic> _$TagChangeToJson(TagChange instance) => <String, dynamic>{
  'entity': _$TagChangeEntityEnumEnumMap[instance.entity]!,
  'id': instance.id,
  'rev': instance.rev,
  'deleted': instance.deleted,
  'data': ?instance.data?.toJson(),
};

const _$TagChangeEntityEnumEnumMap = {TagChangeEntityEnum.tag: 'tag'};
