// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reminder.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ReminderCWProxy {
  Reminder id(String id);

  Reminder minutesBefore(int minutesBefore);

  Reminder enabled(bool enabled);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Reminder(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Reminder(...).copyWith(id: 12, name: "My name")
  /// ````
  Reminder call({String id, int minutesBefore, bool enabled});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfReminder.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfReminder.copyWith.fieldName(...)`
class _$ReminderCWProxyImpl implements _$ReminderCWProxy {
  const _$ReminderCWProxyImpl(this._value);

  final Reminder _value;

  @override
  Reminder id(String id) => this(id: id);

  @override
  Reminder minutesBefore(int minutesBefore) =>
      this(minutesBefore: minutesBefore);

  @override
  Reminder enabled(bool enabled) => this(enabled: enabled);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Reminder(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Reminder(...).copyWith(id: 12, name: "My name")
  /// ````
  Reminder call({
    Object? id = const $CopyWithPlaceholder(),
    Object? minutesBefore = const $CopyWithPlaceholder(),
    Object? enabled = const $CopyWithPlaceholder(),
  }) {
    return Reminder(
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      minutesBefore: minutesBefore == const $CopyWithPlaceholder()
          ? _value.minutesBefore
          // ignore: cast_nullable_to_non_nullable
          : minutesBefore as int,
      enabled: enabled == const $CopyWithPlaceholder()
          ? _value.enabled
          // ignore: cast_nullable_to_non_nullable
          : enabled as bool,
    );
  }
}

extension $ReminderCopyWith on Reminder {
  /// Returns a callable class that can be used as follows: `instanceOfReminder.copyWith(...)` or like so:`instanceOfReminder.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ReminderCWProxy get copyWith => _$ReminderCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Reminder _$ReminderFromJson(Map<String, dynamic> json) =>
    $checkedCreate('Reminder', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['id', 'minutesBefore', 'enabled']);
      final val = Reminder(
        id: $checkedConvert('id', (v) => v as String),
        minutesBefore: $checkedConvert(
          'minutesBefore',
          (v) => (v as num).toInt(),
        ),
        enabled: $checkedConvert('enabled', (v) => v as bool),
      );
      return val;
    });

Map<String, dynamic> _$ReminderToJson(Reminder instance) => <String, dynamic>{
  'id': instance.id,
  'minutesBefore': instance.minutesBefore,
  'enabled': instance.enabled,
};
