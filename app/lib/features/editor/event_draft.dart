import 'package:meta/meta.dart';

import '../../domain/domain.dart';

/// 编辑器正在编辑的内容（新建或已存在的事件）。
///
/// 时间统一用**墙上时间**（`DateTime.utc` 只承载 Y/M/D/H/M）保存，
/// 提交时再经 `CivilDates` 换算成 UTC 毫秒，避免时区来回抖动。
@immutable
class EventDraft {
  const EventDraft({
    required this.revision,
    required this.title,
    required this.description,
    required this.location,
    required this.start,
    required this.end,
    required this.isAllDay,
    required this.allDayStart,
    required this.allDayEnd,
    required this.calendarId,
    required this.rrule,
    required this.reminders,
    this.master,
    this.instance,
  }) : assert(revision >= 0);

  /// 每次打开编辑器递增，用作表单的 Widget key。
  final int revision;

  /// 已存在事件的 master；null 表示新建。
  final Event? master;

  /// 从哪一次出现打开的（重复系列的“仅此次”）；null 表示没有出现上下文。
  final EventInstance? instance;

  final String title;
  final String description;
  final String location;

  /// 定时事件的开始/结束（墙上时间）。
  final DateTime start;
  final DateTime end;

  final bool isAllDay;

  /// 全天事件日期区间（右开）。
  final DateTime allDayStart;
  final DateTime allDayEnd;

  final String calendarId;
  final String? rrule;
  final List<Reminder> reminders;

  bool get isNew => master == null;
  bool get isRecurring => rrule != null && rrule!.isNotEmpty;

  /// 是否在编辑重复系列的某一次（可以问「仅此次 / 全部」）。
  bool get editsOccurrence =>
      master != null && master!.isRecurring && instance != null;

  int get durationMinutes {
    final int minutes = isAllDay
        ? allDayEnd.difference(allDayStart).inDays * 24 * 60
        : end.difference(start).inMinutes;
    return minutes > 0 ? minutes : 60;
  }

  EventDraft copyWith({
    int? revision,
    String? title,
    String? description,
    String? location,
    DateTime? start,
    DateTime? end,
    bool? isAllDay,
    DateTime? allDayStart,
    DateTime? allDayEnd,
    String? calendarId,
    String? rrule,
    bool clearRrule = false,
    List<Reminder>? reminders,
  }) {
    return EventDraft(
      revision: revision ?? this.revision,
      master: master,
      instance: instance,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      start: start ?? this.start,
      end: end ?? this.end,
      isAllDay: isAllDay ?? this.isAllDay,
      allDayStart: allDayStart ?? this.allDayStart,
      allDayEnd: allDayEnd ?? this.allDayEnd,
      calendarId: calendarId ?? this.calendarId,
      rrule: clearRrule ? null : (rrule ?? this.rrule),
      reminders: reminders ?? this.reminders,
    );
  }
}

/// 保存/删除重复系列时的作用范围。
enum EditScope {
  thisOnly('仅此次'),
  all('整个系列');

  const EditScope(this.label);

  final String label;
}
