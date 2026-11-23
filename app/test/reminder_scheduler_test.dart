import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
import 'package:goodday/core/reminders/notification_gateway.dart';
import 'package:goodday/core/reminders/notification_id.dart';
import 'package:goodday/core/reminders/reminder_manifest.dart';
import 'package:goodday/core/reminders/reminder_scheduler.dart';
import 'package:goodday/core/repositories/event_repository.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';

class _FakeGateway implements NotificationGateway {
  final List<ReminderNotification> scheduled = <ReminderNotification>[];
  final List<int> cancelled = <int>[];
  final Set<int> failingIds = <int>{};
  int initializeCount = 0;

  @override
  Future<void> initialize() async => initializeCount++;

  @override
  Future<void> schedule(ReminderNotification notification) async {
    if (failingIds.contains(notification.notificationId)) {
      throw StateError('schedule failed');
    }
    scheduled.add(notification);
  }

  @override
  Future<void> show({
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async =>
      cancelled.add(notificationId);
}

void main() {
  const TimeZoneService zones = TimeZoneService();

  setUpAll(TimeZoneService.ensureInitialized);

  late AppDatabase db;
  late LocalStore store;
  late EventRepository events;
  late MemoryReminderManifest manifest;
  late _FakeGateway gateway;
  late ReminderScheduler scheduler;
  late int clock;

  int wall(int y, int m, int d, [int h = 0, int min = 0]) =>
      zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: y,
        month: m,
        day: d,
        hour: h,
        minute: min,
      );

  Reminder reminder(int minutes, {String? id}) =>
      Reminder(id: id ?? 'r$minutes', minutesBefore: minutes, enabled: true);

  setUp(() {
    clock = wall(2026, 5, 1, 7);
    db = AppDatabase.memory();
    store = LocalStore(db, now: () => clock);
    events = EventRepository(store);
    manifest = MemoryReminderManifest();
    gateway = _FakeGateway();
    scheduler = ReminderScheduler(
      store: store,
      gateway: gateway,
      manifest: manifest,
      timeZone: () => 'Asia/Shanghai',
      now: () => clock,
    );
  });

  tearDown(() async {
    scheduler.dispose();
    await db.close();
  });

  Future<Event> createEvent({
    String title = '周会',
    int start = 0,
    List<Reminder>? reminders,
  }) {
    final int startUtc = start == 0 ? wall(2026, 5, 1, 9) : start;
    return events.create(
      calendarId: 'cal1',
      title: title,
      startUtc: startUtc,
      endUtc: startUtc + 60 * 60 * 1000,
      timezone: 'Asia/Shanghai',
      reminders: reminders ?? <Reminder>[reminder(15), reminder(0)],
    );
  }

  test('首次重算：窗口内的所有提醒都调度，并写入清单', () async {
    final Event event = await createEvent();

    final ReminderSyncResult result = await scheduler.syncNow();

    expect(result.planned, 2);
    expect(result.scheduled, 2);
    expect(result.failures, isEmpty);
    expect(gateway.scheduled, hasLength(2));
    expect(
      gateway.scheduled.map((ReminderNotification n) => n.triggerUtc).toList(),
      <int>[wall(2026, 5, 1, 8, 45), wall(2026, 5, 1, 9)],
    );
    expect(gateway.scheduled.first.payload, 'event:${event.id}');

    final ReminderManifestData saved = await manifest.read();
    expect(saved.timeZone, 'Asia/Shanghai');
    expect(saved.entries, hasLength(2));
    expect(saved.savedAtUtc, clock);
  });

  test('内容没变时再次重算不会重复调度', () async {
    await createEvent();
    await scheduler.syncNow();

    clock += 60 * 1000;
    final ReminderSyncResult second = await scheduler.syncNow();

    expect(second.scheduled, 0);
    expect(second.cancelled, 0);
    expect(gateway.scheduled, hasLength(2));
    expect(gateway.cancelled, isEmpty);
  });

  test('改标题：同一批 id 原地覆盖', () async {
    final Event event = await createEvent(title: '周会');
    await scheduler.syncNow();
    final Set<int> ids = gateway.scheduled
        .map((ReminderNotification n) => n.notificationId)
        .toSet();

    await events.update(event.copyWith(title: '周会（3 楼）'));
    final ReminderSyncResult result = await scheduler.syncNow();

    expect(result.scheduled, 2);
    expect(result.cancelled, 0);
    expect(gateway.cancelled, isEmpty);
    expect(
      gateway.scheduled
          .map((ReminderNotification n) => n.notificationId)
          .toSet(),
      ids,
    );
    expect(gateway.scheduled.last.title, '周会（3 楼）');
  });

  test('删除事件：取消对应通知并清空清单', () async {
    final Event event = await createEvent();
    await scheduler.syncNow();

    await events.delete(event.id);
    clock += 60 * 1000;
    final ReminderSyncResult result = await scheduler.syncNow();

    expect(result.scheduled, 0);
    expect(result.cancelled, 2);
    expect(gateway.cancelled, hasLength(2));
    expect((await manifest.read()).entries, isEmpty);
  });

  test('滑出窗口的提醒会被取消', () async {
    await createEvent();
    await scheduler.syncNow();

    // 事件已经结束：实例不再落在 [now, now+14d) 内。
    clock = wall(2026, 5, 1, 11);
    final ReminderSyncResult result = await scheduler.syncNow();

    expect(result.planned, 0);
    expect(result.cancelled, 2);
    expect(gateway.cancelled, hasLength(2));
  });

  test('单条调度失败：不写入清单，下一轮重试', () async {
    final Event event = await createEvent(reminders: <Reminder>[reminder(15)]);
    final int failingId = notificationIdFor(
      eventId: event.id,
      occurrenceStartUtc: event.startUtc,
      reminderIndex: 0,
    );
    gateway.failingIds.add(failingId);

    final ReminderSyncResult first = await scheduler.syncNow();

    expect(first.scheduled, 0);
    expect(first.failures, hasLength(1));
    expect((await manifest.read()).entries, isEmpty);

    gateway.failingIds.clear();
    clock += 60 * 1000;
    final ReminderSyncResult second = await scheduler.syncNow();

    expect(second.scheduled, 1);
    expect((await manifest.read()).entries, hasLength(1));
  });

  test('测试提醒用 1..99 的 id，可与业务提醒区分', () async {
    final ReminderProbe probe = await scheduler.scheduleProbe(
      const Duration(seconds: 10),
    );

    expect(probe.notificationId, lessThan(100));
    expect(probe.triggerUtc, clock + 10 * 1000);
    expect(gateway.scheduled.single.notificationId, probe.notificationId);

    await scheduler.cancelProbes();
    expect(gateway.cancelled, contains(probe.notificationId));
  });
}
