import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for PushRequest
void main() {
  final PushRequest? instance = /* PushRequest(...) */ null;
  // TODO add properties to the entity

  group(PushRequest, () {
    // String deviceId
    test('to test the property `deviceId`', () async {
      // TODO
    });

    // List<SyncOp> ops
    test('to test the property `ops`', () async {
      // TODO
    });

    // `true` = 全有或全无。服务端先做一次冲突预检（按实体类型各 1 条查询，至多 4 条）， 任一 op 命中 conflict/rejected 就**一行都不写**，返回 `committed: false`。 用于\"此次及以后\"拆分这种必须跨行一致的场景。
    // bool atomic (default value: false)
    test('to test the property `atomic`', () async {
      // TODO
    });
  });
}
