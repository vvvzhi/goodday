import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for DevicesApi
void main() {
  final instance = GooddayApi().getDevicesApi();

  group(DevicesApi, () {
    // 设备列表（最多 3 台）
    //
    //Future<ListDevices200Response> listDevices() async
    test('test listDevices', () async {
      // TODO
    });

    // 踢掉某台设备（其 refreshToken 立即失效）
    //
    //Future revokeDevice(String deviceId) async
    test('test revokeDevice', () async {
      // TODO
    });
  });
}
