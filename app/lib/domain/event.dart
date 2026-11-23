import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import 'entity_types.dart';
import 'json.dart';
import 'reminder.dart';

const ListEquality<String> _stringListEquality = ListEquality<String>();
const ListEquality<Reminder> _reminderListEquality = ListEquality<Reminder>();

/// 事件（服务端 `Event`）：单次事件与重复系列 master 共用。
///
/// * `rrule != null` → 重复系列 master，展开锚点是 [timezone] 的墙上时间；
/// * `isAllDay` → 以 [allDayStartDate] / [allDayEndDate]（右开）为准，
///   [startUtc] / [endUtc] 只是派生范围，用于排序与区间查询。
///
/// **所有 `*Utc` 字段都是 UTC 毫秒**，禁止把本地时间写进来。
@immutable
class Event {
  const Event({
    required this.id,
    required this.calendarId,
    required this.title,
    required this.startUtc,
    required this.endUtc,
    required this.timezone,
    required this.isAllDay,
    required this.tagIds,
    required this.reminders,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.location,
    this.allDayStartDate,
    this.allDayEndDate,
    this.rrule,
    this.deletedAt,
  }) : assert(startUtc >= 0, 'startUtc must be UTC epoch millis'),
       assert(endUtc >= startUtc, 'endUtc must be >= startUtc');

  factory Event.fromJson(Map<String, Object?> json) {
    return Event(
      id: readString(json, 'id'),
      calendarId: readString(json, 'calendarId'),
      title: readString(json, 'title'),
      description: readStringOrNull(json, 'description'),
      location: readStringOrNull(json, 'location'),
      startUtc: readInt(json, 'startUtc'),
      endUtc: readInt(json, 'endUtc'),
      timezone: readString(json, 'timezone'),
      isAllDay: readBool(json, 'isAllDay'),
      allDayStartDate: readStringOrNull(json, 'allDayStartDate'),
      allDayEndDate: readStringOrNull(json, 'allDayEndDate'),
      rrule: readStringOrNull(json, 'rrule'),
      tagIds: readStringList(json, 'tagIds'),
      reminders: readObjectList(
        json,
        'reminders',
      ).map(Reminder.fromJson).toList(growable: false),
      status: EventStatus.fromWire(readString(json, 'status')),
      createdAt: readInt(json, 'createdAt'),
      updatedAt: readInt(json, 'updatedAt'),
      deletedAt: readIntOrNull(json, 'deletedAt'),
    );
  }

  final String id;
  final String calendarId;
  final String title;
  final String? description;
  final String? location;

  /// UTC 毫秒。
  final int startUtc;
  final int endUtc;

  /// IANA 时区名，展开重复规则时使用。
  final String timezone;
  final bool isAllDay;

  /// `YYYY-MM-DD`，右开区间的起点。
  final String? allDayStartDate;

  /// `YYYY-MM-DD`，右开区间的终点。
  final String? allDayEndDate;

  /// RFC5545 RRULE（无 `DTSTART:` / `EXDATE:`）；null 表示单次事件。
  final String? rrule;

  final List<String> tagIds;
  final List<Reminder> reminders;
  final EventStatus status;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isRecurring => rrule != null;
  bool get isDeleted => deletedAt != null;
  int get durationMillis => endUtc - startUtc;

  /// 推送 payload。`eventPayloadSchema` 是 strict，允许的字段集合就在这里。
  Map<String, Object?> toWireJson() => <String, Object?>{
    'id': id,
    'calendarId': calendarId,
    'title': title,
    'description': description,
    'location': location,
    'startUtc': startUtc,
    'endUtc': endUtc,
    'timezone': timezone,
    'isAllDay': isAllDay,
    'allDayStartDate': allDayStartDate,
    'allDayEndDate': allDayEndDate,
    'rrule': rrule,
    'tagIds': tagIds,
    'reminders': reminders
        .map((Reminder r) => r.toJson())
        .toList(growable: false),
    'status': status.wireName,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  Event copyWith({
    String? id,
    String? calendarId,
    String? title,
    String? description,
    bool clearDescription = false,
    String? location,
    bool clearLocation = false,
    int? startUtc,
    int? endUtc,
    String? timezone,
    bool? isAllDay,
    String? allDayStartDate,
    String? allDayEndDate,
    bool clearAllDayDates = false,
    String? rrule,
    bool clearRrule = false,
    List<String>? tagIds,
    List<Reminder>? reminders,
    EventStatus? status,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Event(
      id: id ?? this.id,
      calendarId: calendarId ?? this.calendarId,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      location: clearLocation ? null : (location ?? this.location),
      startUtc: startUtc ?? this.startUtc,
      endUtc: endUtc ?? this.endUtc,
      timezone: timezone ?? this.timezone,
      isAllDay: isAllDay ?? this.isAllDay,
      allDayStartDate: clearAllDayDates
          ? null
          : (allDayStartDate ?? this.allDayStartDate),
      allDayEndDate: clearAllDayDates
          ? null
          : (allDayEndDate ?? this.allDayEndDate),
      rrule: clearRrule ? null : (rrule ?? this.rrule),
      tagIds: tagIds ?? this.tagIds,
      reminders: reminders ?? this.reminders,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Event &&
      other.id == id &&
      other.calendarId == calendarId &&
      other.title == title &&
      other.description == description &&
      other.location == location &&
      other.startUtc == startUtc &&
      other.endUtc == endUtc &&
      other.timezone == timezone &&
      other.isAllDay == isAllDay &&
      other.allDayStartDate == allDayStartDate &&
      other.allDayEndDate == allDayEndDate &&
      other.rrule == rrule &&
      _stringListEquality.equals(other.tagIds, tagIds) &&
      _reminderListEquality.equals(other.reminders, reminders) &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    calendarId,
    title,
    description,
    location,
    startUtc,
    endUtc,
    timezone,
    isAllDay,
    allDayStartDate,
    allDayEndDate,
    rrule,
    _stringListEquality.hash(tagIds),
    _reminderListEquality.hash(reminders),
    status,
    createdAt,
    updatedAt,
    deletedAt,
  );

  @override
  String toString() => 'Event($id, "$title", rrule=$rrule)';
}
