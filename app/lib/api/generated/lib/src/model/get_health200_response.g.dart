// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_health200_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$GetHealth200ResponseCWProxy {
  GetHealth200Response status(GetHealth200ResponseStatusEnum status);

  GetHealth200Response serverTime(int serverTime);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `GetHealth200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// GetHealth200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  GetHealth200Response call({
    GetHealth200ResponseStatusEnum status,
    int serverTime,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfGetHealth200Response.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfGetHealth200Response.copyWith.fieldName(...)`
class _$GetHealth200ResponseCWProxyImpl
    implements _$GetHealth200ResponseCWProxy {
  const _$GetHealth200ResponseCWProxyImpl(this._value);

  final GetHealth200Response _value;

  @override
  GetHealth200Response status(GetHealth200ResponseStatusEnum status) =>
      this(status: status);

  @override
  GetHealth200Response serverTime(int serverTime) =>
      this(serverTime: serverTime);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `GetHealth200Response(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// GetHealth200Response(...).copyWith(id: 12, name: "My name")
  /// ````
  GetHealth200Response call({
    Object? status = const $CopyWithPlaceholder(),
    Object? serverTime = const $CopyWithPlaceholder(),
  }) {
    return GetHealth200Response(
      status: status == const $CopyWithPlaceholder()
          ? _value.status
          // ignore: cast_nullable_to_non_nullable
          : status as GetHealth200ResponseStatusEnum,
      serverTime: serverTime == const $CopyWithPlaceholder()
          ? _value.serverTime
          // ignore: cast_nullable_to_non_nullable
          : serverTime as int,
    );
  }
}

extension $GetHealth200ResponseCopyWith on GetHealth200Response {
  /// Returns a callable class that can be used as follows: `instanceOfGetHealth200Response.copyWith(...)` or like so:`instanceOfGetHealth200Response.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$GetHealth200ResponseCWProxy get copyWith =>
      _$GetHealth200ResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetHealth200Response _$GetHealth200ResponseFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('GetHealth200Response', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['status', 'serverTime']);
  final val = GetHealth200Response(
    status: $checkedConvert(
      'status',
      (v) => $enumDecode(_$GetHealth200ResponseStatusEnumEnumMap, v),
    ),
    serverTime: $checkedConvert('serverTime', (v) => (v as num).toInt()),
  );
  return val;
});

Map<String, dynamic> _$GetHealth200ResponseToJson(
  GetHealth200Response instance,
) => <String, dynamic>{
  'status': _$GetHealth200ResponseStatusEnumEnumMap[instance.status]!,
  'serverTime': instance.serverTime,
};

const _$GetHealth200ResponseStatusEnumEnumMap = {
  GetHealth200ResponseStatusEnum.ok: 'ok',
};
