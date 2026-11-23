import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 本机登录态。
///
/// `refreshToken` 只允许放这里（Windows → DPAPI，Android → Keystore），
/// 严禁写 SharedPreferences 明文。
class AuthSession {
  const AuthSession({
    required this.userId,
    required this.deviceId,
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    required this.refreshExpiresAt,
  });

  final String userId;
  final String deviceId;
  final String accessToken;
  final String refreshToken;
  final int accessExpiresAt;
  final int refreshExpiresAt;
}

class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _kUserId = 'auth.userId';
  static const String _kDeviceId = 'auth.deviceId';
  static const String _kAccessToken = 'auth.accessToken';
  static const String _kRefreshToken = 'auth.refreshToken';
  static const String _kAccessExpiresAt = 'auth.accessExpiresAt';
  static const String _kRefreshExpiresAt = 'auth.refreshExpiresAt';

  final FlutterSecureStorage _storage;

  Future<AuthSession?> read() async {
    final Map<String, String> values = await _storage.readAll();
    final String? userId = values[_kUserId];
    final String? deviceId = values[_kDeviceId];
    final String? accessToken = values[_kAccessToken];
    final String? refreshToken = values[_kRefreshToken];
    if (userId == null ||
        deviceId == null ||
        accessToken == null ||
        refreshToken == null) {
      return null;
    }
    return AuthSession(
      userId: userId,
      deviceId: deviceId,
      accessToken: accessToken,
      refreshToken: refreshToken,
      accessExpiresAt: int.tryParse(values[_kAccessExpiresAt] ?? '') ?? 0,
      refreshExpiresAt: int.tryParse(values[_kRefreshExpiresAt] ?? '') ?? 0,
    );
  }

  Future<void> save(AuthSession session) async {
    await _storage.write(key: _kUserId, value: session.userId);
    await _storage.write(key: _kDeviceId, value: session.deviceId);
    await _storage.write(key: _kAccessToken, value: session.accessToken);
    await _storage.write(key: _kRefreshToken, value: session.refreshToken);
    await _storage.write(
      key: _kAccessExpiresAt,
      value: '${session.accessExpiresAt}',
    );
    await _storage.write(
      key: _kRefreshExpiresAt,
      value: '${session.refreshExpiresAt}',
    );
  }

  Future<void> clear() async {
    await _storage.delete(key: _kUserId);
    await _storage.delete(key: _kDeviceId);
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kAccessExpiresAt);
    await _storage.delete(key: _kRefreshExpiresAt);
  }
}
