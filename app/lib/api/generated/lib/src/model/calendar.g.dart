// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calendar.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$CalendarCWProxy {
  Calendar id(String id);

  Calendar name(String name);

  Calendar color(String color);

  Calendar sortOrder(int sortOrder);

  Calendar isVisible(bool isVisible);

  Calendar isDefault(bool isDefault);

  Calendar createdAt(int createdAt);

  Calendar updatedAt(int updatedAt);

  Calendar deletedAt(int? deletedAt);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Calendar(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Calendar(...).copyWith(id: 12, name: "My name")
  /// ````
  Calendar call({
    String id,
    String name,
    String color,
    int sortOrder,
    bool isVisible,
    bool isDefault,
    int createdAt,
    int updatedAt,
    int? deletedAt,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfCalendar.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfCalendar.copyWith.fieldName(...)`
class _$CalendarCWProxyImpl implements _$CalendarCWProxy {
  const _$CalendarCWProxyImpl(this._value);

  final Calendar _value;

  @override
  Calendar id(String id) => this(id: id);

  @override
  Calendar name(String name) => this(name: name);

  @override
  Calendar color(String color) => this(color: color);

  @override
  Calendar sortOrder(int sortOrder) => this(sortOrder: sortOrder);

  @override
  Calendar isVisible(bool isVisible) => this(isVisible: isVisible);

  @override
  Calendar isDefault(bool isDefault) => this(isDefault: isDefault);

  @override
  Calendar createdAt(int createdAt) => this(createdAt: createdAt);

  @override
  Calendar updatedAt(int updatedAt) => this(updatedAt: updatedAt);

  @override
  Calendar deletedAt(int? deletedAt) => this(deletedAt: deletedAt);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Calendar(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Calendar(...).copyWith(id: 12, name: "My name")
  /// ````
  Calendar call({
    Object? id = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? color = const $CopyWithPlaceholder(),
    Object? sortOrder = const $CopyWithPlaceholder(),
    Object? isVisible = const $CopyWithPlaceholder(),
    Object? isDefault = const $CopyWithPlaceholder(),
    Object? createdAt = const $CopyWithPlaceholder(),
    Object? updatedAt = const $CopyWithPlaceholder(),
    Object? deletedAt = const $CopyWithPlaceholder(),
  }) {
    return Calendar(
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      name: name == const $CopyWithPlaceholder()
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      color: color == const $CopyWithPlaceholder()
          ? _value.color
          // ignore: cast_nullable_to_non_nullable
          : color as String,
      sortOrder: sortOrder == const $CopyWithPlaceholder()
          ? _value.sortOrder
          // ignore: cast_nullable_to_non_nullable
          : sortOrder as int,
      isVisible: isVisible == const $CopyWithPlaceholder()
          ? _value.isVisible
          // ignore: cast_nullable_to_non_nullable
          : isVisible as bool,
      isDefault: isDefault == const $CopyWithPlaceholder()
          ? _value.isDefault
          // ignore: cast_nullable_to_non_nullable
          : isDefault as bool,
      createdAt: createdAt == const $CopyWithPlaceholder()
          ? _value.createdAt
          // ignore: cast_nullable_to_non_nullable
          : createdAt as int,
      updatedAt: updatedAt == const $CopyWithPlaceholder()
          ? _value.updatedAt
          // ignore: cast_nullable_to_non_nullable
          : updatedAt as int,
      deletedAt: deletedAt == const $CopyWithPlaceholder()
          ? _value.deletedAt
          // ignore: cast_nullable_to_non_nullable
          : deletedAt as int?,
    );
  }
}

extension $CalendarCopyWith on Calendar {
  /// Returns a callable class that can be used as follows: `instanceOfCalendar.copyWith(...)` or like so:`instanceOfCalendar.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$CalendarCWProxy get copyWith => _$CalendarCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Calendar _$CalendarFromJson(Map<String, dynamic> json) =>
    $checkedCreate('Calendar', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const [
          'id',
          'name',
          'color',
          'sortOrder',
          'isVisible',
          'isDefault',
          'createdAt',
          'updatedAt',
        ],
      );
      final val = Calendar(
        id: $checkedConvert('id', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String),
        color: $checkedConvert('color', (v) => v as String),
        sortOrder: $checkedConvert('sortOrder', (v) => (v as num).toInt()),
        isVisible: $checkedConvert('isVisible', (v) => v as bool),
        isDefault: $checkedConvert('isDefault', (v) => v as bool),
        createdAt: $checkedConvert('createdAt', (v) => (v as num).toInt()),
        updatedAt: $checkedConvert('updatedAt', (v) => (v as num).toInt()),
        deletedAt: $checkedConvert('deletedAt', (v) => (v as num?)?.toInt()),
      );
      return val;
    });

Map<String, dynamic> _$CalendarToJson(Calendar instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'color': instance.color,
  'sortOrder': instance.sortOrder,
  'isVisible': instance.isVisible,
  'isDefault': instance.isDefault,
  'createdAt': instance.createdAt,
  'updatedAt': instance.updatedAt,
  'deletedAt': ?instance.deletedAt,
};
