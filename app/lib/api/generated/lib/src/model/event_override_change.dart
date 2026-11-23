//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/event_override.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_override_change.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class EventOverrideChange {
  /// Returns a new [EventOverrideChange] instance.
  EventOverrideChange({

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


  final EventOverrideChangeEntityEnum entity;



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


  final EventOverride? data;





    @override
    bool operator ==(Object other) => identical(this, other) || other is EventOverrideChange &&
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

  factory EventOverrideChange.fromJson(Map<String, dynamic> json) => _$EventOverrideChangeFromJson(json);

  Map<String, dynamic> toJson() => _$EventOverrideChangeToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}


enum EventOverrideChangeEntityEnum {
@JsonValue(r'event_override')
eventOverride(r'event_override');

const EventOverrideChangeEntityEnum(this.value);

final String value;

@override
String toString() => value;
}


