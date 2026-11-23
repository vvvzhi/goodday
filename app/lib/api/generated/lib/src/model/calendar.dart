//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'calendar.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Calendar {
  /// Returns a new [Calendar] instance.
  Calendar({

    required  this.id,

    required  this.name,

    required  this.color,

    required  this.sortOrder,

    required  this.isVisible,

    required  this.isDefault,

    required  this.createdAt,

    required  this.updatedAt,

     this.deletedAt,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'name',
    required: true,
    includeIfNull: false,
  )


  final String name;



  @JsonKey(
    
    name: r'color',
    required: true,
    includeIfNull: false,
  )


  final String color;



          // minimum: -10000
          // maximum: 10000
  @JsonKey(
    
    name: r'sortOrder',
    required: true,
    includeIfNull: false,
  )


  final int sortOrder;



  @JsonKey(
    
    name: r'isVisible',
    required: true,
    includeIfNull: false,
  )


  final bool isVisible;



  @JsonKey(
    
    name: r'isDefault',
    required: true,
    includeIfNull: false,
  )


  final bool isDefault;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'createdAt',
    required: true,
    includeIfNull: false,
  )


  final int createdAt;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'updatedAt',
    required: true,
    includeIfNull: false,
  )


  final int updatedAt;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'deletedAt',
    required: false,
    includeIfNull: false,
  )


  final int? deletedAt;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Calendar &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.sortOrder == sortOrder &&
      other.isVisible == isVisible &&
      other.isDefault == isDefault &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

    @override
    int get hashCode =>
        id.hashCode +
        name.hashCode +
        color.hashCode +
        sortOrder.hashCode +
        isVisible.hashCode +
        isDefault.hashCode +
        createdAt.hashCode +
        updatedAt.hashCode +
        deletedAt.hashCode;

  factory Calendar.fromJson(Map<String, dynamic> json) => _$CalendarFromJson(json);

  Map<String, dynamic> toJson() => _$CalendarToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

