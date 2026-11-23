//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/change.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'pull_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class PullResponse {
  /// Returns a new [PullResponse] instance.
  PullResponse({

    required  this.nextCursor,

    required  this.hasMore,

    required  this.oldestAvailableRev,

    required  this.serverTime,

    required  this.changes,
  });

      /// 下一页的 `since`。等于本页最后一条变更的 `rev`； `changes` 为空时等于请求传入的 `since`（客户端据此判定\"没有新数据\"）。 
          // minimum: 0
  @JsonKey(
    
    name: r'nextCursor',
    required: true,
    includeIfNull: false,
  )


  final int nextCursor;



  @JsonKey(
    
    name: r'hasMore',
    required: true,
    includeIfNull: false,
  )


  final bool hasMore;



          // minimum: 0
  @JsonKey(
    
    name: r'oldestAvailableRev',
    required: true,
    includeIfNull: false,
  )


  final int oldestAvailableRev;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'serverTime',
    required: true,
    includeIfNull: false,
  )


  final int serverTime;



  @JsonKey(
    
    name: r'changes',
    required: true,
    includeIfNull: false,
  )


  final List<Change> changes;





    @override
    bool operator ==(Object other) => identical(this, other) || other is PullResponse &&
      other.nextCursor == nextCursor &&
      other.hasMore == hasMore &&
      other.oldestAvailableRev == oldestAvailableRev &&
      other.serverTime == serverTime &&
      other.changes == changes;

    @override
    int get hashCode =>
        nextCursor.hashCode +
        hasMore.hashCode +
        oldestAvailableRev.hashCode +
        serverTime.hashCode +
        changes.hashCode;

  factory PullResponse.fromJson(Map<String, dynamic> json) => _$PullResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PullResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

