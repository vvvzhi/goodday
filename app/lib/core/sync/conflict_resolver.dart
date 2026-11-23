import '../../domain/entity_types.dart';

enum ConflictWinner { local, server }

/// 冲突判负规则（AGENTS.md / architecture）：
///
/// * 只用 `updatedAt` 定胜负，**严格大于**才算本地赢；
/// * 相等按设计服务端赢（避免两台设备无限互推）；
/// * 服务端是墓碑（`serverDocument == null`）时：本地删除直接结束；
///   本地是 upsert 则视为“本地明确要恢复”，重推（resurrect）；
/// * 本地赢 → 以 `currentRev` 作为新 `baseRev` 重推；服务端赢 → 覆盖本地。
class ConflictResolver {
  const ConflictResolver();

  ConflictWinner decide({
    required PendingChange local,
    required int? serverUpdatedAt,
    required bool serverDeleted,
  }) {
    if (serverDeleted) {
      return local.kind == SyncOpKind.delete
          ? ConflictWinner.server
          : ConflictWinner.local;
    }
    if (serverUpdatedAt == null) {
      // 服务端文档缺少 updatedAt（不应发生）：保守选择服务端，避免丢数据。
      return ConflictWinner.server;
    }
    return local.clientUpdatedAt > serverUpdatedAt
        ? ConflictWinner.local
        : ConflictWinner.server;
  }
}
