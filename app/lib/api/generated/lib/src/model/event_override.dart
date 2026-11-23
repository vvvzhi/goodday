//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/reminder.dart';
import 'package:goodday_api/src/model/override_kind.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_override.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class EventOverride {
  /// Returns a new [EventOverride] instance.
  EventOverride({

    required  this.id,

    required  this.eventId,

    required  this.occurrenceStartUtc,

    required  this.kind,

    required  this.isAllDay,

    required  this.createdAt,

    required  this.updatedAt,

     this.title,

     this.description,

     this.location,

     this.startUtc,

     this.endUtc,

     this.timezone,

     this.allDayStartDate,

     this.allDayEndDate,

     this.reminders,

     this.deletedAt,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



      /// master event id
  @JsonKey(
    
    name: r'eventId',
    required: true,
    includeIfNull: false,
  )


  final String eventId;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'occurrenceStartUtc',
    required: true,
    includeIfNull: false,
  )


  final int occurrenceStartUtc;



  @JsonKey(
    
    name: r'kind',
    required: true,
    includeIfNull: false,
  )


  final OverrideKind kind;



  @JsonKey(
    
    name: r'isAllDay',
    required: true,
    includeIfNull: false,
  )


  final bool isAllDay;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'createdAt',
    required: true,
    includeIfNull: false,
  )


  final int createdAt;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'updatedAt',
    required: true,
    includeIfNull: false,
  )


  final int updatedAt;



  @JsonKey(
    
    name: r'title',
    required: false,
    includeIfNull: false,
  )


  final String? title;



  @JsonKey(
    
    name: r'description',
    required: false,
    includeIfNull: false,
  )


  final String? description;



  @JsonKey(
    
    name: r'location',
    required: false,
    includeIfNull: false,
  )


  final String? location;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'startUtc',
    required: false,
    includeIfNull: false,
  )


  final int? startUtc;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'endUtc',
    required: false,
    includeIfNull: false,
  )


  final int? endUtc;



      /// IANA timezone name, e.g. `Europe/Berlin`
  @JsonKey(
    
    name: r'timezone',
    required: false,
    includeIfNull: false,
  )


  final String? timezone;



      /// Calendar date, `YYYY-MM-DD`
  @JsonKey(
    
    name: r'allDayStartDate',
    required: false,
    includeIfNull: false,
  )


  final String? allDayStartDate;



      /// Calendar date, `YYYY-MM-DD`
  @JsonKey(
    
    name: r'allDayEndDate',
    required: false,
    includeIfNull: false,
  )


  final String? allDayEndDate;



  @JsonKey(
    
    name: r'reminders',
    required: false,
    includeIfNull: false,
  )


  final List<Reminder>? reminders;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'deletedAt',
    required: false,
    includeIfNull: false,
  )


  final int? deletedAt;





    @override
    bool operator ==(Object other) => identical(this, other) || other is EventOverride &&
      other.id == id &&
      other.eventId == eventId &&
      other.occurrenceStartUtc == occurrenceStartUtc &&
      other.kind == kind &&
      other.isAllDay == isAllDay &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.title == title &&
      other.description == description &&
      other.location == location &&
      other.startUtc == startUtc &&
      other.endUtc == endUtc &&
      other.timezone == timezone &&
      other.allDayStartDate == allDayStartDate &&
      other.allDayEndDate == allDayEndDate &&
      other.reminders == reminders &&
      other.deletedAt == deletedAt;

    @override
    int get hashCode =>
        id.hashCode +
        eventId.hashCode +
        occurrenceStartUtc.hashCode +
        kind.hashCode +
        isAllDay.hashCode +
        createdAt.hashCode +
        updatedAt.hashCode +
        (title == null ? 0 : title.hashCode) +
        (description == null ? 0 : description.hashCode) +
        (location == null ? 0 : location.hashCode) +
        startUtc.hashCode +
        endUtc.hashCode +
        timezone.hashCode +
        allDayStartDate.hashCode +
        allDayEndDate.hashCode +
        reminders.hashCode +
        deletedAt.hashCode;

  factory EventOverride.fromJson(Map<String, dynamic> json) => _$EventOverrideFromJson(json);

  Map<String, dynamic> toJson() => _$EventOverrideToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

