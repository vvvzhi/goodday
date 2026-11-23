import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for MeApi
void main() {
  final instance = GooddayApi().getMeApi();

  group(MeApi, () {
    // 当前账号信息
    //
    //Future<User> getMe() async
    test('test getMe', () async {
      // TODO
    });

    // 修改账号资料（不进入同步流，仅本机缓存）
    //
    //Future<User> patchMe(PatchMeRequest patchMeRequest) async
    test('test patchMe', () async {
      // TODO
    });
  });
}
