// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'list_events200_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ListEvents200ResponseCWProxy {
  ListEvents200Response events(List<Event> events);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `ListEvents200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// ListEvents200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  ListEvents200Response call({List<Event> events});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfListEvents200Response.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfListEvents200Response.copyWith.fieldName(...)`
class _$ListEvents200ResponseCWProxyImpl
    implements _$ListEvents200ResponseCWProxy {
  const _$ListEvents200ResponseCWProxyImpl(this._value);

  final ListEvents200Response _value;

  @override
  ListEvents200Response events(List<Event> events) => this(events: events);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `ListEvents200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// ListEvents200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  ListEvents200Response call({Object? events = const $CopyWithPlaceholder()}) {
    return ListEvents200Response(
      events: events == const $CopyWithPlaceholder()
          ? _value.events
          // ignore: cast_nullable_to_non_nullable
          : events as List<Event>,
    );
  }
}

extension $ListEvents200ResponseCopyWith on ListEvents200Response {
  /// Returns a callable class that can be used as follows: `instanceOfListEvents200Response.copyWith(...)` or like so:`instanceOfListEvents200Response.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ListEvents200ResponseCWProxy get copyWith =>
      _$ListEvents200ResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ListEvents200Response _$ListEvents200ResponseFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('ListEvents200Response', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['events']);
  final val = ListEvents200Response(
    events: $checkedConvert(
      'events',
      (v) => (v as List<dynamic>)
          .map((e) => Event.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
  );
  return val;
});

Map<String, dynamic> _$ListEvents200ResponseToJson(
  ListEvents200Response instance,
) => <String, dynamic>{
  'events': instance.events.map((e) => e.toJson()).toList(),
};
