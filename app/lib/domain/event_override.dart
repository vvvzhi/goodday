import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import 'entity_types.dart';
import 'json.dart';
import 'reminder.dart';

const ListEquality<Reminder> _reminderEquality = ListEquality<Reminder>();

/// 重复系列中**某一次**的例外（服务端 `EventOverride`）。
///
/// 业务键是 `(eventId, occurrenceStartUtc)`：
/// * [OverrideKind.modified] → 该次出现整体替换为这份快照；
/// * [OverrideKind.deleted] → 该次出现被删除（等价 EXDATE）。
///
/// 软删除这条 override 即“恢复主规则”。
@immutable
class EventOverride {
  const EventOverride({
    required this.id,
    required this.eventId,
    required this.occurrenceStartUtc,
    required this.kind,
    required this.isAllDay,
    required this.createdAt,
    required this.updatedAt,
    this.title,
    this.description,
    this.location,
    this.startUtc,
    this.endUtc,
    this.timezone,
    this.allDayStartDate,
    this.allDayEndDate,
    this.reminders = const <Reminder>[],
    this.deletedAt,
  });

  factory EventOverride.fromJson(Map<String, Object?> json) {
    return EventOverride(
      id: readString(json, 'id'),
      eventId: readString(json, 'eventId'),
      occurrenceStartUtc: readInt(json, 'occurrenceStartUtc'),
      kind: OverrideKind.fromWire(readString(json, 'kind')),
      isAllDay: readBool(json, 'isAllDay'),
      title: readStringOrNull(json, 'title'),
      description: readStringOrNull(json, 'description'),
      location: readStringOrNull(json, 'location'),
      startUtc: readIntOrNull(json, 'startUtc'),
      endUtc: readIntOrNull(json, 'endUtc'),
      timezone: readStringOrNull(json, 'timezone'),
      allDayStartDate: readStringOrNull(json, 'allDayStartDate'),
      allDayEndDate: readStringOrNull(json, 'allDayEndDate'),
      reminders: readObjectList(
        json,
        'reminders',
      ).map(Reminder.fromJson).toList(growable: false),
      createdAt: readInt(json, 'createdAt'),
      updatedAt: readInt(json, 'updatedAt'),
      deletedAt: readIntOrNull(json, 'deletedAt'),
    );
  }

  final String id;

  /// 被覆盖的 master event id。
  final String eventId;

  /// RFC5545 RECURRENCE-ID：被替换那一次的**原始**开始时刻（UTC 毫秒）。
  final int occurrenceStartUtc;
  final OverrideKind kind;
  final bool isAllDay;
  final String? title;
  final String? description;
  final String? location;
  final int? startUtc;
  final int? endUtc;
  final String? timezone;
  final String? allDayStartDate;
  final String? allDayEndDate;
  final List<Reminder> reminders;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// 业务键，用于与 master 展开结果对齐。
  String get businessKey => '$eventId@$occurrenceStartUtc';

  /// `overridePayloadSchema` 是 strict，且**不接受** `deletedAt`。
  Map<String, Object?> toWireJson() => <String, Object?>{
    'id': id,
    'eventId': eventId,
    'occurrenceStartUtc': occurrenceStartUtc,
    'kind': kind.wireName,
    'isAllDay': isAllDay,
    'title': title,
    'description': description,
    'location': location,
    'startUtc': startUtc,
    'endUtc': endUtc,
    'timezone': timezone,
    'allDayStartDate': allDayStartDate,
    'allDayEndDate': allDayEndDate,
    'reminders': reminders
        .map((Reminder r) => r.toJson())
        .toList(growable: false),
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  EventOverride copyWith({
    String? id,
    String? eventId,
    int? occurrenceStartUtc,
    OverrideKind? kind,
    bool? isAllDay,
    String? title,
    String? description,
    String? location,
    int? startUtc,
    int? endUtc,
    String? timezone,
    String? allDayStartDate,
    String? allDayEndDate,
    List<Reminder>? reminders,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return EventOverride(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      occurrenceStartUtc: occurrenceStartUtc ?? this.occurrenceStartUtc,
      kind: kind ?? this.kind,
      isAllDay: isAllDay ?? this.isAllDay,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startUtc: startUtc ?? this.startUtc,
      endUtc: endUtc ?? this.endUtc,
      timezone: timezone ?? this.timezone,
      allDayStartDate: allDayStartDate ?? this.allDayStartDate,
      allDayEndDate: allDayEndDate ?? this.allDayEndDate,
      reminders: reminders ?? this.reminders,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EventOverride &&
      other.id == id &&
      other.eventId == eventId &&
      other.occurrenceStartUtc == occurrenceStartUtc &&
      other.kind == kind &&
      other.isAllDay == isAllDay &&
      other.title == title &&
      other.description == description &&
      other.location == location &&
      other.startUtc == startUtc &&
      other.endUtc == endUtc &&
      other.timezone == timezone &&
      other.allDayStartDate == allDayStartDate &&
      other.allDayEndDate == allDayEndDate &&
      _reminderEquality.equals(other.reminders, reminders) &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    occurrenceStartUtc,
    kind,
    isAllDay,
    title,
    description,
    location,
    startUtc,
    endUtc,
    timezone,
    allDayStartDate,
    allDayEndDate,
    _reminderEquality.hash(reminders),
    createdAt,
    updatedAt,
    deletedAt,
  );

  @override
  String toString() => 'EventOverride($id, ${kind.wireName}, key=$businessKey)';
}
