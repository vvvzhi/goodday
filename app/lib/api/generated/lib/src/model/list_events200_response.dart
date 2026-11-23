//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/event.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'list_events200_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class ListEvents200Response {
  /// Returns a new [ListEvents200Response] instance.
  ListEvents200Response({

    required  this.events,
  });

  @JsonKey(
    
    name: r'events',
    required: true,
    includeIfNull: false,
  )


  final List<Event> events;





    @override
    bool operator ==(Object other) => identical(this, other) || other is ListEvents200Response &&
      other.events == events;

    @override
    int get hashCode =>
        events.hashCode;

  factory ListEvents200Response.fromJson(Map<String, dynamic> json) => _$ListEvents200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$ListEvents200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

