//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/sync_op_data.dart';
import 'package:goodday_api/src/model/op_status.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sync_op_result.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class SyncOpResult {
  /// Returns a new [SyncOpResult] instance.
  SyncOpResult({

    required  this.clientOpId,

    required  this.status,

     this.rev,

     this.currentRev,

     this.serverDocument,

     this.reason,
  });

  @JsonKey(
    
    name: r'clientOpId',
    required: true,
    includeIfNull: false,
  )


  final String clientOpId;



  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  )


  final OpStatus status;



      /// 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。 
          // minimum: 1
  @JsonKey(
    
    name: r'rev',
    required: false,
    includeIfNull: false,
  )


  final int? rev;



      /// 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。 
          // minimum: 1
  @JsonKey(
    
    name: r'currentRev',
    required: false,
    includeIfNull: false,
  )


  final int? currentRev;



  @JsonKey(
    
    name: r'serverDocument',
    required: false,
    includeIfNull: false,
  )


  final SyncOpData? serverDocument;



      /// rejected 时的人类可读原因，如 `calendar_not_found`
  @JsonKey(
    
    name: r'reason',
    required: false,
    includeIfNull: false,
  )


  final String? reason;





    @override
    bool operator ==(Object other) => identical(this, other) || other is SyncOpResult &&
      other.clientOpId == clientOpId &&
      other.status == status &&
      other.rev == rev &&
      other.currentRev == currentRev &&
      other.serverDocument == serverDocument &&
      other.reason == reason;

    @override
    int get hashCode =>
        clientOpId.hashCode +
        status.hashCode +
        rev.hashCode +
        currentRev.hashCode +
        (serverDocument == null ? 0 : serverDocument.hashCode) +
        (reason == null ? 0 : reason.hashCode);

  factory SyncOpResult.fromJson(Map<String, dynamic> json) => _$SyncOpResultFromJson(json);

  Map<String, dynamic> toJson() => _$SyncOpResultToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

