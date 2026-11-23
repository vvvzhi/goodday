import 'package:meta/meta.dart';

import '../../core/time/time_zone_service.dart';

/// 可视化重复规则的可选频率。
enum RecurrenceFrequency {
  none('不重复', null),
  daily('每天', 'DAILY'),
  weekly('每周', 'WEEKLY'),
  monthly('每月', 'MONTHLY'),
  yearly('每年', 'YEARLY');

  const RecurrenceFrequency(this.label, this.rruleName);

  final String label;
  final String? rruleName;
}

/// 编辑器里的重复规则（只覆盖“每天/每周/每月/每年 + 结束条件”）。
@immutable
class RecurrenceSpec {
  const RecurrenceSpec({
    this.frequency = RecurrenceFrequency.none,
    this.untilDate,
    this.count,
  });

  final RecurrenceFrequency frequency;

  /// 包含当天（墙上日期）。
  final DateTime? untilDate;
  final int? count;

  bool get isRecurring => frequency != RecurrenceFrequency.none;

  RecurrenceSpec copyWith({
    RecurrenceFrequency? frequency,
    DateTime? untilDate,
    bool clearUntil = false,
    int? count,
    bool clearCount = false,
  }) {
    return RecurrenceSpec(
      frequency: frequency ?? this.frequency,
      untilDate: clearUntil ? null : (untilDate ?? this.untilDate),
      count: clearCount ? null : (count ?? this.count),
    );
  }

  /// 解析已有 RRULE；无法识别时不崩，退化成“不重复”。
  static RecurrenceSpec parse(
    String? rrule, {
    required String timeZone,
    TimeZoneService service = const TimeZoneService(),
  }) {
    if (rrule == null || rrule.trim().isEmpty) return const RecurrenceSpec();
    final Map<String, String> parts = <String, String>{};
    for (final String part in rrule.split(';')) {
      final int index = part.indexOf('=');
      if (index <= 0) continue;
      parts[part.substring(0, index).toUpperCase()] = part
          .substring(index + 1)
          .toUpperCase();
    }
    final String value = parts['FREQ'] ?? '';
    RecurrenceFrequency frequency = RecurrenceFrequency.none;
    for (final RecurrenceFrequency candidate in RecurrenceFrequency.values) {
      if (candidate.rruleName == value) frequency = candidate;
    }
    if (frequency == RecurrenceFrequency.none) return const RecurrenceSpec();

    int? count;
    final int? parsedCount = int.tryParse(parts['COUNT'] ?? '');
    if (parsedCount != null && parsedCount > 0) count = parsedCount;

    DateTime? until;
    final String? rawUntil = parts['UNTIL'];
    if (count == null && rawUntil != null) {
      until = _decodeUntil(rawUntil, timeZone, service);
    }
    return RecurrenceSpec(frequency: frequency, untilDate: until, count: count);
  }

  /// 生成 RRULE 片段（不含 `RRULE:` 前缀）；不重复时返回 null。
  String? toRrule({
    required String timeZone,
    TimeZoneService service = const TimeZoneService(),
  }) {
    final String? name = frequency.rruleName;
    if (name == null) return null;
    final StringBuffer buffer = StringBuffer('FREQ=$name');
    if (count != null && count! > 0) {
      buffer.write(';COUNT=${count!}');
    } else if (untilDate != null) {
      buffer.write(';UNTIL=${_encodeUntil(untilDate!, timeZone, service)}');
    }
    return buffer.toString();
  }

  static DateTime? _decodeUntil(
    String raw,
    String timeZone,
    TimeZoneService service,
  ) {
    final String digits = raw.replaceAll(RegExp('[-:TtZz]'), '');
    if (digits.length == 8) {
      return DateTime.utc(
        int.parse(digits.substring(0, 4)),
        int.parse(digits.substring(4, 6)),
        int.parse(digits.substring(6, 8)),
      );
    }
    if (digits.length >= 14) {
      final DateTime utc = DateTime.utc(
        int.parse(digits.substring(0, 4)),
        int.parse(digits.substring(4, 6)),
        int.parse(digits.substring(6, 8)),
        int.parse(digits.substring(8, 10)),
        int.parse(digits.substring(10, 12)),
        int.parse(digits.substring(12, 14)),
      );
      final local = service.toZoned(utc.millisecondsSinceEpoch, timeZone);
      return DateTime.utc(local.year, local.month, local.day);
    }
    return null;
  }

  /// 结束日按“当地当天 23:59:59”换算成 UTC，避免偏移导致少一天。
  static String _encodeUntil(
    DateTime date,
    String timeZone,
    TimeZoneService service,
  ) {
    final int millis = service.wallTimeToUtcMillis(
      timeZone,
      year: date.year,
      month: date.month,
      day: date.day,
      hour: 23,
      minute: 59,
      second: 59,
    );
    final DateTime utc = DateTime.fromMillisecondsSinceEpoch(
      millis,
      isUtc: true,
    );
    String two(int value) => value.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}${two(utc.month)}'
        '${two(utc.day)}T${two(utc.hour)}${two(utc.minute)}'
        '${two(utc.second)}Z';
  }
}
