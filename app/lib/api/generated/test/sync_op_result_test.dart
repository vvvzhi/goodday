import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for SyncOpResult
void main() {
  final SyncOpResult? instance = /* SyncOpResult(...) */ null;
  // TODO add properties to the entity

  group(SyncOpResult, () {
    // String clientOpId
    test('to test the property `clientOpId`', () async {
      // TODO
    });

    // OpStatus status
    test('to test the property `status`', () async {
      // TODO
    });

    // 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。
    // int rev
    test('to test the property `rev`', () async {
      // TODO
    });

    // 该行最后一次变更的版本号。按用户单调递增、用户内唯一、不保证连续。 由 `users.rev_counter` 分配；墓碑（删除）同样会拿到新 rev。
    // int currentRev
    test('to test the property `currentRev`', () async {
      // TODO
    });

    // SyncOpData serverDocument
    test('to test the property `serverDocument`', () async {
      // TODO
    });

    // rejected 时的人类可读原因，如 `calendar_not_found`
    // String reason
    test('to test the property `reason`', () async {
      // TODO
    });
  });
}
