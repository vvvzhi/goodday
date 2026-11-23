import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for SyncOp
void main() {
  final SyncOp? instance = /* SyncOp(...) */ null;
  // TODO add properties to the entity

  group(SyncOp, () {
    // 客户端生成的幂等键，uuidv7；30 天内重放返回 duplicate
    // String clientOpId
    test('to test the property `clientOpId`', () async {
      // TODO
    });

    // EntityType entity
    test('to test the property `entity`', () async {
      // TODO
    });

    // SyncOpKind op
    test('to test the property `op`', () async {
      // TODO
    });

    // String id
    test('to test the property `id`', () async {
      // TODO
    });

    // 客户端所知的该行当前 rev。新建时传 `null`（若 id 已存在则 conflict）。 与 `entity` 类型无关，针对具体 id。
    // int baseRev
    test('to test the property `baseRev`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int clientUpdatedAt
    test('to test the property `clientUpdatedAt`', () async {
      // TODO
    });

    // SyncOpData data
    test('to test the property `data`', () async {
      // TODO
    });
  });
}
