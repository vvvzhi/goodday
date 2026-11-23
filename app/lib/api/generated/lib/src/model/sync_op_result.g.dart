// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_op_result.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$SyncOpResultCWProxy {
  SyncOpResult clientOpId(String clientOpId);

  SyncOpResult status(OpStatus status);

  SyncOpResult rev(int? rev);

  SyncOpResult currentRev(int? currentRev);

  SyncOpResult serverDocument(SyncOpData? serverDocument);

  SyncOpResult reason(String? reason);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `SyncOpResult(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// SyncOpResult(...).copyWith(id: 12, name: "My name")
  /// ````
  SyncOpResult call({
    String clientOpId,
    OpStatus status,
    int? rev,
    int? currentRev,
    SyncOpData? serverDocument,
    String? reason,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfSyncOpResult.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfSyncOpResult.copyWith.fieldName(...)`
class _$SyncOpResultCWProxyImpl implements _$SyncOpResultCWProxy {
  const _$SyncOpResultCWProxyImpl(this._value);

  final SyncOpResult _value;

  @override
  SyncOpResult clientOpId(String clientOpId) => this(clientOpId: clientOpId);

  @override
  SyncOpResult status(OpStatus status) => this(status: status);

  @override
  SyncOpResult rev(int? rev) => this(rev: rev);

  @override
  SyncOpResult currentRev(int? currentRev) => this(currentRev: currentRev);

  @override
  SyncOpResult serverDocument(SyncOpData? serverDocument) =>
      this(serverDocument: serverDocument);

  @override
  SyncOpResult reason(String? reason) => this(reason: reason);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `SyncOpResult(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// SyncOpResult(...).copyWith(id: 12, name: "My name")
  /// ````
  SyncOpResult call({
    Object? clientOpId = const $CopyWithPlaceholder(),
    Object? status = const $CopyWithPlaceholder(),
    Object? rev = const $CopyWithPlaceholder(),
    Object? currentRev = const $CopyWithPlaceholder(),
    Object? serverDocument = const $CopyWithPlaceholder(),
    Object? reason = const $CopyWithPlaceholder(),
  }) {
    return SyncOpResult(
      clientOpId: clientOpId == const $CopyWithPlaceholder()
          ? _value.clientOpId
          // ignore: cast_nullable_to_non_nullable
          : clientOpId as String,
      status: status == const $CopyWithPlaceholder()
          ? _value.status
          // ignore: cast_nullable_to_non_nullable
          : status as OpStatus,
      rev: rev == const $CopyWithPlaceholder()
          ? _value.rev
          // ignore: cast_nullable_to_non_nullable
          : rev as int?,
      currentRev: currentRev == const $CopyWithPlaceholder()
          ? _value.currentRev
          // ignore: cast_nullable_to_non_nullable
          : currentRev as int?,
      serverDocument: serverDocument == const $CopyWithPlaceholder()
          ? _value.serverDocument
          // ignore: cast_nullable_to_non_nullable
          : serverDocument as SyncOpData?,
      reason: reason == const $CopyWithPlaceholder()
          ? _value.reason
          // ignore: cast_nullable_to_non_nullable
          : reason as String?,
    );
  }
}

extension $SyncOpResultCopyWith on SyncOpResult {
  /// Returns a callable class that can be used as follows: `instanceOfSyncOpResult.copyWith(...)` or like so:`instanceOfSyncOpResult.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$SyncOpResultCWProxy get copyWith => _$SyncOpResultCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncOpResult _$SyncOpResultFromJson(Map<String, dynamic> json) =>
    $checkedCreate('SyncOpResult', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['clientOpId', 'status']);
      final val = SyncOpResult(
        clientOpId: $checkedConvert('clientOpId', (v) => v as String),
        status: $checkedConvert(
          'status',
          (v) => $enumDecode(_$OpStatusEnumMap, v),
        ),
        rev: $checkedConvert('rev', (v) => (v as num?)?.toInt()),
        currentRev: $checkedConvert('currentRev', (v) => (v as num?)?.toInt()),
        serverDocument: $checkedConvert(
          'serverDocument',
          (v) =>
              v == null ? null : SyncOpData.fromJson(v as Map<String, dynamic>),
        ),
        reason: $checkedConvert('reason', (v) => v as String?),
      );
      return val;
    });

Map<String, dynamic> _$SyncOpResultToJson(SyncOpResult instance) =>
    <String, dynamic>{
      'clientOpId': instance.clientOpId,
      'status': _$OpStatusEnumMap[instance.status]!,
      'rev': ?instance.rev,
      'currentRev': ?instance.currentRev,
      'serverDocument': ?instance.serverDocument?.toJson(),
      'reason': ?instance.reason,
    };

const _$OpStatusEnumMap = {
  OpStatus.applied: 'applied',
  OpStatus.duplicate: 'duplicate',
  OpStatus.conflict: 'conflict',
  OpStatus.rejected: 'rejected',
};
