import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for AuthTokens
void main() {
  final AuthTokens? instance = /* AuthTokens(...) */ null;
  // TODO add properties to the entity

  group(AuthTokens, () {
    // JWT HS256，15 分钟；过期返回 `token_expired`，伪造/篡改返回 `token_invalid`
    // String accessToken
    test('to test the property `accessToken`', () async {
      // TODO
    });

    // 32 字节随机串（base64url），**不是 JWT**。D1 只存 `SHA-256(token)`， 永不存明文；轮换后旧 token 的哈希进 KV 黑名单，重放返回 `token_revoked`。
    // String refreshToken
    test('to test the property `refreshToken`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int accessExpiresAt
    test('to test the property `accessExpiresAt`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int refreshExpiresAt
    test('to test the property `refreshExpiresAt`', () async {
      // TODO
    });

    // User user
    test('to test the property `user`', () async {
      // TODO
    });

    // Device device
    test('to test the property `device`', () async {
      // TODO
    });
  });
}
