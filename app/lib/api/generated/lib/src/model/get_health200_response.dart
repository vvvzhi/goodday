//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'get_health200_response.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class GetHealth200Response {
  /// Returns a new [GetHealth200Response] instance.
  GetHealth200Response({

    required  this.status,

    required  this.serverTime,
  });

  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  )


  final GetHealth200ResponseStatusEnum status;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'serverTime',
    required: true,
    includeIfNull: false,
  )


  final int serverTime;





    @override
    bool operator ==(Object other) => identical(this, other) || other is GetHealth200Response &&
      other.status == status &&
      other.serverTime == serverTime;

    @override
    int get hashCode =>
        status.hashCode +
        serverTime.hashCode;

  factory GetHealth200Response.fromJson(Map<String, dynamic> json) => _$GetHealth200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$GetHealth200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}


enum GetHealth200ResponseStatusEnum {
@JsonValue(r'ok')
ok(r'ok');

const GetHealth200ResponseStatusEnum(this.value);

final String value;

@override
String toString() => value;
}


