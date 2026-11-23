// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_change.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$EventChangeCWProxy {
  EventChange entity(EventChangeEntityEnum entity);

  EventChange id(String id);

  EventChange rev(int rev);

  EventChange deleted(bool deleted);

  EventChange data(Event? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `EventChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// EventChange(...).copyWith(id: 12, name: "My name")
  /// ````
  EventChange call({
    EventChangeEntityEnum entity,
    String id,
    int rev,
    bool deleted,
    Event? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfEventChange.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfEventChange.copyWith.fieldName(...)`
class _$EventChangeCWProxyImpl implements _$EventChangeCWProxy {
  const _$EventChangeCWProxyImpl(this._value);

  final EventChange _value;

  @override
  EventChange entity(EventChangeEntityEnum entity) => this(entity: entity);

  @override
  EventChange id(String id) => this(id: id);

  @override
  EventChange rev(int rev) => this(rev: rev);

  @override
  EventChange deleted(bool deleted) => this(deleted: deleted);

  @override
  EventChange data(Event? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `EventChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// EventChange(...).copyWith(id: 12, name: "My name")
  /// ````
  EventChange call({
    Object? entity = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? deleted = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return EventChange(
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as EventChangeEntityEnum,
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
          : data as Event?,
    );
  }
}

extension $EventChangeCopyWith on EventChange {
  /// Returns a callable class that can be used as follows: `instanceOfEventChange.copyWith(...)` or like so:`instanceOfEventChange.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$EventChangeCWProxy get copyWith => _$EventChangeCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EventChange _$EventChangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('EventChange', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['entity', 'id', 'rev', 'deleted']);
      final val = EventChange(
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$EventChangeEntityEnumEnumMap, v),
        ),
        id: $checkedConvert('id', (v) => v as String),
        rev: $checkedConvert('rev', (v) => (v as num).toInt()),
        deleted: $checkedConvert('deleted', (v) => v as bool),
        data: $checkedConvert(
          'data',
          (v) => v == null ? null : Event.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$EventChangeToJson(EventChange instance) =>
    <String, dynamic>{
      'entity': _$EventChangeEntityEnumEnumMap[instance.entity]!,
      'id': instance.id,
      'rev': instance.rev,
      'deleted': instance.deleted,
      'data': ?instance.data?.toJson(),
    };

const _$EventChangeEntityEnumEnumMap = {EventChangeEntityEnum.event: 'event'};
