import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/domain.dart';

/// `List<String>` ↔ JSON 字符串。Drift 没有原生数组列，SQLite 也不建议用关联表
/// 存这种“随行整体替换”的小列表（和 `Event.tagIds` 的服务端语义一致）。
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) {
    final Object? decoded = jsonDecode(fromDb);
    if (decoded is! List) return const <String>[];
    return decoded.whereType<String>().toList(growable: false);
  }

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// `List<Reminder>` ↔ JSON 字符串。
class ReminderListConverter extends TypeConverter<List<Reminder>, String> {
  const ReminderListConverter();

  @override
  List<Reminder> fromSql(String fromDb) {
    final Object? decoded = jsonDecode(fromDb);
    if (decoded is! List) return const <Reminder>[];
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map(
          (Map<Object?, Object?> item) =>
              Reminder.fromJson(item.cast<String, Object?>()),
        )
        .toList(growable: false);
  }

  @override
  String toSql(List<Reminder> value) => jsonEncode(
    value.map((Reminder reminder) => reminder.toJson()).toList(growable: false),
  );
}
