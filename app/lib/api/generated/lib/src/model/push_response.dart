//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/sync_op_result.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'push_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class PushResponse {
  /// Returns a new [PushResponse] instance.
  PushResponse({

    required  this.cursor,

    required  this.serverTime,

    required  this.committed,

    required  this.results,
  });

      /// 处理完后该用户的 rev 水位（客户端可据此判断是否还有别处写入）
          // minimum: 0
  @JsonKey(
    
    name: r'cursor',
    required: true,
    includeIfNull: false,
  )


  final int cursor;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'serverTime',
    required: true,
    includeIfNull: false,
  )


  final int serverTime;



      /// 是否落盘。只有 `atomic: true` 且存在未应用的 op 时才会是 `false`， 此时**没有任何行被写入**（rev 区间可能已被烧掉，属正常）。非原子请求恒为 `true`。 
  @JsonKey(
    
    name: r'committed',
    required: true,
    includeIfNull: false,
  )


  final bool committed;



  @JsonKey(
    
    name: r'results',
    required: true,
    includeIfNull: false,
  )


  final List<SyncOpResult> results;





    @override
    bool operator ==(Object other) => identical(this, other) || other is PushResponse &&
      other.cursor == cursor &&
      other.serverTime == serverTime &&
      other.committed == committed &&
      other.results == results;

    @override
    int get hashCode =>
        cursor.hashCode +
        serverTime.hashCode +
        committed.hashCode +
        results.hashCode;

  factory PushResponse.fromJson(Map<String, dynamic> json) => _$PushResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PushResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

