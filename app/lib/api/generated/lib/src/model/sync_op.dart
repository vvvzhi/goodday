//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/sync_op_data.dart';
import 'package:goodday_api/src/model/sync_op_kind.dart';
import 'package:goodday_api/src/model/entity_type.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sync_op.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class SyncOp {
  /// Returns a new [SyncOp] instance.
  SyncOp({

    required  this.clientOpId,

    required  this.entity,

    required  this.op,

    required  this.id,

    required  this.baseRev,

    required  this.clientUpdatedAt,

     this.data,
  });

      /// 客户端生成的幂等键，uuidv7；30 天内重放返回 duplicate
  @JsonKey(
    
    name: r'clientOpId',
    required: true,
    includeIfNull: false,
  )


  final String clientOpId;



  @JsonKey(
    
    name: r'entity',
    required: true,
    includeIfNull: false,
  )


  final EntityType entity;



  @JsonKey(
    
    name: r'op',
    required: true,
    includeIfNull: false,
  )


  final SyncOpKind op;



  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



      /// 客户端所知的该行当前 rev。新建时传 `null`（若 id 已存在则 conflict）。 与 `entity` 类型无关，针对具体 id。 
          // minimum: 1
  @JsonKey(
    
    name: r'baseRev',
    required: true,
    includeIfNull: true,
  )


  final int? baseRev;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'clientUpdatedAt',
    required: true,
    includeIfNull: false,
  )


  final int clientUpdatedAt;



  @JsonKey(
    
    name: r'data',
    required: false,
    includeIfNull: false,
  )


  final SyncOpData? data;





    @override
    bool operator ==(Object other) => identical(this, other) || other is SyncOp &&
      other.clientOpId == clientOpId &&
      other.entity == entity &&
      other.op == op &&
      other.id == id &&
      other.baseRev == baseRev &&
      other.clientUpdatedAt == clientUpdatedAt &&
      other.data == data;

    @override
    int get hashCode =>
        clientOpId.hashCode +
        entity.hashCode +
        op.hashCode +
        id.hashCode +
        (baseRev == null ? 0 : baseRev.hashCode) +
        clientUpdatedAt.hashCode +
        (data == null ? 0 : data.hashCode);

  factory SyncOp.fromJson(Map<String, dynamic> json) => _$SyncOpFromJson(json);

  Map<String, dynamic> toJson() => _$SyncOpToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

