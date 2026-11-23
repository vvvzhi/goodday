// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calendar_change.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$CalendarChangeCWProxy {
  CalendarChange entity(CalendarChangeEntityEnum entity);

  CalendarChange id(String id);

  CalendarChange rev(int rev);

  CalendarChange deleted(bool deleted);

  CalendarChange data(Calendar? data);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `CalendarChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// CalendarChange(...).copyWith(id: 12, name: "My name")
  /// ````
  CalendarChange call({
    CalendarChangeEntityEnum entity,
    String id,
    int rev,
    bool deleted,
    Calendar? data,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfCalendarChange.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfCalendarChange.copyWith.fieldName(...)`
class _$CalendarChangeCWProxyImpl implements _$CalendarChangeCWProxy {
  const _$CalendarChangeCWProxyImpl(this._value);

  final CalendarChange _value;

  @override
  CalendarChange entity(CalendarChangeEntityEnum entity) =>
      this(entity: entity);

  @override
  CalendarChange id(String id) => this(id: id);

  @override
  CalendarChange rev(int rev) => this(rev: rev);

  @override
  CalendarChange deleted(bool deleted) => this(deleted: deleted);

  @override
  CalendarChange data(Calendar? data) => this(data: data);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `CalendarChange(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// CalendarChange(...).copyWith(id: 12, name: "My name")
  /// ````
  CalendarChange call({
    Object? entity = const $CopyWithPlaceholder(),
    Object? id = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? deleted = const $CopyWithPlaceholder(),
    Object? data = const $CopyWithPlaceholder(),
  }) {
    return CalendarChange(
      entity: entity == const $CopyWithPlaceholder()
          ? _value.entity
          // ignore: cast_nullable_to_non_nullable
          : entity as CalendarChangeEntityEnum,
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
          : data as Calendar?,
    );
  }
}

extension $CalendarChangeCopyWith on CalendarChange {
  /// Returns a callable class that can be used as follows: `instanceOfCalendarChange.copyWith(...)` or like so:`instanceOfCalendarChange.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$CalendarChangeCWProxy get copyWith => _$CalendarChangeCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CalendarChange _$CalendarChangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CalendarChange', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['entity', 'id', 'rev', 'deleted']);
      final val = CalendarChange(
        entity: $checkedConvert(
          'entity',
          (v) => $enumDecode(_$CalendarChangeEntityEnumEnumMap, v),
        ),
        id: $checkedConvert('id', (v) => v as String),
        rev: $checkedConvert('rev', (v) => (v as num).toInt()),
        deleted: $checkedConvert('deleted', (v) => v as bool),
        data: $checkedConvert(
          'data',
          (v) =>
              v == null ? null : Calendar.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$CalendarChangeToJson(CalendarChange instance) =>
    <String, dynamic>{
      'entity': _$CalendarChangeEntityEnumEnumMap[instance.entity]!,
      'id': instance.id,
      'rev': instance.rev,
      'deleted': instance.deleted,
      'data': ?instance.data?.toJson(),
    };

const _$CalendarChangeEntityEnumEnumMap = {
  CalendarChangeEntityEnum.calendar: 'calendar',
};
