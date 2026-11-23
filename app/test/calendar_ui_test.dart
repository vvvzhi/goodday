import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/app.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
import 'package:goodday/core/providers.dart';
import 'package:goodday/core/repositories/calendar_repository.dart';
import 'package:goodday/core/repositories/event_repository.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';
import 'package:goodday/features/common/event_tile.dart';
import 'package:goodday/features/editor/event_editor_panel.dart';
import 'package:goodday/features/state/event_queries.dart';
import 'package:goodday/features/state/view_state.dart';

/// UI 冒烟测试：内存数据库 + 真实 provider 装配，不依赖网络与磁盘。
void main() {
  setUpAll(() {
    TimeZoneService.ensureInitialized();
    // 每个用例新建一个内存库，drift 的“多实例”警告在这里没有意义。
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());

  Future<void> seedCalendar() async {
    await CalendarRepository(LocalStore(db))
        .create(name: '我的日历', color: '#2F6FEB', isDefault: true);
  }

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const GoodDayApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 主动卸载：让 drift 的流在测试内关闭（否则零延迟 timer 会留到测试之后）。
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('桌面三栏：新建 → 详情显示 → 删除确认', (WidgetTester tester) async {
    await seedCalendar();
    await pumpApp(tester, const Size(1280, 900));

    // 三栏都在。
    expect(find.text('我的日历'), findsOneWidget);
    expect(find.text('本地模式 · 未登录，数据只保存在这台设备'), findsOneWidget);
    expect(find.byType(EventTile), findsNothing);

    await tester.tap(find.byTooltip('在这一天新建事件'));
    await tester.pumpAndSettle();
    expect(find.text('新建事件'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '标题'), '产品评审');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    // 保存后面板关闭，右栏当天概览里出现这条事件。
    expect(find.text('新建事件'), findsNothing);
    expect(
      find.descendant(of: find.byType(EventTile), matching: find.text('产品评审')),
      findsOneWidget,
    );

    // 点事件进入编辑，删除需要二次确认。
    await tester.tap(find.byType(EventTile).first);
    await tester.pumpAndSettle();
    expect(find.text('编辑事件'), findsOneWidget);
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    expect(find.text('删除事件？'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();
    expect(find.byType(EventTile), findsNothing);

    await unmount(tester);
  });

  testWidgets('手机单栏：底部导航切视图，FAB 打开底部弹层编辑器', (WidgetTester tester) async {
    await seedCalendar();
    await pumpApp(tester, const Size(420, 860));

    // 单栏没有侧边栏，有底部导航与 FAB。
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('我的日历'), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await tester.tap(find.text('列表'));
    await tester.pumpAndSettle();
    expect(find.textContaining('这段时间没有安排'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.byType(EventEditorPanel), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, '取消'));
    await tester.pumpAndSettle();
    expect(find.byType(EventEditorPanel), findsNothing);
    // 关闭弹层后仍停留在列表视图。
    expect(find.text('列表'), findsWidgets);

    await unmount(tester);
  });

  testWidgets('流式刷新：外部写入后不需要手动刷新', (WidgetTester tester) async {
    await seedCalendar();
    await pumpApp(tester, const Size(1280, 900));

    final EventRepository events = EventRepository(LocalStore(db));
    final Calendar calendar = (await CalendarRepository(
      LocalStore(db),
    ).list()).single;
    final DateTime now = DateTime.now();
    final int start = const TimeZoneService().wallTimeToUtcMillis(
      'UTC',
      year: now.year,
      month: now.month,
      day: now.day,
      hour: 10,
    );

    await events.create(
      calendarId: calendar.id,
      title: '外部写入的事件',
      startUtc: start,
      endUtc: start + const Duration(hours: 1).inMilliseconds,
      timezone: 'UTC',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(EventTile),
        matching: find.text('外部写入的事件'),
      ),
      findsOneWidget,
    );

    await unmount(tester);
  });

  test('搜索与日历筛选作用于窗口内实例', () async {
    await seedCalendar();
    final ProviderContainer container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final Calendar calendar =
        (await container.read(calendarRepositoryProvider).list()).single;
    final int start = const TimeZoneService().wallTimeToUtcMillis(
      'UTC',
      year: 2026,
      month: 3,
      day: 8,
      hour: 9,
    );
    await container
        .read(eventRepositoryProvider)
        .create(
          calendarId: calendar.id,
          title: '季度复盘',
          startUtc: start,
          endUtc: start + const Duration(hours: 1).inMilliseconds,
          timezone: 'UTC',
          description: '准备材料',
        );

    final UtcRange range = UtcRange(
      startUtc: start - const Duration(hours: 12).inMilliseconds,
      endUtc: start + const Duration(days: 1).inMilliseconds,
    );

    // autoDispose provider 需要保持订阅，否则 future 会被提前释放。
    container.listen(instancesProvider(range), (_, _) {});
    container.listen(calendarsProvider, (_, _) {});
    container.listen(filteredRangeInstancesProvider(range), (_, _) {});
    await container.read(instancesProvider(range).future);
    await container.read(calendarsProvider.future);

    AsyncValue<List<EventInstance>> visible() =>
        container.read(filteredRangeInstancesProvider(range));
    Iterable<String> titles() =>
        visible().value!.map((EventInstance e) => e.title);

    expect(titles(), <String>['季度复盘']);

    // 备注也参与搜索。
    container.read(searchQueryProvider.notifier).update('准备材料');
    expect(visible().value, hasLength(1));
    container.read(searchQueryProvider.notifier).update('不存在的关键词');
    expect(visible().value, isEmpty);

    container.read(searchQueryProvider.notifier).clear();
    expect(visible().value, hasLength(1));
    container.read(hiddenCalendarsProvider.notifier).toggle(calendar.id);
    expect(visible().value, isEmpty);
  });
}
