import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/export/ics_exporter.dart';
import 'package:goodday/domain/domain.dart';

void main() {
  const String tz = 'Asia/Shanghai';

  /// 2026-05-04 09:00 Asia/Shanghai。
  final int mondayNine = DateTime.utc(2026, 5, 4, 1).millisecondsSinceEpoch;

  Event event({
    String id = 'e1',
    String title = '周会',
    int? startUtc,
    int? endUtc,
    bool isAllDay = false,
    String? allDayStartDate,
    String? allDayEndDate,
    String? rrule,
    String? description,
    String? location,
    EventStatus status = EventStatus.confirmed,
  }) {
    final int start = startUtc ?? mondayNine;
    return Event(
      id: id,
      calendarId: 'c1',
      title: title,
      description: description,
      location: location,
      startUtc: start,
      endUtc: endUtc ?? start + 3600000,
      timezone: tz,
      isAllDay: isAllDay,
      allDayStartDate: allDayStartDate,
      allDayEndDate: allDayEndDate,
      rrule: rrule,
      tagIds: const <String>[],
      reminders: const <Reminder>[],
      status: status,
      createdAt: start,
      updatedAt: start,
    );
  }

  /// 取 ICS 里的某一行（不含折行，测试数据都短于 75 字节）。
  List<String> lines(String ics) =>
      ics.split('\r\n').where((String line) => line.isNotEmpty).toList();

  group('buildIcs', () {
    test('单次日程输出 UTC 时间与基本字段', () {
      final String ics = buildIcs(
        events: <Event>[event(description: '例行同步', location: '3 楼')],
        overridesByEvent: const <String, List<EventOverride>>{},
      );
      final List<String> out = lines(ics);

      expect(out.first, 'BEGIN:VCALENDAR');
      expect(out.last, 'END:VCALENDAR');
      expect(out, contains('BEGIN:VEVENT'));
      expect(out, contains('END:VEVENT'));
      expect(out, contains('UID:e1@goodday'));
      expect(out, contains('SUMMARY:周会'));
      expect(out, contains('DTSTART:20260504T010000Z'));
      expect(out, contains('DTEND:20260504T020000Z'));
      expect(out, contains('DESCRIPTION:例行同步'));
      expect(out, contains('LOCATION:3 楼'));
      expect(out, contains('STATUS:CONFIRMED'));
      expect(out, contains('DTSTAMP:20260504T010000Z'));
    });

    test('空标题回落到「未命名日程」', () {
      final String ics = buildIcs(
        events: <Event>[event(title: '   ')],
        overridesByEvent: const <String, List<EventOverride>>{},
      );

      expect(lines(ics), contains('SUMMARY:未命名日程'));
    });

    test('重复规则原样输出，不展开', () {
      final String ics = buildIcs(
        events: <Event>[event(rrule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=10')],
        overridesByEvent: const <String, List<EventOverride>>{},
      );
      final List<String> out = lines(ics);

      expect(out, contains('RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=10'));
      expect(
        out.where((String line) => line == 'BEGIN:VEVENT').length,
        1,
        reason: 'master 只输出一个 VEVENT',
      );
    });

    test('全天事件用 VALUE=DATE，且终点是右开区间', () {
      final String ics = buildIcs(
        events: <Event>[
          event(
            title: '出差',
            isAllDay: true,
            startUtc: DateTime.utc(2026, 4, 30, 16).millisecondsSinceEpoch,
            endUtc: DateTime.utc(2026, 5, 2, 16).millisecondsSinceEpoch,
            allDayStartDate: '2026-05-01',
            allDayEndDate: '2026-05-03',
          ),
        ],
        overridesByEvent: const <String, List<EventOverride>>{},
      );
      final List<String> out = lines(ics);

      expect(out, contains('DTSTART;VALUE=DATE:20260501'));
      expect(out, contains('DTEND;VALUE=DATE:20260503'));
    });

    test('deleted override 汇总成 EXDATE', () {
      final int skipped = DateTime.utc(2026, 5, 11, 1).millisecondsSinceEpoch;
      final String ics = buildIcs(
        events: <Event>[event(rrule: 'FREQ=WEEKLY;BYDAY=MO')],
        overridesByEvent: <String, List<EventOverride>>{
          'e1': <EventOverride>[
            EventOverride(
              id: 'o1',
              eventId: 'e1',
              occurrenceStartUtc: skipped,
              kind: OverrideKind.deleted,
              isAllDay: false,
              createdAt: skipped,
              updatedAt: skipped,
            ),
          ],
        },
      );
      final List<String> out = lines(ics);

      expect(out, contains('EXDATE:20260511T010000Z'));
      expect(
        out.where((String line) => line == 'BEGIN:VEVENT').length,
        1,
        reason: '删除的实例不该产出独立 VEVENT',
      );
    });

    test('modified override 输出带 RECURRENCE-ID 的独立 VEVENT', () {
      final int occurrence = DateTime.utc(
        2026,
        5,
        11,
        1,
      ).millisecondsSinceEpoch;
      final int movedStart = DateTime.utc(
        2026,
        5,
        11,
        6,
      ).millisecondsSinceEpoch;
      final String ics = buildIcs(
        events: <Event>[event(rrule: 'FREQ=WEEKLY;BYDAY=MO')],
        overridesByEvent: <String, List<EventOverride>>{
          'e1': <EventOverride>[
            EventOverride(
              id: 'o2',
              eventId: 'e1',
              occurrenceStartUtc: occurrence,
              kind: OverrideKind.modified,
              isAllDay: false,
              title: '周会（改到 14:00）',
              startUtc: movedStart,
              endUtc: movedStart + 1800000,
              timezone: tz,
              createdAt: occurrence,
              updatedAt: occurrence,
            ),
          ],
        },
      );
      final List<String> out = lines(ics);

      expect(out, contains('RECURRENCE-ID:20260511T010000Z'));
      expect(out, contains('DTSTART:20260511T060000Z'));
      expect(out, contains('DTEND:20260511T063000Z'));
      expect(out, contains('SUMMARY:周会（改到 14:00）'));
      expect(out, contains('SUMMARY:周会'), reason: 'master 仍按原规则输出');
      expect(out.where((String line) => line == 'BEGIN:VEVENT').length, 2);
    });

    test('全天 modified override 的 RECURRENCE-ID 用 VALUE=DATE', () {
      final int occurrence = DateTime.utc(
        2026,
        4,
        30,
        16,
      ).millisecondsSinceEpoch;
      final String ics = buildIcs(
        events: <Event>[
          event(
            isAllDay: true,
            rrule: 'FREQ=DAILY',
            startUtc: occurrence,
            endUtc: occurrence + 86400000,
            allDayStartDate: '2026-05-01',
            allDayEndDate: '2026-05-02',
          ),
        ],
        overridesByEvent: <String, List<EventOverride>>{
          'e1': <EventOverride>[
            EventOverride(
              id: 'o3',
              eventId: 'e1',
              occurrenceStartUtc: occurrence,
              kind: OverrideKind.modified,
              isAllDay: true,
              title: '改成全天两天',
              allDayStartDate: '2026-05-01',
              allDayEndDate: '2026-05-03',
              createdAt: occurrence,
              updatedAt: occurrence,
            ),
          ],
        },
      );
      final List<String> out = lines(ics);

      expect(out, contains('RECURRENCE-ID;VALUE=DATE:20260501'));
      expect(out, contains('DTSTART;VALUE=DATE:20260501'));
      expect(out, contains('DTEND;VALUE=DATE:20260503'));
    });

    test('文本转义：反斜杠、分号、逗号与换行', () {
      final String ics = buildIcs(
        events: <Event>[event(title: 'a,b;c\\d', description: '第一行\n第二行')],
        overridesByEvent: const <String, List<EventOverride>>{},
      );

      expect(lines(ics), contains(r'SUMMARY:a\,b\;c\\d'));
      expect(lines(ics), contains(r'DESCRIPTION:第一行\n第二行'));
    });

    test('导出日历名带转义', () {
      final String ics = buildIcs(
        events: const <Event>[],
        overridesByEvent: const <String, List<EventOverride>>{},
        calendarName: '我的,日历',
      );

      expect(lines(ics), contains(r'X-WR-CALNAME:我的\,日历'));
      expect(
        lines(ics).where((String line) => line == 'BEGIN:VEVENT'),
        isEmpty,
        reason: '没有事件时只输出空的 VCALENDAR',
      );
    });
  });

  group('icsFileName', () {
    test('按 UTC 生成带时间戳的文件名', () {
      final int now = DateTime.utc(2026, 5, 4, 9, 5).millisecondsSinceEpoch;

      expect(icsFileName(now), 'goodday-20260504-0905.ics');
    });
  });

  group('foldIcsLine', () {
    test('短行补 CRLF，不折行', () {
      expect(foldIcsLine('SUMMARY:hi'), 'SUMMARY:hi\r\n');
    });

    test('超过 75 字节按 75 + 续行（每行前面加一个空格）', () {
      final String folded = foldIcsLine('A' * 100);
      final List<String> out = folded.split('\r\n')..removeLast();

      expect(out.length, 2);
      expect(out[0].length, 75);
      expect(out[1].startsWith(' '), isTrue);
      expect(out[1].length, 1 + 25);
      expect(out.join().replaceAll(' ', ''), 'A' * 100);
    });

    test('不把多字节字符从中间切开', () {
      final String folded = foldIcsLine('摘' * 60);
      final List<String> out = folded.split('\r\n')..removeLast();

      for (final String line in out) {
        expect(line.length, lessThanOrEqualTo(75));
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
        expect(line.endsWith('\uFFFD'), isFalse);
      }
      expect(out.join().replaceAll(' ', ''), '摘' * 60);
    });
  });
}
