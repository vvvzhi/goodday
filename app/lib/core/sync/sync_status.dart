import 'package:meta/meta.dart';

/// 对 UI 暴露的同步状态（Riverpod 里是 `StreamProvider<SyncStatus>`）。
@immutable
sealed class SyncStatus {
  const SyncStatus();
}

/// 离线：不做重试，等网络恢复（connectivity 变化）再触发。
final class SyncStatusOffline extends SyncStatus {
  const SyncStatusOffline();
}

/// 正在同步（pull 或 push 进行中）。
final class SyncStatusSyncing extends SyncStatus {
  const SyncStatusSyncing();
}

/// 已完成一次同步，`at` 是完成时刻（UTC 毫秒）。
final class SyncStatusSynced extends SyncStatus {
  const SyncStatusSynced(this.at);

  final int at;
}

/// 同步失败；`retryAt` 是下一次自动重试的时刻（UTC 毫秒），null 表示不会自动重试。
final class SyncStatusError extends SyncStatus {
  const SyncStatusError(this.message, {this.retryAt});

  final String message;
  final int? retryAt;
}
