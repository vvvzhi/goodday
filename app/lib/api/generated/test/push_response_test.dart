import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for PushResponse
void main() {
  final PushResponse? instance = /* PushResponse(...) */ null;
  // TODO add properties to the entity

  group(PushResponse, () {
    // 处理完后该用户的 rev 水位（客户端可据此判断是否还有别处写入）
    // int cursor
    test('to test the property `cursor`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int serverTime
    test('to test the property `serverTime`', () async {
      // TODO
    });

    // 是否落盘。只有 `atomic: true` 且存在未应用的 op 时才会是 `false`， 此时**没有任何行被写入**（rev 区间可能已被烧掉，属正常）。非原子请求恒为 `true`。
    // bool committed
    test('to test the property `committed`', () async {
      // TODO
    });

    // List<SyncOpResult> results
    test('to test the property `results`', () async {
      // TODO
    });
  });
}
