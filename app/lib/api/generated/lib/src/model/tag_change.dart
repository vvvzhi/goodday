//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/tag.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'tag_change.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class TagChange {
  /// Returns a new [TagChange] instance.
  TagChange({

    required  this.entity,

    required  this.id,

    required  this.rev,

    required  this.deleted,

     this.data,
  });

  @JsonKey(
    
    name: r'entity',
    required: true,
    includeIfNull: false,
  )


  final TagChangeEntityEnum entity;



  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



      /// 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。 
          // minimum: 1
  @JsonKey(
    
    name: r'rev',
    required: true,
    includeIfNull: false,
  )


  final int rev;



  @JsonKey(
    
    name: r'deleted',
    required: true,
    includeIfNull: false,
  )


  final bool deleted;



  @JsonKey(
    
    name: r'data',
    required: false,
    includeIfNull: false,
  )


  final Tag? data;





    @override
    bool operator ==(Object other) => identical(this, other) || other is TagChange &&
      other.entity == entity &&
      other.id == id &&
      other.rev == rev &&
      other.deleted == deleted &&
      other.data == data;

    @override
    int get hashCode =>
        entity.hashCode +
        id.hashCode +
        rev.hashCode +
        deleted.hashCode +
        (data == null ? 0 : data.hashCode);

  factory TagChange.fromJson(Map<String, dynamic> json) => _$TagChangeFromJson(json);

  Map<String, dynamic> toJson() => _$TagChangeToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}


enum TagChangeEntityEnum {
@JsonValue(r'tag')
tag(r'tag');

const TagChangeEntityEnum(this.value);

final String value;

@override
String toString() => value;
}


