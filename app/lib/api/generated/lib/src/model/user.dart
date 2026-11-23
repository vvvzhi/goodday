//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'user.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class User {
  /// Returns a new [User] instance.
  User({

    required  this.id,

    required  this.email,

    required  this.defaultTimezone,

    required  this.createdAt,

     this.displayName,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'email',
    required: true,
    includeIfNull: false,
  )


  final String email;



      /// IANA timezone name, e.g. `Europe/Berlin`
  @JsonKey(
    
    name: r'defaultTimezone',
    required: true,
    includeIfNull: false,
  )


  final String defaultTimezone;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'createdAt',
    required: true,
    includeIfNull: false,
  )


  final int createdAt;



  @JsonKey(
    
    name: r'displayName',
    required: false,
    includeIfNull: false,
  )


  final String? displayName;





    @override
    bool operator ==(Object other) => identical(this, other) || other is User &&
      other.id == id &&
      other.email == email &&
      other.defaultTimezone == defaultTimezone &&
      other.createdAt == createdAt &&
      other.displayName == displayName;

    @override
    int get hashCode =>
        id.hashCode +
        email.hashCode +
        defaultTimezone.hashCode +
        createdAt.hashCode +
        (displayName == null ? 0 : displayName.hashCode);

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  Map<String, dynamic> toJson() => _$UserToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

