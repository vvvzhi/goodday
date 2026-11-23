// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_override_change.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$EventOverrideChangeCWProxy {
  EventOverrideChange entity(EventOverrideChangeEntityEnum entity);

  EventOverrideChange id(String id);

  EventOverrideChange rev(int rev);

  EventOverrideChange deleted(bool deleted);

  EventOverrideChange data(EventOverride? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `EventOverrideChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// EventOverrideChange(...).copyWith(id: 12, name: "My name")
  /// ````
  EventOverrideChange call({
    EventOverrideChangeEntityEnum entity,
    String id,
    int rev,
    bool deleted,
    EventOverride? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfEventOverrideChange.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfEventOverrideChange.copyWith.fieldName(...)`
class _$EventOverrideChangeCWProxyImpl implements _$EventOverrideChangeCWProxy {
  const _$EventOverrideChangeCWProxyImpl(this._value);

  final EventOverrideChange _value;

  @override
  EventOverrideChange entity(EventOverrideChangeEntityEnum entity) =>
      this(entity: entity);

  @override
  EventOverrideChange id(String id) => this(id: id);

  @override
  EventOverrideChange rev(int rev) => this(rev: rev);

  @override
  EventOverrideChange deleted(bool deleted) => this(deleted: deleted);

  @override
  EventOverrideChange data(EventOverride? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `EventOverrideChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// EventOverrideChange(...).copyWith(id: 12, name: "My name")
  /// ````
  EventOverrideChange call({
    Object? entity = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? deleted = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return EventOverrideChange(
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as EventOverrideChangeEntityEnum,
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
          : data as EventOverride?,
    );
  }
}

extension $EventOverrideChangeCopyWith on EventOverrideChange {
  /// Returns a callable class that can be used as follows: `instanceOfEventOverrideChange.copyWith(...)` or like so:`instanceOfEventOverrideChange.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$EventOverrideChangeCWProxy get copyWith =>
      _$EventOverrideChangeCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EventOverrideChange _$EventOverrideChangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('EventOverrideChange', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['entity', 'id', 'rev', 'deleted']);
      final val = EventOverrideChange(
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$EventOverrideChangeEntityEnumEnumMap, v),
        ),
        id: $checkedConvert('id', (v) => v as String),
        rev: $checkedConvert('rev', (v) => (v as num).toInt()),
        deleted: $checkedConvert('deleted', (v) => v as bool),
        data: $checkedConvert(
          'data',
          (v) => v == null
              ? null
              : EventOverride.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$EventOverrideChangeToJson(
  EventOverrideChange instance,
) => <String, dynamic>{
  'entity': _$EventOverrideChangeEntityEnumEnumMap[instance.entity]!,
  'id': instance.id,
  'rev': instance.rev,
  'deleted': instance.deleted,
  'data': ?instance.data?.toJson(),
};

const _$EventOverrideChangeEntityEnumEnumMap = {
  EventOverrideChangeEntityEnum.eventOverride: 'event_override',
};
