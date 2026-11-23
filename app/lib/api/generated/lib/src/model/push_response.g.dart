// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$PushResponseCWProxy {
  PushResponse cursor(int cursor);

  PushResponse serverTime(int serverTime);

  PushResponse committed(bool committed);

  PushResponse results(List<SyncOpResult> results);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PushResponse(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PushResponse(...).copyWith(id: 12, name: "My name")
  /// ````
  PushResponse call({
    int cursor,
    int serverTime,
    bool committed,
    List<SyncOpResult> results,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfPushResponse.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfPushResponse.copyWith.fieldName(...)`
class _$PushResponseCWProxyImpl implements _$PushResponseCWProxy {
  const _$PushResponseCWProxyImpl(this._value);

  final PushResponse _value;

  @override
  PushResponse cursor(int cursor) => this(cursor: cursor);

  @override
  PushResponse serverTime(int serverTime) => this(serverTime: serverTime);

  @override
  PushResponse committed(bool committed) => this(committed: committed);

  @override
  PushResponse results(List<SyncOpResult> results) => this(results: results);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PushResponse(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PushResponse(...).copyWith(id: 12, name: "My name")
  /// ````
  PushResponse call({
    Object? cursor = const $CopyWithPlaceholder(),
    Object? serverTime = const $CopyWithPlaceholder(),
    Object? committed = const $CopyWithPlaceholder(),
    Object? results = const $CopyWithPlaceholder(),
  }) {
    return PushResponse(
      cursor: cursor == const $CopyWithPlaceholder()
          ? _value.cursor
          // ignore: cast_nullable_to_non_nullable
          : cursor as int,
      serverTime: serverTime == const $CopyWithPlaceholder()
          ? _value.serverTime
          // ignore: cast_nullable_to_non_nullable
          : serverTime as int,
      committed: committed == const $CopyWithPlaceholder()
          ? _value.committed
          // ignore: cast_nullable_to_non_nullable
          : committed as bool,
      results: results == const $CopyWithPlaceholder()
          ? _value.results
          // ignore: cast_nullable_to_non_nullable
          : results as List<SyncOpResult>,
    );
  }
}

extension $PushResponseCopyWith on PushResponse {
  /// Returns a callable class that can be used as follows: `instanceOfPushResponse.copyWith(...)` or like so:`instanceOfPushResponse.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$PushResponseCWProxy get copyWith => _$PushResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PushResponse _$PushResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PushResponse', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const ['cursor', 'serverTime', 'committed', 'results'],
      );
      final val = PushResponse(
        cursor: $checkedConvert('cursor', (v) => (v as num).toInt()),
        serverTime: $checkedConvert('serverTime', (v) => (v as num).toInt()),
        committed: $checkedConvert('committed', (v) => v as bool),
        results: $checkedConvert(
          'results',
          (v) => (v as List<dynamic>)
              .map((e) => SyncOpResult.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$PushResponseToJson(PushResponse instance) =>
    <String, dynamic>{
      'cursor': instance.cursor,
      'serverTime': instance.serverTime,
      'committed': instance.committed,
      'results': instance.results.map((e) => e.toJson()).toList(),
    };
