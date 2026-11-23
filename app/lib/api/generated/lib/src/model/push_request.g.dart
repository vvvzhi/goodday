// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push_request.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$PushRequestCWProxy {
  PushRequest deviceId(String deviceId);

  PushRequest ops(List<SyncOp> ops);

  PushRequest atomic(bool? atomic);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PushRequest(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PushRequest(...).copyWith(id: 12, name: "My name")
  /// ````
  PushRequest call({String deviceId, List<SyncOp> ops, bool? atomic});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfPushRequest.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfPushRequest.copyWith.fieldName(...)`
class _$PushRequestCWProxyImpl implements _$PushRequestCWProxy {
  const _$PushRequestCWProxyImpl(this._value);

  final PushRequest _value;

  @override
  PushRequest deviceId(String deviceId) => this(deviceId: deviceId);

  @override
  PushRequest ops(List<SyncOp> ops) => this(ops: ops);

  @override
  PushRequest atomic(bool? atomic) => this(atomic: atomic);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PushRequest(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PushRequest(...).copyWith(id: 12, name: "My name")
  /// ````
  PushRequest call({
    Object? deviceId = const $CopyWithPlaceholder(),
    Object? ops = const $CopyWithPlaceholder(),
    Object? atomic = const $CopyWithPlaceholder(),
  }) {
    return PushRequest(
      deviceId: deviceId == const $CopyWithPlaceholder()
          ? _value.deviceId
          // ignore: cast_nullable_to_non_nullable
          : deviceId as String,
      ops: ops == const $CopyWithPlaceholder()
          ? _value.ops
          // ignore: cast_nullable_to_non_nullable
          : ops as List<SyncOp>,
      atomic: atomic == const $CopyWithPlaceholder()
          ? _value.atomic
          // ignore: cast_nullable_to_non_nullable
          : atomic as bool?,
    );
  }
}

extension $PushRequestCopyWith on PushRequest {
  /// Returns a callable class that can be used as follows: `instanceOfPushRequest.copyWith(...)` or like so:`instanceOfPushRequest.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$PushRequestCWProxy get copyWith => _$PushRequestCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PushRequest _$PushRequestFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushRequest', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['deviceId', 'ops']);
      final val = PushRequest(
        deviceId: $checkedConvert('deviceId', (v) => v as String),
        ops: $checkedConvert(
          'ops',
          (v) => (v as List<dynamic>)
              .map((e) => SyncOp.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        atomic: $checkedConvert('atomic', (v) => v as bool? ?? false),
      );
      return val;
    });

Map<String, dynamic> _$PushRequestToJson(PushRequest instance) =>
    <String, dynamic>{
      'deviceId': instance.deviceId,
      'ops': instance.ops.map((e) => e.toJson()).toList(),
      'atomic': ?instance.atomic,
    };
