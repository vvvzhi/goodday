// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_event200_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$GetEvent200ResponseCWProxy {
  GetEvent200Response event(Event event);

  GetEvent200Response overrides(List<EventOverride> overrides);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `GetEvent200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// GetEvent200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  GetEvent200Response call({Event event, List<EventOverride> overrides});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfGetEvent200Response.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfGetEvent200Response.copyWith.fieldName(...)`
class _$GetEvent200ResponseCWProxyImpl implements _$GetEvent200ResponseCWProxy {
  const _$GetEvent200ResponseCWProxyImpl(this._value);

  final GetEvent200Response _value;

  @override
  GetEvent200Response event(Event event) => this(event: event);

  @override
  GetEvent200Response overrides(List<EventOverride> overrides) =>
      this(overrides: overrides);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `GetEvent200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// GetEvent200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  GetEvent200Response call({
    Object? event = const $CopyWithPlaceholder(),
    Object? overrides = const $CopyWithPlaceholder(),
  }) {
    return GetEvent200Response(
      event: event == const $CopyWithPlaceholder()
          ? _value.event
          // ignore: cast_nullable_to_non_nullable
          : event as Event,
      overrides: overrides == const $CopyWithPlaceholder()
          ? _value.overrides
          // ignore: cast_nullable_to_non_nullable
          : overrides as List<EventOverride>,
    );
  }
}

extension $GetEvent200ResponseCopyWith on GetEvent200Response {
  /// Returns a callable class that can be used as follows: `instanceOfGetEvent200Response.copyWith(...)` or like so:`instanceOfGetEvent200Response.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$GetEvent200ResponseCWProxy get copyWith =>
      _$GetEvent200ResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetEvent200Response _$GetEvent200ResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('GetEvent200Response', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['event', 'overrides']);
      final val = GetEvent200Response(
        event: $checkedConvert(
          'event',
          (v) => Event.fromJson(v as Map<String, dynamic>),
        ),
        overrides: $checkedConvert(
          'overrides',
          (v) => (v as List<dynamic>)
              .map((e) => EventOverride.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$GetEvent200ResponseToJson(
  GetEvent200Response instance,
) => <String, dynamic>{
  'event': instance.event.toJson(),
  'overrides': instance.overrides.map((e) => e.toJson()).toList(),
};
