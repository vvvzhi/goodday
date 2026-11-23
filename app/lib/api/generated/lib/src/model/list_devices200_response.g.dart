// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'list_devices200_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ListDevices200ResponseCWProxy {
  ListDevices200Response devices(List<Device> devices);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `ListDevices200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// ListDevices200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  ListDevices200Response call({List<Device> devices});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfListDevices200Response.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfListDevices200Response.copyWith.fieldName(...)`
class _$ListDevices200ResponseCWProxyImpl
    implements _$ListDevices200ResponseCWProxy {
  const _$ListDevices200ResponseCWProxyImpl(this._value);

  final ListDevices200Response _value;

  @override
  ListDevices200Response devices(List<Device> devices) =>
      this(devices: devices);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `ListDevices200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// ListDevices200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  ListDevices200Response call({
    Object? devices = const $CopyWithPlaceholder(),
  }) {
    return ListDevices200Response(
      devices: devices == const $CopyWithPlaceholder()
          ? _value.devices
          // ignore: cast_nullable_to_non_nullable
          : devices as List<Device>,
    );
  }
}

extension $ListDevices200ResponseCopyWith on ListDevices200Response {
  /// Returns a callable class that can be used as follows: `instanceOfListDevices200Response.copyWith(...)` or like so:`instanceOfListDevices200Response.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ListDevices200ResponseCWProxy get copyWith =>
      _$ListDevices200ResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ListDevices200Response _$ListDevices200ResponseFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('ListDevices200Response', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['devices']);
  final val = ListDevices200Response(
    devices: $checkedConvert(
      'devices',
      (v) => (v as List<dynamic>)
          .map((e) => Device.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
  );
  return val;
});

Map<String, dynamic> _$ListDevices200ResponseToJson(
  ListDevices200Response instance,
) => <String, dynamic>{
  'devices': instance.devices.map((e) => e.toJson()).toList(),
};
