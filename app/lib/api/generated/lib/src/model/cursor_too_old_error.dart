//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'cursor_too_old_error.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class CursorTooOldError {
  /// Returns a new [CursorTooOldError] instance.
  CursorTooOldError({

    required  this.code,

    required  this.message,

    required  this.oldestAvailableRev,

     this.details,
  });

  @JsonKey(
    
    name: r'code',
    required: true,
    includeIfNull: false,
  )


  final CursorTooOldErrorCodeEnum code;



  @JsonKey(
    
    name: r'message',
    required: true,
    includeIfNull: false,
  )


  final String message;



          // minimum: 0
  @JsonKey(
    
    name: r'oldestAvailableRev',
    required: true,
    includeIfNull: false,
  )


  final int oldestAvailableRev;



  @JsonKey(
    
    name: r'details',
    required: false,
    includeIfNull: false,
  )


  final Map<String, Object>? details;





    @override
    bool operator ==(Object other) => identical(this, other) || other is CursorTooOldError &&
      other.code == code &&
      other.message == message &&
      other.oldestAvailableRev == oldestAvailableRev &&
      other.details == details;

    @override
    int get hashCode =>
        code.hashCode +
        message.hashCode +
        oldestAvailableRev.hashCode +
        details.hashCode;

  factory CursorTooOldError.fromJson(Map<String, dynamic> json) => _$CursorTooOldErrorFromJson(json);

  Map<String, dynamic> toJson() => _$CursorTooOldErrorToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}


enum CursorTooOldErrorCodeEnum {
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

const CursorTooOldErrorCodeEnum(this.value);

final String value;

@override
String toString() => value;
}


