import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import 'entity_types.dart';
import 'reminder.dart';

const ListEquality<Reminder> _reminderEquality = ListEquality<Reminder>();

/// 展开后的单次出现（内存对象，**不落库**）。
///
/// 重复 master 的 `rrule` 只在内存里展开成 [EventInstance]；
/// 被 override 覆盖的实例 `fromOverride == true`，且 [overrideId] 指向那条例外。
@immutable
class EventInstance {
  const EventInstance({
    required this.eventId,
    required this.occurrenceStartUtc,
    required this.startUtc,
    required this.endUtc,
    required this.title,
    required this.timezone,
    required this.isAllDay,
    required this.reminders,
    required this.status,
    required this.fromOverride,
    this.description,
    this.location,
    this.allDayStartDate,
    this.allDayEndDate,
    this.overrideId,
    this.calendarId,
  }) : assert(endUtc >= startUtc, 'endUtc must be >= startUtc');

  /// master event id。
  final String eventId;

  /// RFC5545 RECURRENCE-ID：这一次的**原始**开始时刻（UTC 毫秒）。
  final int occurrenceStartUtc;

  /// 实际开始/结束（UTC 毫秒）；override 改时间后可能不同于 [occurrenceStartUtc]。
  final int startUtc;
  final int endUtc;

  final String title;
  final String? description;
  final String? location;
  final String timezone;
  final bool isAllDay;
  final String? allDayStartDate;
  final String? allDayEndDate;
  final List<Reminder> reminders;
  final EventStatus status;

  /// 是否来自 override（而非 master 的裸规则）。
  final bool fromOverride;

  /// 对应 `EventOverride.id`；`fromOverride == false` 时为 null。
  final String? overrideId;

  /// master 所属日历，方便 UI 按日历过滤而无需再查一次。
  final String? calendarId;

  int get durationMillis => endUtc - startUtc;

  /// 与 `[fromUtc, toUtc)` 是否有交集（半开区间）。
  bool overlaps(int fromUtc, int toUtc) => startUtc < toUtc && endUtc > fromUtc;

  /// 提醒触发的绝对时刻（UTC 毫秒），只包含 enabled 且不早于实例开始的提醒。
  List<int> reminderTimesUtc() {
    final List<int> times = <int>[];
    for (final Reminder reminder in reminders) {
      if (!reminder.enabled) continue;
      times.add(startUtc - reminder.minutesBefore * 60 * 1000);
    }
    times.sort();
    return times;
  }

  @override
  bool operator ==(Object other) =>
      other is EventInstance &&
      other.eventId == eventId &&
      other.occurrenceStartUtc == occurrenceStartUtc &&
      other.startUtc == startUtc &&
      other.endUtc == endUtc &&
      other.title == title &&
      other.description == description &&
      other.location == location &&
      other.timezone == timezone &&
      other.isAllDay == isAllDay &&
      other.allDayStartDate == allDayStartDate &&
      other.allDayEndDate == allDayEndDate &&
      _reminderEquality.equals(other.reminders, reminders) &&
      other.status == status &&
      other.fromOverride == fromOverride &&
      other.overrideId == overrideId &&
      other.calendarId == calendarId;

  @override
  int get hashCode => Object.hash(
    eventId,
    occurrenceStartUtc,
    startUtc,
    endUtc,
    title,
    description,
    location,
    timezone,
    isAllDay,
    allDayStartDate,
    allDayEndDate,
    _reminderEquality.hash(reminders),
    status,
    fromOverride,
    overrideId,
    calendarId,
  );

  @override
  String toString() =>
      'EventInstance($eventId@$occurrenceStartUtc, $startUtc..$endUtc, '
      'fromOverride=$fromOverride)';
}
