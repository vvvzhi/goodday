//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'reminder.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Reminder {
  /// Returns a new [Reminder] instance.
  Reminder({

    required  this.id,

    required  this.minutesBefore,

    required  this.enabled,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



          // minimum: 0
          // maximum: 40320
  @JsonKey(
    
    name: r'minutesBefore',
    required: true,
    includeIfNull: false,
  )


  final int minutesBefore;



  @JsonKey(
    
    name: r'enabled',
    required: true,
    includeIfNull: false,
  )


  final bool enabled;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Reminder &&
      other.id == id &&
      other.minutesBefore == minutesBefore &&
      other.enabled == enabled;

    @override
    int get hashCode =>
        id.hashCode +
        minutesBefore.hashCode +
        enabled.hashCode;

  factory Reminder.fromJson(Map<String, dynamic> json) => _$ReminderFromJson(json);

  Map<String, dynamic> toJson() => _$ReminderToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

