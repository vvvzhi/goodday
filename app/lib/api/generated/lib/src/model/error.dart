//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'error.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Error {
  /// Returns a new [Error] instance.
  Error({

    required  this.code,

    required  this.message,

     this.details,
  });

  @JsonKey(
    
    name: r'code',
    required: true,
    includeIfNull: false,
  )


  final ErrorCodeEnum code;



  @JsonKey(
    
    name: r'message',
    required: true,
    includeIfNull: false,
  )


  final String message;



  @JsonKey(
    
    name: r'details',
    required: false,
    includeIfNull: false,
  )


  final Map<String, Object>? details;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Error &&
      other.code == code &&
      other.message == message &&
      other.details == details;

    @override
    int get hashCode =>
        code.hashCode +
        message.hashCode +
        details.hashCode;

  factory Error.fromJson(Map<String, dynamic> json) => _$ErrorFromJson(json);

  Map<String, dynamic> toJson() => _$ErrorToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}


enum ErrorCodeEnum {
@JsonValue(r'bad_request')
badRequest(r'bad_request'),
@JsonValue(r'unauthorized')
unauthorized(r'unauthorized'),
@JsonValue(r'token_expired')
tokenExpired(r'token_expired'),
@JsonValue(r'token_invalid')
tokenInvalid(r'token_invalid'),
@JsonValue(r'token_revoked')
tokenRevoked(r'token_revoked'),
@JsonValue(r'forbidden')
forbidden(r'forbidden'),
@JsonValue(r'not_found')
notFound(r'not_found'),
@JsonValue(r'conflict')
conflict(r'conflict'),
@JsonValue(r'device_limit_exceeded')
deviceLimitExceeded(r'device_limit_exceeded'),
@JsonValue(r'cursor_too_old')
cursorTooOld(r'cursor_too_old'),
@JsonValue(r'payload_too_large')
payloadTooLarge(r'payload_too_large'),
@JsonValue(r'rrule_rejected')
rruleRejected(r'rrule_rejected'),
@JsonValue(r'internal')
internal(r'internal');

const ErrorCodeEnum(this.value);

final String value;

@override
String toString() => value;
}


