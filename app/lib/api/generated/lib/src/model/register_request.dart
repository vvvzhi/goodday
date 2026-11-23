//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/device_registration.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'register_request.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class RegisterRequest {
  /// Returns a new [RegisterRequest] instance.
  RegisterRequest({

    required  this.email,

    required  this.password,

    required  this.device,

     this.defaultTimezone,
  });

  @JsonKey(
    
    name: r'email',
    required: true,
    includeIfNull: false,
  )


  final String email;



  @JsonKey(
    
    name: r'password',
    required: true,
    includeIfNull: false,
  )


  final String password;



  @JsonKey(
    
    name: r'device',
    required: true,
    includeIfNull: false,
  )


  final DeviceRegistration device;



      /// IANA timezone name, e.g. `Europe/Berlin`
  @JsonKey(
    
    name: r'defaultTimezone',
    required: false,
    includeIfNull: false,
  )


  final String? defaultTimezone;





    @override
    bool operator ==(Object other) => identical(this, other) || other is RegisterRequest &&
      other.email == email &&
      other.password == password &&
      other.device == device &&
      other.defaultTimezone == defaultTimezone;

    @override
    int get hashCode =>
        email.hashCode +
        password.hashCode +
        device.hashCode +
        defaultTimezone.hashCode;

  factory RegisterRequest.fromJson(Map<String, dynamic> json) => _$RegisterRequestFromJson(json);

  Map<String, dynamic> toJson() => _$RegisterRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

