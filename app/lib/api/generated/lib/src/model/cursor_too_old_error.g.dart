// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cursor_too_old_error.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$CursorTooOldErrorCWProxy {
  CursorTooOldError code(CursorTooOldErrorCodeEnum code);

  CursorTooOldError message(String message);

  CursorTooOldError oldestAvailableRev(int oldestAvailableRev);

  CursorTooOldError details(Map<String, Object>? details);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `CursorTooOldError(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// CursorTooOldError(...).copyWith(id: 12, name: "My name")
  /// ````
  CursorTooOldError call({
    CursorTooOldErrorCodeEnum code,
    String message,
    int oldestAvailableRev,
    Map<String, Object>? details,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfCursorTooOldError.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfCursorTooOldError.copyWith.fieldName(...)`
class _$CursorTooOldErrorCWProxyImpl implements _$CursorTooOldErrorCWProxy {
  const _$CursorTooOldErrorCWProxyImpl(this._value);

  final CursorTooOldError _value;

  @override
  CursorTooOldError code(CursorTooOldErrorCodeEnum code) => this(code: code);

  @override
  CursorTooOldError message(String message) => this(message: message);

  @override
  CursorTooOldError oldestAvailableRev(int oldestAvailableRev) =>
      this(oldestAvailableRev: oldestAvailableRev);

  @override
  CursorTooOldError details(Map<String, Object>? details) =>
      this(details: details);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `CursorTooOldError(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// CursorTooOldError(...).copyWith(id: 12, name: "My name")
  /// ````
  CursorTooOldError call({
    Object? code = const $CopyWithPlaceholder(),
    Object? message = const $CopyWithPlaceholder(),
    Object? oldestAvailableRev = const $CopyWithPlaceholder(),
    Object? details = const $CopyWithPlaceholder(),
  }) {
    return CursorTooOldError(
      code: code == const $CopyWithPlaceholder()
          ? _value.code
          // ignore: cast_nullable_to_non_nullable
          : code as CursorTooOldErrorCodeEnum,
      message: message == const $CopyWithPlaceholder()
          ? _value.message
          // ignore: cast_nullable_to_non_nullable
          : message as String,
      oldestAvailableRev: oldestAvailableRev == const $CopyWithPlaceholder()
          ? _value.oldestAvailableRev
          // ignore: cast_nullable_to_non_nullable
          : oldestAvailableRev as int,
      details: details == const $CopyWithPlaceholder()
          ? _value.details
          // ignore: cast_nullable_to_non_nullable
          : details as Map<String, Object>?,
    );
  }
}

extension $CursorTooOldErrorCopyWith on CursorTooOldError {
  /// Returns a callable class that can be used as follows: `instanceOfCursorTooOldError.copyWith(...)` or like so:`instanceOfCursorTooOldError.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$CursorTooOldErrorCWProxy get copyWith =>
      _$CursorTooOldErrorCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CursorTooOldError _$CursorTooOldErrorFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CursorTooOldError', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const ['code', 'message', 'oldestAvailableRev'],
      );
      final val = CursorTooOldError(
        code: $checkedConvert(
          'code',
          (v) => $enumDecode(_$CursorTooOldErrorCodeEnumEnumMap, v),
        ),
        message: $checkedConvert('message', (v) => v as String),
        oldestAvailableRev: $checkedConvert(
          'oldestAvailableRev',
          (v) => (v as num).toInt(),
        ),
        details: $checkedConvert(
          'details',
          (v) => (v as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as Object),
          ),
        ),
      );
      return val;
    });

Map<String, dynamic> _$CursorTooOldErrorToJson(CursorTooOldError instance) =>
    <String, dynamic>{
      'code': _$CursorTooOldErrorCodeEnumEnumMap[instance.code]!,
      'message': instance.message,
      'oldestAvailableRev': instance.oldestAvailableRev,
      'details': ?instance.details,
    };

const _$CursorTooOldErrorCodeEnumEnumMap = {
  CursorTooOldErrorCodeEnum.badRequest: 'bad_request',
  CursorTooOldErrorCodeEnum.unauthorized: 'unauthorized',
  CursorTooOldErrorCodeEnum.tokenExpired: 'token_expired',
  CursorTooOldErrorCodeEnum.tokenInvalid: 'token_invalid',
  CursorTooOldErrorCodeEnum.tokenRevoked: 'token_revoked',
  CursorTooOldErrorCodeEnum.forbidden: 'forbidden',
  CursorTooOldErrorCodeEnum.notFound: 'not_found',
  CursorTooOldErrorCodeEnum.conflict: 'conflict',
  CursorTooOldErrorCodeEnum.deviceLimitExceeded: 'device_limit_exceeded',
  CursorTooOldErrorCodeEnum.cursorTooOld: 'cursor_too_old',
  CursorTooOldErrorCodeEnum.payloadTooLarge: 'payload_too_large',
  CursorTooOldErrorCodeEnum.rruleRejected: 'rrule_rejected',
  CursorTooOldErrorCodeEnum.internal: 'internal',
};
