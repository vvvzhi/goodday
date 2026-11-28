import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/auth/account_isolation.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
import 'package:goodday/core/repositories/calendar_repository.dart';
import 'package:goodday/core/repositories/event_repository.dart';
import 'package:goodday/core/sync/sync_transport.dart';
import 'package:goodday/core/time/time_zone_service.dart';
import 'package:goodday/domain/domain.dart';

void main() {
  const TimeZoneService zones = TimeZoneService();

  setUpAll(TimeZoneService.ensureInitialized);

  late AppDatabase db;
  late LocalStore store;
  late EventRepository events;
  late CalendarRepository calendars;
  late AccountIsolation isolation;
  late int clock;

  setUp(() {
    clock = 1000;
    db = AppDatabase.memory();
    store = LocalStore(db, now: () => clock);
    events = EventRepository(store);
    calendars = CalendarRepository(store);
    isolation = AccountIsolation(db);
  });

  tearDown(() => db.close());

  Future<Event> seedEvent({String title = '账号 A 的会议'}) {
    return events.create(
      calendarId: 'cal1',
      title: title,
      startUtc: zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: 2026,
        month: 5,
        day: 1,
        hour: 9,
      ),
      endUtc: zones.wallTimeToUtcMillis(
        'Asia/Shanghai',
        year: 2026,
        month: 5,
        day: 1,
        hour: 10,
      ),
      timezone: 'Asia/Shanghai',
    );
  }

  group('needsWipe', () {
    test('从没登录过：不清库（本地数据并入本账号）', () {
      expect(
        AccountIsolation.needsWipe(lastUserId: '', userId: 'user-1'),
        isFalse,
      );
    });

    test('同一账号重新登录：不清库', () {
      expect(
        AccountIsolation.needsWipe(lastUserId: 'user-1', userId: 'user-1'),
        isFalse,
      );
    });

    test('换到另一个账号：需要清库', () {
      expect(
        AccountIsolation.needsWipe(lastUserId: 'user-1', userId: 'user-2'),
        isTrue,
      );
    });
  });

  test('wipe 清空业务行、outbox 与同步游标', () async {
    await CalendarRepository(store).create(name: 'A 的日历', color: '#112233');
    await seedEvent();
    await store.writeCursor(42);
    expect(await store.calendars(), hasLength(1));
    expect(await store.pendingCount(), 2, reason: '日历 + 事件都应入 outbox');
    expect(await store.readCursor(), 42);

    await isolation.wipe();

    expect(await store.calendars(), isEmpty);
    expect(await store.tags(), isEmpty);
    expect(await store.pendingCount(), 0);
    expect(await store.readCursor(), 0);
    expect(await db.select(db.events).get(), isEmpty);
    expect(await db.select(db.eventOverrides).get(), isEmpty);
  });

  test('wipe 之后重新建默认日历，编辑器又能保存事件', () async {
    await calendars.create(name: 'A 的日历', color: '#112233');
    await seedEvent();
    await isolation.wipe();

    // 模拟 `ensureDefaultCalendar`：清库后补一个默认日历。
    final Calendar fresh = await calendars.create(
      name: '我的日历',
      color: '#2F6FEB',
      isDefault: true,
    );

    final Event created = await events.create(
      calendarId: fresh.id,
      title: '账号 B 的会议',
      startUtc: clock + 1000,
      endUtc: clock + 2000,
      timezone: 'UTC',
    );

    expect((await store.calendars()).single.name, '我的日历');
    expect(await store.event(created.id), isNotNull);
    expect(await store.pendingCount(), 2);
  });

  test('wipe 不会把 A 的待推送改动留给 B（关键安全属性）', () async {
    await seedEvent(title: 'A 的未同步改动');
    final List<PendingChange> before = await store.pendingChanges();
    expect(
      before.map((PendingChange c) => c.kind),
      contains(SyncOpKind.upsert),
    );

    await isolation.wipe();

    final List<PendingChange> after = await store.pendingChanges();
    expect(after, isEmpty);
    // 游标归零：B 账号会从服务端 rev 0 全量重拉，不会漏数据。
    expect(await store.readCursor(), 0);
  });

  test('已同步的行也一并清掉（不会跨账号残留）', () async {
    await store.applyRemoteChange(
      RemoteChange(
        entity: EntityType.event,
        id: 'e-from-a',
        rev: 7,
        deleted: false,
        data: <String, Object?>{
          'calendarId': 'cal1',
          'title': 'A 的服务端事件',
          'description': null,
          'location': null,
          'startUtc': 1000,
          'endUtc': 2000,
          'timezone': 'UTC',
          'isAllDay': false,
          'allDayStartDate': null,
          'allDayEndDate': null,
          'rrule': null,
          'tagIds': <String>[],
          'reminders': <Map<String, Object?>>[],
          'status': 'confirmed',
          'createdAt': 1,
          'updatedAt': 2,
          'deletedAt': null,
        },
      ),
    );
    await store.writeCursor(7);
    expect(await store.event('e-from-a'), isNotNull);

    await isolation.wipe();

    expect(await store.event('e-from-a'), isNull);
    expect(await store.readCursor(), 0);
  });
}
