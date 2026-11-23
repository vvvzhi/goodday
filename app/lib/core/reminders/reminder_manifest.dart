import 'dart:convert';
import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 已经成功交给系统的提醒（本地清单）。
///
/// 为什么不用插件的 `pendingNotificationRequests()`：
/// * Windows 的该接口要求 package identity（MSIX），未打包的 exe 读不到；
/// * 后台 isolate 里也要能读到，文件比平台通道更简单；
/// * 清单是纯 JSON，diff 逻辑可以直接用内存实现单测。
@immutable
class ScheduledReminderRecord {
  const ScheduledReminderRecord({
    required this.notificationId,
    required this.eventId,
    required this.occurrenceStartUtc,
    required this.triggerUtc,
    required this.fingerprint,
    this.title = '',
  });

  final int notificationId;
  final String eventId;
  final int occurrenceStartUtc;
  final int triggerUtc;

  /// 见 `reminderFingerprint`：内容变了但 id 没变时要重新调度。
  final int fingerprint;

  /// 仅用于诊断面板展示，不参与 diff。
  final String title;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': notificationId,
    'eventId': eventId,
    'occurrenceStart': occurrenceStartUtc,
    'trigger': triggerUtc,
    'fingerprint': fingerprint,
    'title': title,
  };

  static ScheduledReminderRecord? tryFromJson(Map<String, Object?> json) {
    final Object? id = json['id'];
    final Object? eventId = json['eventId'];
    final Object? occurrence = json['occurrenceStart'];
    final Object? trigger = json['trigger'];
    if (id is! num || eventId is! String || occurrence is! num) return null;
    if (trigger is! num) return null;
    final Object? fingerprint = json['fingerprint'];
    return ScheduledReminderRecord(
      notificationId: id.toInt(),
      eventId: eventId,
      occurrenceStartUtc: occurrence.toInt(),
      triggerUtc: trigger.toInt(),
      fingerprint: fingerprint is num ? fingerprint.toInt() : 0,
      title: json['title'] is String ? json['title']! as String : '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduledReminderRecord &&
      other.notificationId == notificationId &&
      other.eventId == eventId &&
      other.occurrenceStartUtc == occurrenceStartUtc &&
      other.triggerUtc == triggerUtc &&
      other.fingerprint == fingerprint &&
      other.title == title;

  @override
  int get hashCode => Object.hash(
    notificationId,
    eventId,
    occurrenceStartUtc,
    triggerUtc,
    fingerprint,
    title,
  );
}

/// 清单文件的内容。
@immutable
class ReminderManifestData {
  const ReminderManifestData({
    required this.timeZone,
    required this.entries,
    this.savedAtUtc,
  });

  static const ReminderManifestData empty = ReminderManifestData(
    timeZone: 'UTC',
    entries: <ScheduledReminderRecord>[],
  );

  /// 写入时的展示时区（IANA）。后台 isolate 靠它格式化通知正文。
  final String timeZone;

  final List<ScheduledReminderRecord> entries;
  final int? savedAtUtc;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': 1,
    'timeZone': timeZone,
    'savedAt': savedAtUtc,
    'entries': <Map<String, Object?>>[
      for (final ScheduledReminderRecord entry in entries) entry.toJson(),
    ],
  };

  String toJsonString() => jsonEncode(toJson());

  /// 容错解析：任何一条坏数据都跳过，不因为清单损坏而丢掉整个窗口。
  static ReminderManifestData fromJsonString(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) return empty;
    final Object? entries = decoded['entries'];
    final List<ScheduledReminderRecord> parsed = <ScheduledReminderRecord>[];
    if (entries is List<Object?>) {
      for (final Object? entry in entries) {
        if (entry is! Map<String, Object?>) continue;
        final ScheduledReminderRecord? record =
            ScheduledReminderRecord.tryFromJson(entry);
        if (record != null) parsed.add(record);
      }
    }
    final Object? savedAt = decoded['savedAt'];
    return ReminderManifestData(
      timeZone: decoded['timeZone'] is String
          ? decoded['timeZone']! as String
          : 'UTC',
      entries: parsed,
      savedAtUtc: savedAt is num ? savedAt.toInt() : null,
    );
  }
}

/// 清单存储抽象（测试用内存实现）。
abstract class ReminderManifest {
  Future<ReminderManifestData> read();

  Future<void> write(ReminderManifestData data);
}

/// 应用支持目录下的 `scheduled_reminders.json`。
///
/// 与数据库同目录：后台 isolate 用 `path_provider` 也能定位到同一个文件。
class FileReminderManifest implements ReminderManifest {
  const FileReminderManifest({this.fileName = 'scheduled_reminders.json'});

  final String fileName;

  Future<File> resolveFile() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<ReminderManifestData> read() async {
    try {
      final File file = await resolveFile();
      if (!await file.exists()) return ReminderManifestData.empty;
      return ReminderManifestData.fromJsonString(await file.readAsString());
    } on Object {
      return ReminderManifestData.empty;
    }
  }

  @override
  Future<void> write(ReminderManifestData data) async {
    final File file = await resolveFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(data.toJsonString(), flush: true);
  }
}

/// 内存实现（单测 / 诊断）。
class MemoryReminderManifest implements ReminderManifest {
  ReminderManifestData _data = ReminderManifestData.empty;

  int writeCount = 0;

  @override
  Future<ReminderManifestData> read() async => _data;

  @override
  Future<void> write(ReminderManifestData data) async {
    _data = data;
    writeCount++;
  }
}
