import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

/// tests for AuthApi
void main() {
  final instance = GooddayApi().getAuthApi();

  group(AuthApi, () {
    // 登录（设备上限 3 台，超出时优先踢同平台最旧的，其次踢全局最久未活跃的）
    //
    //Future<AuthTokens> login(LoginRequest loginRequest) async
    test('test login', () async {
      // TODO
    });

    // 登出当前设备（refreshToken 哈希进 KV 黑名单）
    //
    //Future logout(LogoutRequest logoutRequest) async
    test('test logout', () async {
      // TODO
    });

    // 用 refreshToken 换新的一对 token（轮换，旧 token 哈希进 KV 黑名单）
    //
    //Future<AuthTokens> refreshToken(RefreshRequest refreshRequest) async
    test('test refreshToken', () async {
      // TODO
    });

    // 注册并绑定第一台设备
    //
    //Future<AuthTokens> register(RegisterRequest registerRequest) async
    test('test register', () async {
      // TODO
    });
  });
}
