// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'error.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$ErrorCWProxy {
  Error code(ErrorCodeEnum code);

  Error message(String message);

  Error details(Map<String, Object>? details);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Error(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Error(...).copyWith(id: 12, name: "My name")
  /// ````
  Error call({
    ErrorCodeEnum code,
    String message,
    Map<String, Object>? details,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfError.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfError.copyWith.fieldName(...)`
class _$ErrorCWProxyImpl implements _$ErrorCWProxy {
  const _$ErrorCWProxyImpl(this._value);

  final Error _value;

  @override
  Error code(ErrorCodeEnum code) => this(code: code);

  @override
  Error message(String message) => this(message: message);

  @override
  Error details(Map<String, Object>? details) => this(details: details);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Error(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Error(...).copyWith(id: 12, name: "My name")
  /// ````
  Error call({
    Object? code = const $CopyWithPlaceholder(),
    Object? message = const $CopyWithPlaceholder(),
    Object? details = const $CopyWithPlaceholder(),
  }) {
    return Error(
      code: code == const $CopyWithPlaceholder()
          ? _value.code
          // ignore: cast_nullable_to_non_nullable
          : code as ErrorCodeEnum,
      message: message == const $CopyWithPlaceholder()
          ? _value.message
          // ignore: cast_nullable_to_non_nullable
          : message as String,
      details: details == const $CopyWithPlaceholder()
          ? _value.details
          // ignore: cast_nullable_to_non_nullable
          : details as Map<String, Object>?,
    );
  }
}

extension $ErrorCopyWith on Error {
  /// Returns a callable class that can be used as follows: `instanceOfError.copyWith(...)` or like so:`instanceOfError.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$ErrorCWProxy get copyWith => _$ErrorCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Error _$ErrorFromJson(Map<String, dynamic> json) =>
    $checkedCreate('Error', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['code', 'message']);
      final val = Error(
        code: $checkedConvert(
          'code',
          (v) => $enumDecode(_$ErrorCodeEnumEnumMap, v),
        ),
        message: $checkedConvert('message', (v) => v as String),
        details: $checkedConvert(
          'details',
          (v) => (v as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as Object),
          ),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ErrorToJson(Error instance) => <String, dynamic>{
  'code': _$ErrorCodeEnumEnumMap[instance.code]!,
  'message': instance.message,
  'details': ?instance.details,
};

const _$ErrorCodeEnumEnumMap = {
  ErrorCodeEnum.badRequest: 'bad_request',
  ErrorCodeEnum.unauthorized: 'unauthorized',
  ErrorCodeEnum.tokenExpired: 'token_expired',
  ErrorCodeEnum.tokenInvalid: 'token_invalid',
  ErrorCodeEnum.tokenRevoked: 'token_revoked',
  ErrorCodeEnum.forbidden: 'forbidden',
  ErrorCodeEnum.notFound: 'not_found',
  ErrorCodeEnum.conflict: 'conflict',
  ErrorCodeEnum.deviceLimitExceeded: 'device_limit_exceeded',
  ErrorCodeEnum.cursorTooOld: 'cursor_too_old',
  ErrorCodeEnum.payloadTooLarge: 'payload_too_large',
  ErrorCodeEnum.rruleRejected: 'rrule_rejected',
  ErrorCodeEnum.internal: 'internal',
};
