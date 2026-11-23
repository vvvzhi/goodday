//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'patch_me_request.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class PatchMeRequest {
  /// Returns a new [PatchMeRequest] instance.
  PatchMeRequest({

     this.displayName,

     this.defaultTimezone,
  });

  @JsonKey(
    
    name: r'displayName',
    required: false,
    includeIfNull: false,
  )


  final String? displayName;



      /// IANA timezone name, e.g. `Europe/Berlin`
  @JsonKey(
    
    name: r'defaultTimezone',
    required: false,
    includeIfNull: false,
  )


  final String? defaultTimezone;





    @override
    bool operator ==(Object other) => identical(this, other) || other is PatchMeRequest &&
      other.displayName == displayName &&
      other.defaultTimezone == defaultTimezone;

    @override
    int get hashCode =>
        (displayName == null ? 0 : displayName.hashCode) +
        defaultTimezone.hashCode;

  factory PatchMeRequest.fromJson(Map<String, dynamic> json) => _$PatchMeRequestFromJson(json);

  Map<String, dynamic> toJson() => _$PatchMeRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

