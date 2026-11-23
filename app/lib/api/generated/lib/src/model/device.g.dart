// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$DeviceCWProxy {
  Device id(String id);

  Device name(String name);

  Device platform(DevicePlatform platform);

  Device lastSeenAt(int lastSeenAt);

  Device createdAt(int createdAt);

  Device appVersion(String? appVersion);

  Device revokedAt(int? revokedAt);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Device(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Device(...).copyWith(id: 12, name: "My name")
  /// ````
  Device call({
    String id,
    String name,
    DevicePlatform platform,
    int lastSeenAt,
    int createdAt,
    String? appVersion,
    int? revokedAt,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfDevice.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfDevice.copyWith.fieldName(...)`
class _$DeviceCWProxyImpl implements _$DeviceCWProxy {
  const _$DeviceCWProxyImpl(this._value);

  final Device _value;

  @override
  Device id(String id) => this(id: id);

  @override
  Device name(String name) => this(name: name);

  @override
  Device platform(DevicePlatform platform) => this(platform: platform);

  @override
  Device lastSeenAt(int lastSeenAt) => this(lastSeenAt: lastSeenAt);

  @override
  Device createdAt(int createdAt) => this(createdAt: createdAt);

  @override
  Device appVersion(String? appVersion) => this(appVersion: appVersion);

  @override
  Device revokedAt(int? revokedAt) => this(revokedAt: revokedAt);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Device(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Device(...).copyWith(id: 12, name: "My name")
  /// ````
  Device call({
    Object? id = const $CopyWithPlaceholder(),
    Object? name = const $CopyWithPlaceholder(),
    Object? platform = const $CopyWithPlaceholder(),
    Object? lastSeenAt = const $CopyWithPlaceholder(),
    Object? createdAt = const $CopyWithPlaceholder(),
    Object? appVersion = const $CopyWithPlaceholder(),
    Object? revokedAt = const $CopyWithPlaceholder(),
  }) {
    return Device(
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      name: name == const $CopyWithPlaceholder()
          ? _value.name
          // ignore: cast_nullable_to_non_nullable
          : name as String,
      platform: platform == const $CopyWithPlaceholder()
          ? _value.platform
          // ignore: cast_nullable_to_non_nullable
          : platform as DevicePlatform,
      lastSeenAt: lastSeenAt == const $CopyWithPlaceholder()
          ? _value.lastSeenAt
          // ignore: cast_nullable_to_non_nullable
          : lastSeenAt as int,
      createdAt: createdAt == const $CopyWithPlaceholder()
          ? _value.createdAt
          // ignore: cast_nullable_to_non_nullable
          : createdAt as int,
      appVersion: appVersion == const $CopyWithPlaceholder()
          ? _value.appVersion
          // ignore: cast_nullable_to_non_nullable
          : appVersion as String?,
      revokedAt: revokedAt == const $CopyWithPlaceholder()
          ? _value.revokedAt
          // ignore: cast_nullable_to_non_nullable
          : revokedAt as int?,
    );
  }
}

extension $DeviceCopyWith on Device {
  /// Returns a callable class that can be used as follows: `instanceOfDevice.copyWith(...)` or like so:`instanceOfDevice.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$DeviceCWProxy get copyWith => _$DeviceCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Device _$DeviceFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Device',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const ['id', 'name', 'platform', 'lastSeenAt', 'createdAt'],
    );
    final val = Device(
      id: $checkedConvert('id', (v) => v as String),
      name: $checkedConvert('name', (v) => v as String),
      platform: $checkedConvert(
        'platform',
        (v) => $enumDecode(_$DevicePlatformEnumMap, v),
      ),
      lastSeenAt: $checkedConvert('lastSeenAt', (v) => (v as num).toInt()),
      createdAt: $checkedConvert('createdAt', (v) => (v as num).toInt()),
      appVersion: $checkedConvert('appVersion', (v) => v as String?),
      revokedAt: $checkedConvert('revokedAt', (v) => (v as num?)?.toInt()),
    );
    return val;
  },
);

Map<String, dynamic> _$DeviceToJson(Device instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'platform': _$DevicePlatformEnumMap[instance.platform]!,
  'lastSeenAt': instance.lastSeenAt,
  'createdAt': instance.createdAt,
  'appVersion': ?instance.appVersion,
  'revokedAt': ?instance.revokedAt,
};

const _$DevicePlatformEnumMap = {
  DevicePlatform.windows: 'windows',
  DevicePlatform.android: 'android',
};
