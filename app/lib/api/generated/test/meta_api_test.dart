import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for MetaApi
void main() {
  final instance = GooddayApi().getMetaApi();

  group(MetaApi, () {
    // 健康检查（无需鉴权）
    //
    //Future<GetHealth200Response> getHealth() async
    test('test getHealth', () async {
      // TODO
    });
  });
}
