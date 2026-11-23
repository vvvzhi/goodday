//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/sync_op.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'push_request.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class PushRequest {
  /// Returns a new [PushRequest] instance.
  PushRequest({

    required  this.deviceId,

    required  this.ops,

     this.atomic = false,
  });

  @JsonKey(
    
    name: r'deviceId',
    required: true,
    includeIfNull: false,
  )


  final String deviceId;



  @JsonKey(
    
    name: r'ops',
    required: true,
    includeIfNull: false,
  )


  final List<SyncOp> ops;



      /// `true` = 全有或全无。服务端先做一次冲突预检（按实体类型各 1 条查询，至多 4 条）， 任一 op 命中 conflict/rejected 就**一行都不写**，返回 `committed: false`。 用于\"此次及以后\"拆分这种必须跨行一致的场景。 
  @JsonKey(
    defaultValue: false,
    name: r'atomic',
    required: false,
    includeIfNull: false,
  )


  final bool? atomic;





    @override
    bool operator ==(Object other) => identical(this, other) || other is PushRequest &&
      other.deviceId == deviceId &&
      other.ops == ops &&
      other.atomic == atomic;

    @override
    int get hashCode =>
        deviceId.hashCode +
        ops.hashCode +
        atomic.hashCode;

  factory PushRequest.fromJson(Map<String, dynamic> json) => _$PushRequestFromJson(json);

  Map<String, dynamic> toJson() => _$PushRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

