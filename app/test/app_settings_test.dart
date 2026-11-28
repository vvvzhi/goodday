import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/settings/app_settings.dart';

void main() {
  group('AppSettings 序列化', () {
    test('往返 JSON 保留全部字段', () {
      const AppSettings settings = AppSettings(
        weekStart: DateTime.sunday,
        timeZone: 'Asia/Shanghai',
        defaultReminderMinutes: <int>[5, 15],
        serverBaseUrl: 'https://goodday.example.com',
        closeToTray: false,
        launchAtStartup: true,
        deviceId: '0193a7b4-0000-7000-8000-000000000001',
        deviceName: '办公电脑',
        lastUserId: 'user-9',
      );

      final AppSettings parsed = AppSettings.fromJson(settings.toJson());

      expect(parsed, settings);
    });

    test('坏字段逐个回落到默认值，不整份丢弃', () {
      final AppSettings parsed = AppSettings.fromJson(<String, Object?>{
        'weekStart': 9,
        'timeZone': 42,
        'defaultReminderMinutes': <Object?>['15', 10, -1, 999999],
        'serverBaseUrl': '  https://goodday.example.com  ',
        'closeToTray': 'yes',
        'launchAtStartup': null,
      });

      expect(parsed.weekStart, AppSettings.defaults.weekStart);
      expect(parsed.timeZone, AppSettings.defaults.timeZone);
      // 只保留合法数字，并排序去重。
      expect(parsed.defaultReminderMinutes, <int>[10]);
      expect(parsed.serverBaseUrl, 'https://goodday.example.com');
      expect(parsed.closeToTray, AppSettings.defaults.closeToTray);
      expect(parsed.launchAtStartup, AppSettings.defaults.launchAtStartup);
      expect(parsed.deviceId, AppSettings.defaults.deviceId);
      expect(parsed.deviceName, AppSettings.defaults.deviceName);
      expect(parsed.lastUserId, AppSettings.defaults.lastUserId);
    });

    test('默认提醒去重、排序，并滤掉超过 7 天的值', () {
      final AppSettings parsed = AppSettings.fromJson(<String, Object?>{
        'defaultReminderMinutes': <Object?>[
          30,
          5,
          30,
          7 * 24 * 60,
          7 * 24 * 60 + 1,
        ],
      });

      expect(parsed.defaultReminderMinutes, <int>[5, 30, 7 * 24 * 60]);
    });

    test('copyWith 只改指定字段', () {
      const AppSettings base = AppSettings();
      final AppSettings next = base.copyWith(weekStart: DateTime.sunday);

      expect(next.weekStart, DateTime.sunday);
      expect(next.timeZone, base.timeZone);
      expect(next.closeToTray, base.closeToTray);
      expect(next.defaultReminderMinutes, base.defaultReminderMinutes);
    });

    test('默认关闭开机自启、默认收进托盘', () {
      expect(AppSettings.defaults.launchAtStartup, isFalse);
      expect(AppSettings.defaults.closeToTray, isTrue);
      expect(AppSettings.defaults.weekStart, DateTime.monday);
      expect(AppSettings.defaults.deviceId, isEmpty);
      expect(AppSettings.defaults.lastUserId, isEmpty);
    });

    test('服务器地址去掉末尾斜杠，空串保持空串', () {
      expect(
        normalizeBaseUrl('  https://goodday.example.com/  '),
        'https://goodday.example.com',
      );
      expect(
        normalizeBaseUrl(' https://goodday.example.com/// '),
        'https://goodday.example.com',
      );
      expect(normalizeBaseUrl('   '), '');
      expect(
        resolveServerBaseUrl(
          const AppSettings(serverBaseUrl: 'https://goodday.example.com/'),
        ),
        'https://goodday.example.com',
      );
    });
  });

  group('AppSettingsController', () {
    test('load 注入磁盘内容，update 落盘', () async {
      final MemorySettingsStore store = MemorySettingsStore();
      final ProviderContainer container = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      expect(container.read(appSettingsProvider), AppSettings.defaults);

      container
          .read(appSettingsProvider.notifier)
          .load(
            const AppSettings(
              timeZone: 'Europe/Berlin',
              weekStart: DateTime.sunday,
            ),
          );
      expect(container.read(appSettingsProvider).timeZone, 'Europe/Berlin');
      expect(store.writeCount, 0, reason: 'load 不应该回写磁盘');

      await container
          .read(appSettingsProvider.notifier)
          .setDefaultReminderMinutes(<int>[30, 10]);

      expect(container.read(appSettingsProvider).defaultReminderMinutes, <int>[
        10,
        30,
      ]);
      expect(store.current.defaultReminderMinutes, <int>[10, 30]);
      expect(store.writeCount, 1);
    });

    test('值没变时不重复落盘', () async {
      final MemorySettingsStore store = MemorySettingsStore();
      final ProviderContainer container = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      await container
          .read(appSettingsProvider.notifier)
          .update(AppSettings.defaults);
      expect(store.writeCount, 0);
    });

    test('写盘失败不影响内存中的设置', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(_FailingStore())],
      );
      addTearDown(container.dispose);

      await container
          .read(appSettingsProvider.notifier)
          .setServerBaseUrl('https://goodday.example.com');

      expect(
        container.read(appSettingsProvider).serverBaseUrl,
        'https://goodday.example.com',
      );
    });
  });
}

class _FailingStore implements SettingsStore {
  @override
  Future<AppSettings> read() async => AppSettings.defaults;

  @override
  Future<void> write(AppSettings settings) async {
    throw const FileSystemException('disk is full');
  }
}
