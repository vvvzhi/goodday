import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for PullResponse
void main() {
  final PullResponse? instance = /* PullResponse(...) */ null;
  // TODO add properties to the entity

  group(PullResponse, () {
    // 下一页的 `since`。等于本页最后一条变更的 `rev`； `changes` 为空时等于请求传入的 `since`（客户端据此判定\"没有新数据\"）。
    // int nextCursor
    test('to test the property `nextCursor`', () async {
      // TODO
    });

    // bool hasMore
    test('to test the property `hasMore`', () async {
      // TODO
    });

    // int oldestAvailableRev
    test('to test the property `oldestAvailableRev`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int serverTime
    test('to test the property `serverTime`', () async {
      // TODO
    });

    // List<Change> changes
    test('to test the property `changes`', () async {
      // TODO
    });
  });
}
