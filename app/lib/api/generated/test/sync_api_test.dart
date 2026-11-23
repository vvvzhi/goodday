import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for SyncApi
void main() {
  final instance = GooddayApi().getSyncApi();

  group(SyncApi, () {
    // 增量拉取（rev > since 的全部变更，按 rev 升序）
    //
    // 数据源是服务端的 `change_log`（追加式变更流），`since` 是游标语义： 返回 `rev > since` 的变更，按 `rev` 升序。  * 返回空页时 `nextCursor` 与请求的 `since` **相同**，`hasMore=false`。 * `op='delete'` 的变更表现为 `deleted: true` + `data: null`。 * 同一实体在一个窗口内被多次修改会出现多条变更，客户端按 `rev` 升序回放。 * 游标推进规则：客户端必须在本地事务提交后才把 `nextCursor` 写入本地。  若 `since < oldestAvailableRev`（`change_log` 已过 180 天保留期）返回 `409 cursor_too_old`，客户端应清空本地库并以 `since=0` 全量重拉。
    //
    //Future<PullResponse> pullChanges({ int since, int limit }) async
    test('test pullChanges', () async {
      // TODO
    });

    // 批量推送变更（逐条幂等 + baseRev 乐观并发）
    //
    // * 单次 ≤ 200 条 ops，请求体 ≤ 256KB。 * 按数组顺序应用；每条成功的 op 分配一个独立 rev。 * 单条失败不影响其他 op（逐条结果）。 * 相同 `clientOpId` 在 30 天内重放返回 `duplicate` 与原始结果，**不再写任何行**。 * `atomic: true` 时改为全有或全无（用于\"此次及以后\"拆分）：先预检全部 `baseRev`，   任一 op 不通过则 `committed: false` 且不写任何行。
    //
    //Future<PushResponse> pushChanges(PushRequest pushRequest) async
    test('test pushChanges', () async {
      // TODO
    });
  });
}
