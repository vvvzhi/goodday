// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pull_response.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$PullResponseCWProxy {
  PullResponse nextCursor(int nextCursor);

  PullResponse hasMore(bool hasMore);

  PullResponse oldestAvailableRev(int oldestAvailableRev);

  PullResponse serverTime(int serverTime);

  PullResponse changes(List<Change> changes);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PullResponse(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PullResponse(...).copyWith(id: 12, name: "My name")
  /// ````
  PullResponse call({
    int nextCursor,
    bool hasMore,
    int oldestAvailableRev,
    int serverTime,
    List<Change> changes,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfPullResponse.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfPullResponse.copyWith.fieldName(...)`
class _$PullResponseCWProxyImpl implements _$PullResponseCWProxy {
  const _$PullResponseCWProxyImpl(this._value);

  final PullResponse _value;

  @override
  PullResponse nextCursor(int nextCursor) => this(nextCursor: nextCursor);

  @override
  PullResponse hasMore(bool hasMore) => this(hasMore: hasMore);

  @override
  PullResponse oldestAvailableRev(int oldestAvailableRev) =>
      this(oldestAvailableRev: oldestAvailableRev);

  @override
  PullResponse serverTime(int serverTime) => this(serverTime: serverTime);

  @override
  PullResponse changes(List<Change> changes) => this(changes: changes);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `PullResponse(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// PullResponse(...).copyWith(id: 12, name: "My name")
  /// ````
  PullResponse call({
    Object? nextCursor = const $CopyWithPlaceholder(),
    Object? hasMore = const $CopyWithPlaceholder(),
    Object? oldestAvailableRev = const $CopyWithPlaceholder(),
    Object? serverTime = const $CopyWithPlaceholder(),
    Object? changes = const $CopyWithPlaceholder(),
  }) {
    return PullResponse(
      nextCursor: nextCursor == const $CopyWithPlaceholder()
          ? _value.nextCursor
          // ignore: cast_nullable_to_non_nullable
          : nextCursor as int,
      hasMore: hasMore == const $CopyWithPlaceholder()
          ? _value.hasMore
          // ignore: cast_nullable_to_non_nullable
          : hasMore as bool,
      oldestAvailableRev: oldestAvailableRev == const $CopyWithPlaceholder()
          ? _value.oldestAvailableRev
          // ignore: cast_nullable_to_non_nullable
          : oldestAvailableRev as int,
      serverTime: serverTime == const $CopyWithPlaceholder()
          ? _value.serverTime
          // ignore: cast_nullable_to_non_nullable
          : serverTime as int,
      changes: changes == const $CopyWithPlaceholder()
          ? _value.changes
          // ignore: cast_nullable_to_non_nullable
          : changes as List<Change>,
    );
  }
}

extension $PullResponseCopyWith on PullResponse {
  /// Returns a callable class that can be used as follows: `instanceOfPullResponse.copyWith(...)` or like so:`instanceOfPullResponse.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$PullResponseCWProxy get copyWith => _$PullResponseCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PullResponse _$PullResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('PullResponse', json, ($checkedConvert) {
      $checkKeys(
        json,
        requiredKeys: const [
          'nextCursor',
          'hasMore',
          'oldestAvailableRev',
          'serverTime',
          'changes',
        ],
      );
      final val = PullResponse(
        nextCursor: $checkedConvert('nextCursor', (v) => (v as num).toInt()),
        hasMore: $checkedConvert('hasMore', (v) => v as bool),
        oldestAvailableRev: $checkedConvert(
          'oldestAvailableRev',
          (v) => (v as num).toInt(),
        ),
        serverTime: $checkedConvert('serverTime', (v) => (v as num).toInt()),
        changes: $checkedConvert(
          'changes',
          (v) => (v as List<dynamic>)
              .map((e) => Change.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$PullResponseToJson(PullResponse instance) =>
    <String, dynamic>{
      'nextCursor': instance.nextCursor,
      'hasMore': instance.hasMore,
      'oldestAvailableRev': instance.oldestAvailableRev,
      'serverTime': instance.serverTime,
      'changes': instance.changes.map((e) => e.toJson()).toList(),
    };
