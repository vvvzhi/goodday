import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/sync/sync_status.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/features/shell/sync_status_bar.dart';

void main() {
  setUpAll(TimeZoneService.ensureInitialized);

  Future<void> pumpBar(
    WidgetTester tester, {
    required SyncStatus status,
    bool enabled = true,
    Stream<SyncStatus>? statusStream,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        syncEnabledProvider.overrideWithValue(enabled),
        syncStatusProvider.overrideWith(
          (Ref ref) => statusStream ?? Stream<SyncStatus>.value(status),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: SyncStatusBar())),
      ),
    );
    await tester.pump();
  }

  testWidgets('状态流尚未给出首个事件时显示同步中，而不是离线', (WidgetTester tester) async {
    final StreamController<SyncStatus> pending = StreamController<SyncStatus>();
    addTearDown(pending.close);
    await pumpBar(
      tester,
      status: const SyncStatusOffline(),
      statusStream: pending.stream,
    );

    expect(find.text('同步中…'), findsOneWidget);
    expect(find.textContaining('离线'), findsNothing);
  });

  testWidgets('未登录时显示本地模式', (WidgetTester tester) async {
    await pumpBar(tester, status: const SyncStatusOffline(), enabled: false);

    expect(find.textContaining('本地模式'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
  });

  testWidgets('普通错误给出「立即重试」', (WidgetTester tester) async {
    await pumpBar(
      tester,
      status: const SyncStatusError('服务器暂时不可用', retryAt: 1700000060000),
    );

    expect(find.textContaining('服务器暂时不可用'), findsOneWidget);
    expect(
      find.textContaining('服务器暂时不可用 ·'),
      findsOneWidget,
      reason: '应附带重试时刻',
    );
    expect(find.widgetWithText(TextButton, '立即重试'), findsOneWidget);
    expect(find.text('重新登录'), findsNothing);
  });

  testWidgets('401 且刷新失败：提示可能被移除，并引导重新登录', (WidgetTester tester) async {
    await pumpBar(
      tester,
      status: const SyncStatusError('登录已过期，请重新登录', requiresReauth: true),
    );

    expect(find.textContaining('这台设备可能已被移除'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '重新登录'), findsOneWidget);
    expect(find.text('立即重试'), findsNothing);
  });
}
