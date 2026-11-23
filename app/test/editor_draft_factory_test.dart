import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/civil_dates.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';
import 'package:goodday/features/editor/editor_draft_factory.dart';
import 'package:goodday/features/editor/event_draft.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();
  final CivilDates dates = CivilDates(timeZone: 'Asia/Shanghai');

  setUpAll(TimeZoneService.ensureInitialized);

  EventDraft draft({
    bool isAllDay = false,
    DateTime? start,
    DateTime? end,
    DateTime? allDayStart,
    DateTime? allDayEnd,
  }) {
    final DateTime s = start ?? DateTime.utc(2026, 3, 8, 9);
    return EventDraft(
      revision: 1,
      title: '测试',
      description: '',
      location: '',
      start: s,
      end: end ?? s.add(const Duration(hours: 1)),
      isAllDay: isAllDay,
      allDayStart: allDayStart ?? DateTime.utc(2026, 3, 8),
      allDayEnd: allDayEnd ?? DateTime.utc(2026, 3, 9),
      calendarId: 'cal',
      rrule: null,
      reminders: const <Reminder>[],
    );
  }

  group('plainDate / parsePlainDate', () {
    test('往返一致，且不依赖设备时区', () {
      const List<String> samples = <String>[
        '2026-03-08',
        '2026-12-31',
        '2024-02-29',
      ];
      for (final String value in samples) {
        expect(plainDate(parsePlainDate(value)), value);
      }
    });

    test('带时间的 ISO 串只取日期部分', () {
      expect(parsePlainDate('2026-03-08T23:30:00Z'), DateTime.utc(2026, 3, 8));
    });
  });

  group('新建草稿', () {
    test('默认 9 点开始、1 小时、非全天', () {
      final EventDraft d = buildNewDraft(
        revision: 3,
        day: DateTime.utc(2026, 3, 8, 17, 45),
        calendarId: 'cal',
      );
      expect(d.revision, 3);
      expect(d.isNew, isTrue);
      expect(d.isAllDay, isFalse);
      expect(d.start, DateTime.utc(2026, 3, 8, 9));
      expect(d.end, DateTime.utc(2026, 3, 8, 10));
      expect(d.allDayStart, DateTime.utc(2026, 3, 8));
      expect(d.allDayEnd, DateTime.utc(2026, 3, 9));
      expect(d.durationMinutes, 60);
    });

    test('指定小时/时长时按“墙上时间”构造', () {
      final EventDraft d = buildNewDraft(
        revision: 1,
        day: DateTime.utc(2026, 3, 8),
        calendarId: 'cal',
        hour: 7,
        minute: 30,
        durationMinutes: 45,
      );
      expect(d.start, DateTime.utc(2026, 3, 8, 7, 30));
      expect(d.end, DateTime.utc(2026, 3, 8, 8, 15));
    });
  });

  group('从实例构造草稿', () {
    EventInstance instance({
      String? allDayStartDate,
      String? allDayEndDate,
      bool isAllDay = false,
    }) {
      final int startUtc = isAllDay
          ? dates.startOfDayUtc(DateTime.utc(2026, 3, 8))
          : zones.wallTimeToUtcMillis(
              'Asia/Shanghai',
              year: 2026,
              month: 3,
              day: 8,
              hour: 14,
              minute: 30,
            );
      return EventInstance(
        eventId: 'e1',
        occurrenceStartUtc: startUtc,
        startUtc: startUtc,
        endUtc: startUtc + const Duration(hours: 1).inMilliseconds,
        title: '评审',
        timezone: 'Asia/Shanghai',
        isAllDay: isAllDay,
        reminders: const <Reminder>[],
        status: EventStatus.confirmed,
        fromOverride: true,
        description: '备注',
        location: '会议室',
        allDayStartDate: allDayStartDate,
        allDayEndDate: allDayEndDate,
        calendarId: 'cal',
      );
    }

    Event master({String? rrule}) {
      final int now = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
      return Event(
        id: 'e1',
        calendarId: 'cal',
        title: '评审',
        startUtc: now,
        endUtc: now + 3600000,
        timezone: 'Asia/Shanghai',
        isAllDay: false,
        tagIds: const <String>[],
        reminders: const <Reminder>[],
        status: EventStatus.confirmed,
        createdAt: now,
        updatedAt: now,
        rrule: rrule,
        description: '备注',
        location: '会议室',
      );
    }

    test('定时事件：墙上时间与备注/地点原样带入', () {
      final EventDraft d = buildDraftFromInstance(
        revision: 2,
        master: master(),
        instance: instance(),
        dates: dates,
      );
      expect(d.master, isNotNull);
      expect(d.instance, isNotNull);
      expect(d.editsOccurrence, isFalse); // 非重复系列
      expect(d.start, DateTime.utc(2026, 3, 8, 14, 30));
      expect(d.end, DateTime.utc(2026, 3, 8, 15, 30));
      expect(d.description, '备注');
      expect(d.location, '会议室');
      expect(d.calendarId, 'cal');
    });

    test('重复系列：editsOccurrence 为 true，rrule 带入', () {
      final EventDraft d = buildDraftFromInstance(
        revision: 2,
        master: master(rrule: 'FREQ=DAILY'),
        instance: instance(),
        dates: dates,
      );
      expect(d.editsOccurrence, isTrue);
      expect(d.rrule, 'FREQ=DAILY');
    });

    test('全天事件优先用 allDayStartDate/allDayEndDate', () {
      final EventDraft d = buildDraftFromInstance(
        revision: 2,
        master: master(),
        instance: instance(
          isAllDay: true,
          allDayStartDate: '2026-03-08',
          allDayEndDate: '2026-03-10',
        ),
        dates: dates,
      );
      expect(d.isAllDay, isTrue);
      expect(d.allDayStart, DateTime.utc(2026, 3, 8));
      expect(d.allDayEnd, DateTime.utc(2026, 3, 10));
    });

    test('缺少全天日期时回退成单日', () {
      final EventDraft d = buildDraftFromInstance(
        revision: 2,
        master: master(),
        instance: instance(isAllDay: true),
        dates: dates,
      );
      expect(d.allDayStart, DateTime.utc(2026, 3, 8));
      expect(d.allDayEnd, DateTime.utc(2026, 3, 9));
    });
  });

  group('applyAllDay / applyStart / applyEnd', () {
    test('切到全天：用开始/结束日推导右开区间', () {
      final EventDraft d = applyAllDay(
        draft(
          start: DateTime.utc(2026, 3, 8, 22),
          end: DateTime.utc(2026, 3, 10, 2),
        ),
        true,
      );
      expect(d.isAllDay, isTrue);
      expect(d.allDayStart, DateTime.utc(2026, 3, 8));
      expect(d.allDayEnd, DateTime.utc(2026, 3, 11));
    });

    test('切回定时：回到全天首日 9 点、1 小时', () {
      final EventDraft d = applyAllDay(draft(isAllDay: true), false);
      expect(d.isAllDay, isFalse);
      expect(d.start, DateTime.utc(2026, 3, 8, 9));
      expect(d.end, DateTime.utc(2026, 3, 8, 10));
    });

    test('全天模式下改开始日晚于结束日时自动补齐', () {
      final EventDraft d = applyStart(
        draft(isAllDay: true),
        DateTime.utc(2026, 3, 20),
      );
      expect(d.allDayStart, DateTime.utc(2026, 3, 20));
      expect(d.allDayEnd, DateTime.utc(2026, 3, 21));
    });

    test('定时模式下改开始时间早于结束时间时保留原结束', () {
      final EventDraft d = applyStart(draft(), DateTime.utc(2026, 3, 8, 8));
      expect(d.start, DateTime.utc(2026, 3, 8, 8));
      expect(d.end, DateTime.utc(2026, 3, 8, 10));
    });

    test('定时模式下改开始时间超过结束时间时按原时长顺延', () {
      final EventDraft d = applyStart(draft(), DateTime.utc(2026, 3, 8, 12));
      expect(d.start, DateTime.utc(2026, 3, 8, 12));
      expect(d.end, DateTime.utc(2026, 3, 8, 13));
    });

    test('改结束日时右开区间 +1 天，且不早于开始日', () {
      final EventDraft d = applyEnd(
        draft(isAllDay: true),
        DateTime.utc(2026, 3, 1),
      );
      expect(d.allDayEnd, DateTime.utc(2026, 3, 9));
    });

    test('定时模式下结束早于开始时按原时长顺延', () {
      final EventDraft d = applyEnd(draft(), DateTime.utc(2026, 3, 8, 5));
      expect(d.end, DateTime.utc(2026, 3, 8, 10));
    });
  });

  group('resolveEventTimes', () {
    test('定时事件用事件时区换算 UTC', () {
      final ({EventTimes? times, String? error}) resolved = resolveEventTimes(
        draft(),
        dates,
      );
      expect(resolved.error, isNull);
      expect(
        resolved.times!.startUtc,
        zones.wallTimeToUtcMillis(
          'Asia/Shanghai',
          year: 2026,
          month: 3,
          day: 8,
          hour: 9,
        ),
      );
      expect(resolved.times!.allDayStartDate, isNull);
      expect(resolved.times!.allDayEndDate, isNull);
    });

    test('全天事件写 allDayStartDate/allDayEndDate 且结束为右开', () {
      final ({EventTimes? times, String? error}) resolved = resolveEventTimes(
        draft(
          isAllDay: true,
          allDayStart: DateTime.utc(2026, 3, 8),
          allDayEnd: DateTime.utc(2026, 3, 10),
        ),
        dates,
      );
      expect(resolved.times!.allDayStartDate, '2026-03-08');
      expect(resolved.times!.allDayEndDate, '2026-03-10');
      expect(
        resolved.times!.endUtc,
        dates.startOfDayUtc(DateTime.utc(2026, 3, 10)),
      );
    });

    test('全天事件结束不晚于开始时补成 1 天', () {
      final ({EventTimes? times, String? error}) resolved = resolveEventTimes(
        draft(
          isAllDay: true,
          allDayStart: DateTime.utc(2026, 3, 8),
          allDayEnd: DateTime.utc(2026, 3, 8),
        ),
        dates,
      );
      expect(resolved.times!.allDayEndDate, '2026-03-09');
    });

    test('定时事件结束 <= 开始返回错误', () {
      final ({EventTimes? times, String? error}) resolved = resolveEventTimes(
        draft(
          start: DateTime.utc(2026, 3, 8, 10),
          end: DateTime.utc(2026, 3, 8, 10),
        ),
        dates,
      );
      expect(resolved.times, isNull);
      expect(resolved.error, '结束时间必须晚于开始时间');
    });
  });
}
