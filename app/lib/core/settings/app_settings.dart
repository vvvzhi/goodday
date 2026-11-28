import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 本机偏好设置（与账号无关，不参与同步）。
///
/// **只放非敏感数据**：`refreshToken` 一律走 `flutter_secure_storage`
/// （见 `core/auth/token_store.dart`），这里存的 JSON 是明文，禁止写入任何
/// 令牌、密码。
@immutable
class AppSettings {
  const AppSettings({
    this.weekStart = DateTime.monday,
    this.timeZone = '',
    this.defaultReminderMinutes = const <int>[15],
    this.serverBaseUrl = '',
    this.closeToTray = true,
    this.launchAtStartup = false,
    this.deviceId = '',
    this.deviceName = '',
    this.lastUserId = '',
  });

  /// 默认值：周一为一周起始、不指定时区（跟随设备）、默认提前 15 分钟提醒。
  static const AppSettings defaults = AppSettings();

  /// 一周起始日：`DateTime.monday`(1) … `DateTime.sunday`(7)。
  final int weekStart;

  /// 用户选择的 IANA 时区；空串表示“跟随设备”。
  final String timeZone;

  /// 新建事件的默认提醒（提前分钟数，可多个；空 = 不提醒）。
  final List<int> defaultReminderMinutes;

  /// 自建服务器地址（例如 `https://goodday.example.com`）。
  ///
  /// 修改后需重启应用才会重新创建 `Dio` 与同步引擎。
  final String serverBaseUrl;

  /// Windows：点关闭按钮是收进托盘（true）还是直接退出（false）。
  final bool closeToTray;

  /// Windows：开机自启（默认关闭，只能在设置里打开）。
  final bool launchAtStartup;

  /// 本机设备 id（uuidv7）。首次启动生成后固定不变，退出登录也不会清除，
  /// 否则每次重新登录都会在服务端占一个新的设备名额。
  final String deviceId;

  /// 登录时上报的设备名称（最多 3 台设备，名称用于在服务端区分）。
  final String deviceName;

  /// 最近一次成功登录的账号 id（服务端 `User.id`）。
  ///
  /// 本地库与同步游标**不区分账号**，所以登录另一个账号前必须先清空本地数据，
  /// 否则两个账号的日程会混在一起、outbox 还会把 A 的改动推到 B 的账号上。
  /// 空串表示还没登录过任何账号（纯本地使用）。
  final String lastUserId;

