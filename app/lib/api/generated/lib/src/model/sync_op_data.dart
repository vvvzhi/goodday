//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:goodday_api/src/model/reminder.dart';
import 'package:goodday_api/src/model/event.dart';
import 'package:goodday_api/src/model/tag.dart';
import 'package:goodday_api/src/model/calendar.dart';
import 'package:goodday_api/src/model/event_override.dart';
import 'package:goodday_api/src/model/event_status.dart';
import 'package:goodday_api/src/model/override_kind.dart';
import 'package:copy_with_extension/copy_with_extension.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sync_op_data.g.dart';


@CopyWith()
@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class SyncOpData {
  /// Returns a new [SyncOpData] instance.
  SyncOpData({

    required  this.id,

    required  this.name,

    required  this.color,

    required  this.sortOrder,

    required  this.isVisible,

    required  this.isDefault,

    required  this.createdAt,

    required  this.updatedAt,

    required  this.calendarId,

    required  this.title,

    required  this.startUtc,

    required  this.endUtc,

    required  this.timezone,

    required  this.isAllDay,

    required  this.tagIds,

    required  this.reminders,

    required  this.status,

    required  this.eventId,

    required  this.occurrenceStartUtc,

    required  this.kind,

     this.deletedAt,

     this.description,

     this.location,

     this.allDayStartDate,

     this.allDayEndDate,

     this.rrule,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'name',
    required: true,
    includeIfNull: false,
  )


  final String name;



  @JsonKey(
    
    name: r'color',
    required: true,
    includeIfNull: false,
  )


  final String color;



          // minimum: -10000
          // maximum: 10000
  @JsonKey(
    
    name: r'sortOrder',
    required: true,
    includeIfNull: false,
  )


  final int sortOrder;



  @JsonKey(
    
    name: r'isVisible',
    required: true,
    includeIfNull: false,
  )


  final bool isVisible;



  @JsonKey(
    
    name: r'isDefault',
    required: true,
    includeIfNull: false,
  )


  final bool isDefault;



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
    
    name: r'calendarId',
    required: true,
    includeIfNull: false,
  )


  final String calendarId;



  @JsonKey(
    
    name: r'title',
    required: true,
    includeIfNull: false,
  )


  final String title;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'startUtc',
    required: true,
    includeIfNull: false,
  )


  final int startUtc;



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'endUtc',
    required: true,
    includeIfNull: false,
  )


  final int endUtc;



      /// IANA timezone name, e.g. `Europe/Berlin`
  @JsonKey(
    
    name: r'timezone',
    required: true,
    includeIfNull: false,
  )


  final String timezone;



  @JsonKey(
    
    name: r'isAllDay',
    required: true,
    includeIfNull: false,
  )


  final bool isAllDay;



  @JsonKey(
    
    name: r'tagIds',
    required: true,
    includeIfNull: false,
  )


  final List<String> tagIds;



  @JsonKey(
    
    name: r'reminders',
    required: true,
    includeIfNull: false,
  )


  final List<Reminder> reminders;



  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  )


  final EventStatus status;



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



      /// UTC epoch milliseconds
          // minimum: 0
  @JsonKey(
    
    name: r'deletedAt',
    required: false,
    includeIfNull: false,
  )


  final int? deletedAt;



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



      /// RFC5545 RRULE only — no `DTSTART:`, no `EXDATE`, no line folding. 例：`FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20261231T235959Z`。 服务端只做白名单/长度校验，不解析语义、不展开。 拒绝：`FREQ=SECONDLY`、`FREQ=MINUTELY`、`COUNT` > 5000。 
  @JsonKey(
    
    name: r'rrule',
    required: false,
    includeIfNull: false,
  )


  final String? rrule;





    @override
    bool operator ==(Object other) => identical(this, other) || other is SyncOpData &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.sortOrder == sortOrder &&
      other.isVisible == isVisible &&
      other.isDefault == isDefault &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.calendarId == calendarId &&
      other.title == title &&
      other.startUtc == startUtc &&
      other.endUtc == endUtc &&
      other.timezone == timezone &&
      other.isAllDay == isAllDay &&
      other.tagIds == tagIds &&
      other.reminders == reminders &&
      other.status == status &&
      other.eventId == eventId &&
      other.occurrenceStartUtc == occurrenceStartUtc &&
      other.kind == kind &&
      other.deletedAt == deletedAt &&
      other.description == description &&
      other.location == location &&
      other.allDayStartDate == allDayStartDate &&
      other.allDayEndDate == allDayEndDate &&
      other.rrule == rrule;

    @override
    int get hashCode =>
        id.hashCode +
        name.hashCode +
        color.hashCode +
        sortOrder.hashCode +
        isVisible.hashCode +
        isDefault.hashCode +
        createdAt.hashCode +
        updatedAt.hashCode +
        calendarId.hashCode +
        title.hashCode +
        startUtc.hashCode +
        endUtc.hashCode +
        timezone.hashCode +
        isAllDay.hashCode +
        tagIds.hashCode +
        reminders.hashCode +
        status.hashCode +
        eventId.hashCode +
        occurrenceStartUtc.hashCode +
        kind.hashCode +
        deletedAt.hashCode +
        description.hashCode +
        location.hashCode +
        allDayStartDate.hashCode +
        allDayEndDate.hashCode +
        rrule.hashCode;

  factory SyncOpData.fromJson(Map<String, dynamic> json) => _$SyncOpDataFromJson(json);

  Map<String, dynamic> toJson() => _$SyncOpDataToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

