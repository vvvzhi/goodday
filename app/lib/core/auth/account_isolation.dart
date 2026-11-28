import '../db/database.dart';

/// 账号切换时的本地数据隔离。
///
/// 本地库与同步游标是**单账号**的：`events` / `outbox` / `sync_meta.cursor`
/// 都不带 `user_id`。如果换账号时不清空，会出现两类事故：
///
/// 1. 上一个账号的日程出现在新账号的视图里（看起来像“串号”）；
/// 2. 更严重的是 outbox 里还压着上一个账号的待推送改动，登录后会被推到
///    新账号的服务器数据上，且带错 `baseRev`，直接造成数据错乱。
///
/// 因此规则是：**记录的 `lastUserId` 非空且与本次登录的 `userId` 不同**时，
/// 先清库再登录。`lastUserId` 为空（这台设备从没登录过）时不清：此时本地数据
/// 属于“纯本地”使用，登录后并入本账号是符合预期的，也不会丢用户的日程。
class AccountIsolation {
  const AccountIsolation(this._database);

  final AppDatabase _database;

  /// 平台相关的展示位置对 `lastUserId` 无要求，纯判断，可在 UI 里先问用户。
  static bool needsWipe({required String lastUserId, required String userId}) {
    return lastUserId.isNotEmpty && lastUserId != userId;
  }

  /// 清空业务行、outbox 与同步游标（不碰 `app_settings.json` 与令牌）。
  Future<void> wipe() => _database.wipeAll();
}
