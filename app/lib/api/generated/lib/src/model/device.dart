//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/device_platform.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'device.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Device {
  /// Returns a new [Device] instance.
  Device({

    required  this.id,

    required  this.name,

    required  this.platform,

    required  this.lastSeenAt,

    required  this.createdAt,

     this.appVersion,

     this.revokedAt,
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
    
    name: r'platform',
    required: true,
    includeIfNull: false,
  )


  final DevicePlatform platform;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'lastSeenAt',
    required: true,
    includeIfNull: false,
  )


  final int lastSeenAt;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'createdAt',
    required: true,
    includeIfNull: false,
  )


  final int createdAt;



  @JsonKey(
    
    name: r'appVersion',
    required: false,
    includeIfNull: false,
  )


  final String? appVersion;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'revokedAt',
    required: false,
    includeIfNull: false,
  )


  final int? revokedAt;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Device &&
      other.id == id &&
      other.name == name &&
      other.platform == platform &&
      other.lastSeenAt == lastSeenAt &&
      other.createdAt == createdAt &&
      other.appVersion == appVersion &&
      other.revokedAt == revokedAt;

    @override
    int get hashCode =>
        id.hashCode +
        name.hashCode +
        platform.hashCode +
        lastSeenAt.hashCode +
        createdAt.hashCode +
        (appVersion == null ? 0 : appVersion.hashCode) +
        revokedAt.hashCode;

  factory Device.fromJson(Map<String, dynamic> json) => _$DeviceFromJson(json);

  Map<String, dynamic> toJson() => _$DeviceToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