  AppSettings copyWith({
    int? weekStart,
    String? timeZone,
    List<int>? defaultReminderMinutes,
    String? serverBaseUrl,
    bool? closeToTray,
    bool? launchAtStartup,
    String? deviceId,
    String? deviceName,
    String? lastUserId,
  }) {
    return AppSettings(
      weekStart: weekStart ?? this.weekStart,
      timeZone: timeZone ?? this.timeZone,
      defaultReminderMinutes:
          defaultReminderMinutes ?? this.defaultReminderMinutes,
      serverBaseUrl: serverBaseUrl ?? this.serverBaseUrl,
      closeToTray: closeToTray ?? this.closeToTray,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      lastUserId: lastUserId ?? this.lastUserId,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'version': 1,
    'weekStart': weekStart,
    'timeZone': timeZone,
    'defaultReminderMinutes': defaultReminderMinutes,
    'serverBaseUrl': serverBaseUrl,
    'closeToTray': closeToTray,
    'launchAtStartup': launchAtStartup,
    'deviceId': deviceId,
    'deviceName': deviceName,
    'lastUserId': lastUserId,
  };

  String toJsonString() => jsonEncode(toJson());

  /// 容错解析：字段缺失/类型不对时回落到默认值，不因为一个坏字段丢掉全部设置。
  factory AppSettings.fromJson(Map<String, Object?> json) {
    const AppSettings fallback = AppSettings.defaults;
    final Object? weekStart = json['weekStart'];
    final Object? minutes = json['defaultReminderMinutes'];
    final List<int> parsedMinutes = minutes is List<Object?>
        ? <int>[
            for (final Object? value in minutes)
              if (value is num && value >= 0 && value <= _maxReminderMinutes)
                value.toInt(),
          ]
        : fallback.defaultReminderMinutes;

    return AppSettings(
      weekStart: weekStart is num && weekStart >= 1 && weekStart <= 7
          ? weekStart.toInt()
          : fallback.weekStart,
      timeZone: json['timeZone'] is String
          ? json['timeZone']! as String
          : fallback.timeZone,
      defaultReminderMinutes: _normalizeMinutes(parsedMinutes),
      serverBaseUrl: json['serverBaseUrl'] is String
          ? (json['serverBaseUrl']! as String).trim()
          : fallback.serverBaseUrl,
      closeToTray: json['closeToTray'] is bool
          ? json['closeToTray']! as bool
          : fallback.closeToTray,
      launchAtStartup: json['launchAtStartup'] is bool
          ? json['launchAtStartup']! as bool
          : fallback.launchAtStartup,
      deviceId: json['deviceId'] is String
          ? (json['deviceId']! as String).trim()
          : fallback.deviceId,
      deviceName: json['deviceName'] is String
          ? (json['deviceName']! as String).trim()
          : fallback.deviceName,
      lastUserId: json['lastUserId'] is String
          ? (json['lastUserId']! as String).trim()
          : fallback.lastUserId,
    );
  }

  static const int _maxReminderMinutes = 7 * 24 * 60;

  static List<int> _normalizeMinutes(List<int> minutes) {
    final List<int> sorted = <int>{...minutes}.toList()..sort();
    return List<int>.unmodifiable(sorted);
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.weekStart == weekStart &&
      other.timeZone == timeZone &&
      listEquals(other.defaultReminderMinutes, defaultReminderMinutes) &&
      other.serverBaseUrl == serverBaseUrl &&
      other.closeToTray == closeToTray &&
      other.launchAtStartup == launchAtStartup &&
      other.deviceId == deviceId &&
      other.deviceName == deviceName &&
      other.lastUserId == lastUserId;

  @override
  int get hashCode => Object.hash(
    weekStart,
    timeZone,
    Object.hashAll(defaultReminderMinutes),
    serverBaseUrl,
    closeToTray,
    launchAtStartup,
    deviceId,
    deviceName,
    lastUserId,
  );
}

/// 编译期指定的服务器地址（`--dart-define=GOODDAY_API_BASE_URL=...`）。
const String envApiBaseUrl = String.fromEnvironment('GOODDAY_API_BASE_URL');

/// 去掉首尾空格与末尾 `/`；空串保持空串。
String normalizeBaseUrl(String value) {
  String url = value.trim();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// 实际生效的服务器地址：编译期覆盖优先，其次设置里的值。
String resolveServerBaseUrl(AppSettings settings) {
  if (envApiBaseUrl.trim().isNotEmpty) return normalizeBaseUrl(envApiBaseUrl);
  return normalizeBaseUrl(settings.serverBaseUrl);
}

/// 设置存储抽象（测试用内存实现）。
abstract class SettingsStore {
  Future<AppSettings> read();

  Future<void> write(AppSettings settings);
}

/// 应用支持目录下的 `app_settings.json`（与数据库同目录）。
class FileSettingsStore implements SettingsStore {
  const FileSettingsStore({this.fileName = 'app_settings.json'});

  final String fileName;

  Future<File> resolveFile() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<AppSettings> read() async {
    try {
      final File file = await resolveFile();
      if (!await file.exists()) return AppSettings.defaults;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, Object?>) return AppSettings.defaults;
      return AppSettings.fromJson(decoded);
    } on Object catch (error) {
      debugPrint('读取设置失败，使用默认值：$error');
      return AppSettings.defaults;
    }
  }

  @override
  Future<void> write(AppSettings settings) async {
    final File file = await resolveFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(settings.toJsonString(), flush: true);
  }
}

/// 内存实现（单测 / 组件测试）。
class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore([this._settings = AppSettings.defaults]);

  AppSettings _settings;
  int writeCount = 0;

  AppSettings get current => _settings;

  @override
  Future<AppSettings> read() async => _settings;

  @override
  Future<void> write(AppSettings settings) async {
    _settings = settings;
    writeCount++;
  }
}

final Provider<SettingsStore> settingsStoreProvider = Provider<SettingsStore>(
  (Ref ref) => const FileSettingsStore(),
);

/// 当前生效的设置。
///
/// `build()` 返回默认值，`main()` 在 `runApp` 之前调用 [load] 注入磁盘内容；
/// 这样组件测试不需要碰文件系统。
class AppSettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => AppSettings.defaults;

  void load(AppSettings settings) => state = settings;

  /// 更新并异步落盘（失败只记日志，不影响本次会话）。
  Future<void> update(AppSettings next) async {
    if (next == state) return;
    state = next;
    try {
      await ref.read(settingsStoreProvider).write(next);
    } on Object catch (error) {
      debugPrint('保存设置失败：$error');
    }
  }

  Future<void> setWeekStart(int weekStart) {
    return update(state.copyWith(weekStart: weekStart));
  }

  Future<void> setDefaultReminderMinutes(List<int> minutes) {
    final List<int> sorted = <int>{...minutes}.toList()..sort();
    return update(
      state.copyWith(defaultReminderMinutes: List<int>.unmodifiable(sorted)),
    );
  }

  Future<void> setServerBaseUrl(String value) {
    return update(state.copyWith(serverBaseUrl: value.trim()));
  }

  Future<void> setCloseToTray(bool value) {
    return update(state.copyWith(closeToTray: value));
  }

  Future<void> setLaunchAtStartup(bool value) {
    return update(state.copyWith(launchAtStartup: value));
  }

  Future<void> setDeviceName(String value) {
    return update(state.copyWith(deviceName: value.trim()));
  }

  /// 记录「这个本地库现在装的是谁的账号数据」。换账号前由登录流程先清库。
  Future<void> setLastUserId(String value) {
    return update(state.copyWith(lastUserId: value.trim()));
  }

  /// 只负责持久化；调用方还要写 `appTimeZoneProvider`（它驱动展示与 RRULE 展开）。
  Future<void> setTimeZone(String ianaName) {
    return update(state.copyWith(timeZone: ianaName));
  }
}

final NotifierProvider<AppSettingsController, AppSettings> appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettings>(
      AppSettingsController.new,
    );
