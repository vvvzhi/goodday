import 'package:meta/meta.dart';

import 'json.dart';

/// 提醒配置。只在设备本地调度，服务端仅做同步存储。
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.minutesBefore,
    required this.enabled,
  });

  factory Reminder.fromJson(Map<String, Object?> json) {
    return Reminder(
      id: readString(json, 'id'),
      minutesBefore: readInt(json, 'minutesBefore'),
      enabled: readBool(json, 'enabled'),
    );
  }

  final String id;
  final int minutesBefore;
  final bool enabled;

  /// 推送 payload 的字段集合必须与服务端 `reminderSchema`（strict）一致。
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'minutesBefore': minutesBefore,
    'enabled': enabled,
  };

  Reminder copyWith({String? id, int? minutesBefore, bool? enabled}) {
    return Reminder(
      id: id ?? this.id,
      minutesBefore: minutesBefore ?? this.minutesBefore,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.minutesBefore == minutesBefore &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, minutesBefore, enabled);

  @override
  String toString() => 'Reminder($id, -$minutesBefore min, enabled=$enabled)';
}
