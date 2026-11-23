/// 提醒通知 id 的生成规则（纯函数，可单测）。
///
/// `flutter_local_notifications` 用 `int` 标识一条通知，且**同一个 id 再调度
/// 一次会覆盖上一条**（Android / Windows 的 `AddToSchedule` 都是这样）。
/// 因此 id 必须满足：
///
/// * 跨进程、跨重启稳定 —— 否则重建窗口后无法取消旧通知；
/// * 只由「事件 + 实例 + 第几条提醒」决定 —— 编辑提醒时间时 id 不变，
///   重新调度即可原地覆盖，避免留下“幽灵提醒”；
/// * 同一实例的多个提醒互不相同 —— 用提醒在 `EventInstance.reminders`
///   里的**原始下标**区分（不是“第几个已启用”，这样开关提醒不会串位）。
library;

/// 诊断面板里“测试提醒”占用的 id 区间：`1..99`。
const int probeNotificationIdBase = 1;

/// 测试提醒最多同时存在 9 条（10 秒 / 1 分钟 / 5 分钟 / 1 小时 …）。
const int probeNotificationIdCount = 9;

/// 业务通知 id 的下界（避开上面预留的调试区间）。
const int _minNotificationId = 100;

/// 业务通知 id 的上界：Java `int` 的正数部分。
const int _maxNotificationId = 0x7FFFFFFF;

/// 由「事件 id + 实例开始时刻 + 提醒下标」生成稳定的通知 id。
///
/// 用 FNV-1a 32 位哈希后压到 `[100, 2^31)`，跨平台（Dart VM / Android /
/// Windows）结果一致，且不依赖 `Object.hashCode` 那种每次进程都变的实现。
int notificationIdFor({
  required String eventId,
  required int occurrenceStartUtc,
  required int reminderIndex,
}) {
  final int hash = _fnv1a('$eventId|$occurrenceStartUtc|$reminderIndex');
  return _minNotificationId + hash % (_maxNotificationId - _minNotificationId);
}

/// 测试提醒用的 id（`slot` 从 0 开始，最多 [probeNotificationIdCount] 个）。
int probeNotificationId(int slot) {
  assert(slot >= 0 && slot < probeNotificationIdCount);
  return probeNotificationIdBase + slot % probeNotificationIdCount;
}

int _fnv1a(String input) {
  int hash = 0x811C9DC5;
  for (final int unit in input.codeUnits) {
    hash ^= unit;
    // 32 位无符号乘法：先乘再截断，避免 Dart 任意精度整数无限增长。
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}
