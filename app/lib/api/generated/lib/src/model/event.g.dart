// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event.dart';

// **************************************************************************
// CopyWithGenerator
// **************************************************************************

abstract class _$EventCWProxy {
  Event id(String id);

  Event calendarId(String calendarId);

  Event title(String title);

  Event startUtc(int startUtc);

  Event endUtc(int endUtc);

  Event timezone(String timezone);

  Event isAllDay(bool isAllDay);

  Event tagIds(List<String> tagIds);

  Event reminders(List<Reminder> reminders);

  Event status(EventStatus status);

  Event createdAt(int createdAt);

  Event updatedAt(int updatedAt);

  Event description(String? description);

  Event location(String? location);

  Event allDayStartDate(String? allDayStartDate);

  Event allDayEndDate(String? allDayEndDate);

  Event rrule(String? rrule);

  Event deletedAt(int? deletedAt);

  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Event(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Event(...).copyWith(id: 12, name: "My name")
  /// ````
  Event call({
    String id,
    String calendarId,
    String title,
    int startUtc,
    int endUtc,
    String timezone,
    bool isAllDay,
    List<String> tagIds,
    List<Reminder> reminders,
    EventStatus status,
    int createdAt,
    int updatedAt,
    String? description,
    String? location,
    String? allDayStartDate,
    String? allDayEndDate,
    String? rrule,
    int? deletedAt,
  });
}

/// Proxy class for `copyWith` functionality. This is a callable class and can be used as follows: `instanceOfEvent.copyWith(...)`. Additionally contains functions for specific fields e.g. `instanceOfEvent.copyWith.fieldName(...)`
class _$EventCWProxyImpl implements _$EventCWProxy {
  const _$EventCWProxyImpl(this._value);

  final Event _value;

  @override
  Event id(String id) => this(id: id);

  @override
  Event calendarId(String calendarId) => this(calendarId: calendarId);

  @override
  Event title(String title) => this(title: title);

  @override
  Event startUtc(int startUtc) => this(startUtc: startUtc);

  @override
  Event endUtc(int endUtc) => this(endUtc: endUtc);

  @override
  Event timezone(String timezone) => this(timezone: timezone);

  @override
  Event isAllDay(bool isAllDay) => this(isAllDay: isAllDay);

  @override
  Event tagIds(List<String> tagIds) => this(tagIds: tagIds);

  @override
  Event reminders(List<Reminder> reminders) => this(reminders: reminders);

  @override
  Event status(EventStatus status) => this(status: status);

  @override
  Event createdAt(int createdAt) => this(createdAt: createdAt);

  @override
  Event updatedAt(int updatedAt) => this(updatedAt: updatedAt);

  @override
  Event description(String? description) => this(description: description);

  @override
  Event location(String? location) => this(location: location);

  @override
  Event allDayStartDate(String? allDayStartDate) =>
      this(allDayStartDate: allDayStartDate);

  @override
  Event allDayEndDate(String? allDayEndDate) =>
      this(allDayEndDate: allDayEndDate);

  @override
  Event rrule(String? rrule) => this(rrule: rrule);

  @override
  Event deletedAt(int? deletedAt) => this(deletedAt: deletedAt);

