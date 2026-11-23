//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/device.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'list_devices200_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class ListDevices200Response {
  /// Returns a new [ListDevices200Response] instance.
  ListDevices200Response({

    required  this.devices,
  });

  @JsonKey(
    
    name: r'devices',
    required: true,
    includeIfNull: false,
  )


  final List<Device> devices;





    @override
    bool operator ==(Object other) => identical(this, other) || other is ListDevices200Response &&
      other.devices == devices;

    @override
    int get hashCode =>
        devices.hashCode;

  factory ListDevices200Response.fromJson(Map<String, dynamic> json) => _$ListDevices200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$ListDevices200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

