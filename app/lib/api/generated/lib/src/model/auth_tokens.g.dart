// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_tokens.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$AuthTokensCWProxy {
  AuthTokens accessToken(String accessToken);

  AuthTokens refreshToken(String refreshToken);

  AuthTokens accessExpiresAt(int accessExpiresAt);

  AuthTokens refreshExpiresAt(int refreshExpiresAt);

  AuthTokens user(User user);

  AuthTokens device(Device device);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `AuthTokens(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// AuthTokens(...).copyWith(id: 12, name: "My name")
  /// ````
  AuthTokens call({
    String accessToken,
    String refreshToken,
    int accessExpiresAt,
    int refreshExpiresAt,
    User user,
    Device device,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfAuthTokens.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfAuthTokens.copyWith.fieldName(...)`
class _$AuthTokensCWProxyImpl implements _$AuthTokensCWProxy {
  const _$AuthTokensCWProxyImpl(this._value);

  final AuthTokens _value;

  @override
  AuthTokens accessToken(String accessToken) => this(accessToken: accessToken);

  @override
  AuthTokens refreshToken(String refreshToken) =>
      this(refreshToken: refreshToken);

  @override
  AuthTokens accessExpiresAt(int accessExpiresAt) =>
      this(accessExpiresAt: accessExpiresAt);

  @override
  AuthTokens refreshExpiresAt(int refreshExpiresAt) =>
      this(refreshExpiresAt: refreshExpiresAt);

  @override
  AuthTokens user(User user) => this(user: user);

  @override
  AuthTokens device(Device device) => this(device: device);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `AuthTokens(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// AuthTokens(...).copyWith(id: 12, name: "My name")
  /// ````
  AuthTokens call({
    Object? accessToken = const $CopyWithPlaceholder(),
    Object? refreshToken = const $CopyWithPlaceholder(),
    Object? accessExpiresAt = const $CopyWithPlaceholder(),
    Object? refreshExpiresAt = const $CopyWithPlaceholder(),
    Object? user = const $CopyWithPlaceholder(),
    Object? device = const $CopyWithPlaceholder(),
  }) {
    return AuthTokens(
      accessToken: accessToken == const $CopyWithPlaceholder()
          ? _value.accessToken
          // ignore: cast_nullable_to_non_nullable
          : accessToken as String,
      refreshToken: refreshToken == const $CopyWithPlaceholder()
          ? _value.refreshToken
          // ignore: cast_nullable_to_non_nullable
          : refreshToken as String,
      accessExpiresAt: accessExpiresAt == const $CopyWithPlaceholder()
          ? _value.accessExpiresAt
          // ignore: cast_nullable_to_non_nullable
          : accessExpiresAt as int,
      refreshExpiresAt: refreshExpiresAt == const $CopyWithPlaceholder()
          ? _value.refreshExpiresAt
          // ignore: cast_nullable_to_non_nullable
          : refreshExpiresAt as int,
      user: user == const $CopyWithPlaceholder()
          ? _value.user
          // ignore: cast_nullable_to_non_nullable
          : user as User,
      device: device == const $CopyWithPlaceholder()
          ? _value.device
          // ignore: cast_nullable_to_non_nullable
          : device as Device,
    );
  }
}

extension $AuthTokensCopyWith on AuthTokens {
  /// Returns a callable class that can be used as follows: `instanceOfAuthTokens.copyWith(...)` or like so:`instanceOfAuthTokens.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$AuthTokensCWProxy get copyWith => _$AuthTokensCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthTokens _$AuthTokensFromJson(Map<String, dynamic> json) =>
    $checkedCreate('AuthTokens', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const [
          'accessToken',
          'refreshToken',
          'accessExpiresAt',
          'refreshExpiresAt',
          'user',
          'device',
        ],
      );
      final val = AuthTokens(
        accessToken: $checkedConvert('accessToken', (v) => v as String),
        refreshToken: $checkedConvert('refreshToken', (v) => v as String),
        accessExpiresAt: $checkedConvert(
          'accessExpiresAt',
          (v) => (v as num).toInt(),
        ),
        refreshExpiresAt: $checkedConvert(
          'refreshExpiresAt',
          (v) => (v as num).toInt(),
        ),
        user: $checkedConvert(
          'user',
          (v) => User.fromJson(v as Map<String, dynamic>),
        ),
        device: $checkedConvert(
          'device',
          (v) => Device.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$AuthTokensToJson(AuthTokens instance) =>
    <String, dynamic>{
      'accessToken': instance.accessToken,
      'refreshToken': instance.refreshToken,
      'accessExpiresAt': instance.accessExpiresAt,
      'refreshExpiresAt': instance.refreshExpiresAt,
      'user': instance.user.toJson(),
      'device': instance.device.toJson(),
    };