  @override
  /// This function **does support** nullification of nullable fields. All `null` values passed to `non-nullable` fields will be ignored. You can also use `Event(...).copyWith.fieldName(...)` to override fields one at a time with nullification support.
  ///
  /// Usage
  /// ```dart
  /// Event(...).copyWith(id: 12, name: "My name")
  /// ````
  Event call({
    Object? id = const $CopyWithPlaceholder(),
    Object? calendarId = const $CopyWithPlaceholder(),
    Object? title = const $CopyWithPlaceholder(),
    Object? startUtc = const $CopyWithPlaceholder(),
    Object? endUtc = const $CopyWithPlaceholder(),
    Object? timezone = const $CopyWithPlaceholder(),
    Object? isAllDay = const $CopyWithPlaceholder(),
    Object? tagIds = const $CopyWithPlaceholder(),
    Object? reminders = const $CopyWithPlaceholder(),
    Object? status = const $CopyWithPlaceholder(),
    Object? createdAt = const $CopyWithPlaceholder(),
    Object? updatedAt = const $CopyWithPlaceholder(),
    Object? description = const $CopyWithPlaceholder(),
    Object? location = const $CopyWithPlaceholder(),
    Object? allDayStartDate = const $CopyWithPlaceholder(),
    Object? allDayEndDate = const $CopyWithPlaceholder(),
    Object? rrule = const $CopyWithPlaceholder(),
    Object? deletedAt = const $CopyWithPlaceholder(),
  }) {
    return Event(
      id: id == const $CopyWithPlaceholder()
          ? _value.id
          // ignore: cast_nullable_to_non_nullable
          : id as String,
      calendarId: calendarId == const $CopyWithPlaceholder()
          ? _value.calendarId
          // ignore: cast_nullable_to_non_nullable
          : calendarId as String,
      title: title == const $CopyWithPlaceholder()
          ? _value.title
          // ignore: cast_nullable_to_non_nullable
          : title as String,
      startUtc: startUtc == const $CopyWithPlaceholder()
          ? _value.startUtc
          // ignore: cast_nullable_to_non_nullable
          : startUtc as int,
      endUtc: endUtc == const $CopyWithPlaceholder()
          ? _value.endUtc
          // ignore: cast_nullable_to_non_nullable
          : endUtc as int,
      timezone: timezone == const $CopyWithPlaceholder()
          ? _value.timezone
          // ignore: cast_nullable_to_non_nullable
          : timezone as String,
      isAllDay: isAllDay == const $CopyWithPlaceholder()
          ? _value.isAllDay
          // ignore: cast_nullable_to_non_nullable
          : isAllDay as bool,
      tagIds: tagIds == const $CopyWithPlaceholder()
          ? _value.tagIds
          // ignore: cast_nullable_to_non_nullable
          : tagIds as List<String>,
      reminders: reminders == const $CopyWithPlaceholder()
          ? _value.reminders
          // ignore: cast_nullable_to_non_nullable
          : reminders as List<Reminder>,
      status: status == const $CopyWithPlaceholder()
          ? _value.status
          // ignore: cast_nullable_to_non_nullable
          : status as EventStatus,
      createdAt: createdAt == const $CopyWithPlaceholder()
          ? _value.createdAt
          // ignore: cast_nullable_to_non_nullable
          : createdAt as int,
      updatedAt: updatedAt == const $CopyWithPlaceholder()
          ? _value.updatedAt
          // ignore: cast_nullable_to_non_nullable
          : updatedAt as int,
      description: description == const $CopyWithPlaceholder()
          ? _value.description
          // ignore: cast_nullable_to_non_nullable
          : description as String?,
      location: location == const $CopyWithPlaceholder()
          ? _value.location
          // ignore: cast_nullable_to_non_nullable
          : location as String?,
      allDayStartDate: allDayStartDate == const $CopyWithPlaceholder()
          ? _value.allDayStartDate
          // ignore: cast_nullable_to_non_nullable
          : allDayStartDate as String?,
      allDayEndDate: allDayEndDate == const $CopyWithPlaceholder()
          ? _value.allDayEndDate
          // ignore: cast_nullable_to_non_nullable
          : allDayEndDate as String?,
      rrule: rrule == const $CopyWithPlaceholder()
          ? _value.rrule
          // ignore: cast_nullable_to_non_nullable
          : rrule as String?,
      deletedAt: deletedAt == const $CopyWithPlaceholder()
          ? _value.deletedAt
          // ignore: cast_nullable_to_non_nullable
          : deletedAt as int?,
    );
  }
}

extension $EventCopyWith on Event {
  /// Returns a callable class that can be used as follows: `instanceOfEvent.copyWith(...)` or like so:`instanceOfEvent.copyWith.fieldName(...)`.
  // ignore: library_private_types_in_public_api
  _$EventCWProxy get copyWith => _$EventCWProxyImpl(this);
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Event _$EventFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Event',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const [
        'id',
        'calendarId',
        'title',
        'startUtc',
        'endUtc',
        'timezone',
        'isAllDay',
        'tagIds',
        'reminders',
        'status',
        'createdAt',
        'updatedAt',
      ],
    );
    final val = Event(
      id: $checkedConvert('id', (v) => v as String),
      calendarId: $checkedConvert('calendarId', (v) => v as String),
      title: $checkedConvert('title', (v) => v as String),
      startUtc: $checkedConvert('startUtc', (v) => (v as num).toInt()),
      endUtc: $checkedConvert('endUtc', (v) => (v as num).toInt()),
      timezone: $checkedConvert('timezone', (v) => v as String),
      isAllDay: $checkedConvert('isAllDay', (v) => v as bool),
      tagIds: $checkedConvert(
        'tagIds',
        (v) => (v as List<dynamic>).map((e) => e as String).toList(),
      ),
      reminders: $checkedConvert(
        'reminders',
        (v) => (v as List<dynamic>)
            .map((e) => Reminder.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(_$EventStatusEnumMap, v),
      ),
      createdAt: $checkedConvert('createdAt', (v) => (v as num).toInt()),
      updatedAt: $checkedConvert('updatedAt', (v) => (v as num).toInt()),
      description: $checkedConvert('description', (v) => v as String?),
      location: $checkedConvert('location', (v) => v as String?),
      allDayStartDate: $checkedConvert('allDayStartDate', (v) => v as String?),
      allDayEndDate: $checkedConvert('allDayEndDate', (v) => v as String?),
      rrule: $checkedConvert('rrule', (v) => v as String?),
      deletedAt: $checkedConvert('deletedAt', (v) => (v as num?)?.toInt()),
    );
    return val;
  },
);

Map<String, dynamic> _$EventToJson(Event instance) => <String, dynamic>{
  'id': instance.id,
  'calendarId': instance.calendarId,
  'title': instance.title,
  'startUtc': instance.startUtc,
  'endUtc': instance.endUtc,
  'timezone': instance.timezone,
  'isAllDay': instance.isAllDay,
  'tagIds': instance.tagIds,
  'reminders': instance.reminders.map((e) => e.toJson()).toList(),
  'status': _$EventStatusEnumMap[instance.status]!,
  'createdAt': instance.createdAt,
  'updatedAt': instance.updatedAt,
  'description': ?instance.description,
  'location': ?instance.location,
  'allDayStartDate': ?instance.allDayStartDate,
  'allDayEndDate': ?instance.allDayEndDate,
  'rrule': ?instance.rrule,
  'deletedAt': ?instance.deletedAt,
};

const _$EventStatusEnumMap = {
  EventStatus.confirmed: 'confirmed',
  EventStatus.tentative: 'tentative',
  EventStatus.cancelled: 'cancelled',
};
