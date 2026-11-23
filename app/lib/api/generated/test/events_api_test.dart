import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for EventsApi
void main() {
  final instance = GooddayApi().getEventsApi();

  group(EventsApi, () {
    // 只读单条事件（含 overrides）
    //
    //Future<GetEvent200Response> getEvent(String eventId) async
    test('test getEvent', () async {
      // TODO
    });

    // 只读列事件（含重复主事件，**不展开**）
    //
    // 仅供排障与冷恢复使用。客户端正常路径是 `GET /v1/sync`； 提醒调度必须基于本地库 + 本地展开，不得依赖本接口。
    //
    //Future<ListEvents200Response> listEvents({ int from, int to, String calendarId, bool includeDeleted, int limit }) async
    test('test listEvents', () async {
      // TODO
    });
  });
}
