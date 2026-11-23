import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/reminders/notification_gateway.dart';
import 'package:goodday/core/reminders/reminder_manifest.dart';
import 'package:goodday/core/reminders/reminder_scheduler.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/features/settings/reminder_diagnostics_sheet.dart';

class _FakeGateway implements NotificationGateway {
  final List<ReminderNotification> scheduled = <ReminderNotification>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> schedule(ReminderNotification notification) async =>
      scheduled.add(notification);

  @override
  Future<void> show({
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async {}
}

/// 诊断面板的两种状态：调度器未装配（组件测试环境）与已装配。
///
/// 未装配分支很重要：组件测试里没有通知插件，面板必须能正常渲染而不是
/// 因为平台通道缺失而抛异常。
void main() {
  setUpAll(TimeZoneService.ensureInitialized);

  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());

  tearDown(() => db.close());

  Future<void> pumpSheet(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: ReminderDiagnosticsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('未装配调度器时给出提示，不显示操作区', (WidgetTester tester) async {
    final ProviderContainer container = ProviderContainer();

    await pumpSheet(tester, container);

    expect(find.text('提醒调度'), findsOneWidget);
    expect(find.text('提醒调度器尚未装配（当前运行环境没有通知插件）。'), findsOneWidget);
    expect(find.text('立即重算'), findsNothing);

    // 卸载，避免 drift / 定时器在测试结束后仍然存活。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('装配后显示时区、窗口与已调度条数', (WidgetTester tester) async {
    final ProviderContainer container = ProviderContainer();
    final _FakeGateway gateway = _FakeGateway();
    final ReminderScheduler scheduler = ReminderScheduler(
      store: LocalStore(db),
      gateway: gateway,
      manifest: MemoryReminderManifest(),
      timeZone: () => 'Asia/Shanghai',
    );
    addTearDown(scheduler.dispose);
    container.read(reminderSchedulerProvider.notifier).attach(scheduler);

    await pumpSheet(tester, container);

    expect(find.text('Asia/Shanghai'), findsOneWidget);
    expect(find.text('现在起 14 天'), findsOneWidget);
    expect(find.text('暂无（窗口内没有启用的提醒）'), findsOneWidget);
    expect(find.text('立即重算'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('点「立即重算」会跑一轮同步并回显结果', (WidgetTester tester) async {
    final ProviderContainer container = ProviderContainer();
    final ReminderScheduler scheduler = ReminderScheduler(
      store: LocalStore(db),
      gateway: _FakeGateway(),
      manifest: MemoryReminderManifest(),
      timeZone: () => 'Asia/Shanghai',
    );
    addTearDown(scheduler.dispose);
    container.read(reminderSchedulerProvider.notifier).attach(scheduler);

    await pumpSheet(tester, container);
    await tester.tap(find.text('立即重算'));
    await tester.pumpAndSettle();

    expect(find.text('重算完成：计划 0 条，新调度 0 条，取消 0 条'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
