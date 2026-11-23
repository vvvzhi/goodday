import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/features/editor/recurrence_spec.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();

  setUpAll(TimeZoneService.ensureInitialized);

  group('解析已有 RRULE', () {
    test('NULL / 空串 / 未知 FREQ 都退化成不重复', () {
      for (final String? value in <String?>[
        null,
        '',
        '  ',
        'FREQ=HOURLY',
        'garbage',
      ]) {
        final RecurrenceSpec spec = RecurrenceSpec.parse(
          value,
          timeZone: 'Asia/Shanghai',
        );
        expect(spec.frequency, RecurrenceFrequency.none);
        expect(spec.isRecurring, isFalse);
      }
    });

    test('识别四种频率（大小写不敏感）', () {
      final Map<String, RecurrenceFrequency> cases =
          <String, RecurrenceFrequency>{
            'FREQ=DAILY': RecurrenceFrequency.daily,
            'freq=weekly': RecurrenceFrequency.weekly,
            'FREQ=MONTHLY;INTERVAL=1': RecurrenceFrequency.monthly,
            'FREQ=YEARLY;BYMONTH=3': RecurrenceFrequency.yearly,
          };
      cases.forEach((String rrule, RecurrenceFrequency expected) {
        expect(
          RecurrenceSpec.parse(rrule, timeZone: 'Asia/Shanghai').frequency,
          expected,
        );
      });
    });

    test('COUNT 优先于 UNTIL', () {
      final RecurrenceSpec spec = RecurrenceSpec.parse(
        'FREQ=DAILY;COUNT=5;UNTIL=20261231T155959Z',
        timeZone: 'Asia/Shanghai',
      );
      expect(spec.count, 5);
      expect(spec.untilDate, isNull);
    });

    test('UNTIL 的 UTC 时刻换算回当地日期', () {
      final RecurrenceSpec spec = RecurrenceSpec.parse(
        'FREQ=WEEKLY;UNTIL=20260331T155959Z',
        timeZone: 'Asia/Shanghai',
      );
      expect(spec.untilDate, DateTime.utc(2026, 3, 31));
    });

    test('纯日期 UNTIL（8 位）直接取日期', () {
      final RecurrenceSpec spec = RecurrenceSpec.parse(
        'FREQ=MONTHLY;UNTIL=20261231',
        timeZone: 'Asia/Shanghai',
      );
      expect(spec.untilDate, DateTime.utc(2026, 12, 31));
    });

    test('非法 COUNT（0 / 非数字）视为未设置', () {
      expect(
        RecurrenceSpec.parse('FREQ=DAILY;COUNT=0', timeZone: 'UTC').count,
        isNull,
      );
      expect(
        RecurrenceSpec.parse('FREQ=DAILY;COUNT=abc', timeZone: 'UTC').count,
        isNull,
      );
    });
  });

  group('生成 RRULE', () {
    test('不重复返回 null', () {
      expect(const RecurrenceSpec().toRrule(timeZone: 'Asia/Shanghai'), isNull);
    });

    test('每天 / 每周不带结束条件', () {
      expect(
        const RecurrenceSpec(frequency: RecurrenceFrequency.daily)
            .toRrule(timeZone: 'Asia/Shanghai'),
        'FREQ=DAILY',
      );
      expect(
        const RecurrenceSpec(frequency: RecurrenceFrequency.weekly)
            .toRrule(timeZone: 'Asia/Shanghai'),
        'FREQ=WEEKLY',
      );
    });

    test('COUNT 与 UNTIL 同时存在时只写 COUNT', () {
      final RecurrenceSpec spec = RecurrenceSpec(
        frequency: RecurrenceFrequency.daily,
        count: 3,
        untilDate: DateTime.utc(2026, 6, 1),
      );
      expect(spec.toRrule(timeZone: 'Asia/Shanghai'), 'FREQ=DAILY;COUNT=3');
    });

    test('结束日期按当地 23:59:59 写成 UTC', () {
      final String? rrule = RecurrenceSpec(
        frequency: RecurrenceFrequency.monthly,
        untilDate: DateTime.utc(2026, 3, 31),
      ).toRrule(timeZone: 'Asia/Shanghai');
      expect(rrule, 'FREQ=MONTHLY;UNTIL=20260331T155959Z');
    });

    test('纽约夏令时后的结束日偏移正确', () {
      final String? rrule = RecurrenceSpec(
        frequency: RecurrenceFrequency.weekly,
        untilDate: DateTime.utc(2026, 7, 1),
      ).toRrule(timeZone: 'America/New_York');
      // 7 月是 EDT（UTC-4）：23:59:59 → 次日 03:59:59Z。
      expect(rrule, 'FREQ=WEEKLY;UNTIL=20260702T035959Z');
    });

    test('生成 → 解析后频率与结束日不变（夏令时两侧）', () {
      for (final String zone in <String>['Asia/Shanghai', 'America/New_York']) {
        for (final DateTime until in <DateTime>[
          DateTime.utc(2026, 3, 1),
          DateTime.utc(2026, 7, 1),
          DateTime.utc(2026, 12, 31),
        ]) {
          final RecurrenceSpec spec = RecurrenceSpec(
            frequency: RecurrenceFrequency.weekly,
            untilDate: until,
          );
          final RecurrenceSpec parsed = RecurrenceSpec.parse(
            spec.toRrule(timeZone: zone),
            timeZone: zone,
          );
          expect(parsed.frequency, RecurrenceFrequency.weekly);
          expect(parsed.untilDate, until);
        }
      }
    });
  });

  group('copyWith 清空语义', () {
    const RecurrenceSpec base = RecurrenceSpec(
      frequency: RecurrenceFrequency.daily,
      count: 5,
      untilDate: null,
    );

    test('clearCount 清空次数', () {
      expect(base.copyWith(clearCount: true).count, isNull);
    });

    test('设置 untilDate 不会自动清掉 count', () {
      final RecurrenceSpec next = base.copyWith(
        untilDate: DateTime.utc(2026, 6, 1),
      );
      expect(next.count, 5);
      expect(next.untilDate, DateTime.utc(2026, 6, 1));
    });

    test('时长换算使用 TimeZoneService（23:59:59 之差为 86399 秒）', () {
      final int start = zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: 2026,
        month: 3,
        day: 31,
        hour: 23,
        minute: 59,
        second: 59,
      );
      expect(
        start,
        DateTime.utc(2026, 3, 31, 15, 59, 59).millisecondsSinceEpoch,
      );
    });
  });
}
