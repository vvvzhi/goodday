// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patch_me_request.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$PatchMeRequestCWProxy {
  PatchMeRequest displayName(String? displayName);

  PatchMeRequest defaultTimezone(String? defaultTimezone);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PatchMeRequest(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PatchMeRequest(...).copyWith(id: 12, name: "My name")
  /// ````
  PatchMeRequest call({String? displayName, String? defaultTimezone});
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfPatchMeRequest.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfPatchMeRequest.copyWith.fieldName(...)`
class _$PatchMeRequestCWProxyImpl implements _$PatchMeRequestCWProxy {
  const _$PatchMeRequestCWProxyImpl(this._value);

  final PatchMeRequest _value;

  @override
  PatchMeRequest displayName(String? displayName) =>
      this(displayName: displayName);

  @override
  PatchMeRequest defaultTimezone(String? defaultTimezone) =>
      this(defaultTimezone: defaultTimezone);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PatchMeRequest(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PatchMeRequest(...).copyWith(id: 12, name: "My name")
  /// ````
  PatchMeRequest call({
    Object? displayName = const $CopyWithPlaceholder(),
    Object? defaultTimezone = const $CopyWithPlaceholder(),
  }) {
    return PatchMeRequest(
      displayName: displayName == const $CopyWithPlaceholder()
          ? _value.displayName
          // ignore: cast_nullable_to_non_nullable
          : displayName as String?,
      defaultTimezone: defaultTimezone == const $CopyWithPlaceholder()
          ? _value.defaultTimezone
          // ignore: cast_nullable_to_non_nullable
          : defaultTimezone as String?,
    );
  }
}

extension $PatchMeRequestCopyWith on PatchMeRequest {
  /// Returns a callable class that can be used as follows: `instanceOfPatchMeRequest.copyWith(...)` or like so:`instanceOfPatchMeRequest.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$PatchMeRequestCWProxy get copyWith => _$PatchMeRequestCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PatchMeRequest _$PatchMeRequestFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PatchMeRequest', json, ($checkedConvert) {
      final val = PatchMeRequest(
        displayName: $checkedConvert('displayName', (v) => v as String?),
        defaultTimezone: $checkedConvert(
          'defaultTimezone',
          (v) => v as String?,
        ),
      );
      return val;
    });

Map<String, dynamic> _$PatchMeRequestToJson(PatchMeRequest instance) =>
    <String, dynamic>{
      'displayName': ?instance.displayName,
      'defaultTimezone': ?instance.defaultTimezone,
    };
