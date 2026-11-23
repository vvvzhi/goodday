//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/event.dart';
import 'package:goodday_api/src/model/event_override.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'get_event200_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class GetEvent200Response {
  /// Returns a new [GetEvent200Response] instance.
  GetEvent200Response({

    required  this.event,

    required  this.overrides,
  });

  @JsonKey(
    
    name: r'event',
    required: true,
    includeIfNull: false,
  )


  final Event event;



  @JsonKey(
    
    name: r'overrides',
    required: true,
    includeIfNull: false,
  )


  final List<EventOverride> overrides;





    @override
    bool operator ==(Object other) => identical(this, other) || other is GetEvent200Response &&
      other.event == event &&
      other.overrides == overrides;

    @override
    int get hashCode =>
        event.hashCode +
        overrides.hashCode;

  factory GetEvent200Response.fromJson(Map<String, dynamic> json) => _$GetEvent200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$GetEvent200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

