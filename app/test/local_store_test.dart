import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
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
  late int clock;

  int wall(String iana, int y, int m, int d, [int h = 0, int min = 0]) =>
      zones.wallTimeToUtcMillis(
        iana,
        year: y,
        month: m,
        day: d,
        hour: h,
        minute: min,
      );

  setUp(() {
    clock = 1000;
    db = AppDatabase.memory();
    store = LocalStore(db, now: () => clock);
    events = EventRepository(store);
  });

  tearDown(() => db.close());

  test('本地写入立即可读，同时落 outbox（syncState = pending）', () async {
    final Event event = await events.create(
      calendarId: 'cal1',
      title: '晨会',
      startUtc: wall('Asia/Shanghai', 2026, 5, 1, 9),
      endUtc: wall('Asia/Shanghai', 2026, 5, 1, 9, 30),
      timezone: 'Asia/Shanghai',
    );

    final EventRow? row = await db.eventById(event.id);
    expect(row, isNotNull);
    expect(row!.syncState, SyncState.pending.wireName);
    expect(row.rev, isNull);
    expect(await store.pendingCount(), 1);

    final List<PendingChange> pending = await store.pendingChanges();
    expect(pending.single.entity, EntityType.event);
    expect(pending.single.kind, SyncOpKind.upsert);
    expect(pending.single.payload?['title'], '晨会');
  });

  test('删除事件写墓碑 + delete op，且区间查询不再返回', () async {
    final Event event = await events.create(
      calendarId: 'cal1',
      title: '临时会议',
      startUtc: wall('Europe/Berlin', 2026, 6, 1, 9),
      endUtc: wall('Europe/Berlin', 2026, 6, 1, 10),
      timezone: 'Europe/Berlin',
    );

    clock = 2000;
    await events.delete(event.id);

    final EventRow? row = await db.eventById(event.id);
    expect(row!.deletedAt, 2000);
    expect(row.syncState, SyncState.pending.wireName);

    final List<PendingChange> pending = await store.pendingChanges();
    expect(pending.map((PendingChange c) => c.kind), <SyncOpKind>[
      SyncOpKind.upsert,
      SyncOpKind.delete,
    ]);

    final List<EventInstance> visible = await events.instancesInRange(
      wall('Europe/Berlin', 2026, 6, 1),
      wall('Europe/Berlin', 2026, 6, 2),
    );
    expect(visible, isEmpty);
  });

  test('只改某一次：override 落库后展开显示 fromOverride 且不动主规则', () async {
    final int seriesStart = wall('America/New_York', 2026, 3, 2, 9);
    final Event master = await events.create(
      calendarId: 'cal1',
      title: '周会',
      startUtc: seriesStart,
      endUtc: seriesStart + const Duration(hours: 1).inMilliseconds,
      timezone: 'America/New_York',
      rrule: 'FREQ=WEEKLY;BYDAY=MO;COUNT=4',
    );

    final int thirdOccurrence = wall('America/New_York', 2026, 3, 16, 9);
    final int movedTo = wall('America/New_York', 2026, 3, 16, 15);
    clock = 3000;
    await events.modifyOccurrence(
      event: master,
      occurrenceStartUtc: thirdOccurrence,
      startUtc: movedTo,
      endUtc: movedTo + const Duration(hours: 1).inMilliseconds,
      title: '周会（改到下午）',
    );

    final List<EventInstance> instances = await events.instancesInRange(
      wall('America/New_York', 2026, 3, 1),
      wall('America/New_York', 2026, 4, 1),
    );

    expect(instances, hasLength(4));
    final EventInstance changed = instances.firstWhere(
      (EventInstance i) => i.occurrenceStartUtc == thirdOccurrence,
    );
    expect(changed.fromOverride, isTrue);
    expect(changed.startUtc, movedTo);
    expect(changed.title, '周会（改到下午）');

    // 主规则行没被改动（仍带 rrule，且没有展开成多行）。
    final EventRow? masterRow = await db.eventById(master.id);
    expect(masterRow!.rrule, 'FREQ=WEEKLY;BYDAY=MO;COUNT=4');
    expect(await db.select(db.events).get(), hasLength(1));

    // 再次修改同一次应复用同一条 override（业务键唯一）。
    final EventOverride override = (await events.overrides(master.id)).single;
    clock = 4000;
    await events.modifyOccurrence(
      event: master,
      occurrenceStartUtc: thirdOccurrence,
      startUtc: movedTo,
      endUtc: movedTo + const Duration(minutes: 30).inMilliseconds,
      title: '周会（再改）',
    );
    final List<EventOverride> overrides = await events.overrides(master.id);
    expect(overrides, hasLength(1));
    expect(overrides.single.id, override.id);
    expect(overrides.single.title, '周会（再改）');
  });

  test('删除某一次：等价 EXDATE，恢复后重新出现', () async {
    final int seriesStart = wall('Asia/Tokyo', 2026, 5, 4, 9);
    final Event master = await events.create(
      calendarId: 'cal1',
      title: '站会',
      startUtc: seriesStart,
      endUtc: seriesStart + const Duration(minutes: 15).inMilliseconds,
      timezone: 'Asia/Tokyo',
      rrule: 'FREQ=DAILY;COUNT=3',
    );

    final int middle = wall('Asia/Tokyo', 2026, 5, 5, 9);
    await events.deleteOccurrence(event: master, occurrenceStartUtc: middle);

    List<EventInstance> instances = await events.instancesInRange(
      wall('Asia/Tokyo', 2026, 5, 4),
      wall('Asia/Tokyo', 2026, 5, 8),
    );
    expect(
      instances.map((EventInstance i) => i.startUtc),
      isNot(contains(middle)),
    );
    expect(instances, hasLength(2));

    clock = 5000;
    await events.restoreOccurrence(
      eventId: master.id,
      occurrenceStartUtc: middle,
    );

    instances = await events.instancesInRange(
      wall('Asia/Tokyo', 2026, 5, 4),
      wall('Asia/Tokyo', 2026, 5, 8),
    );
    expect(instances.map((EventInstance i) => i.startUtc), contains(middle));
    expect(instances, hasLength(3));
  });

  test('pull 的应用会写入 rev 并标记 synced；重复应用同一页是幂等的', () async {
    final int start = wall('Asia/Shanghai', 2026, 5, 1, 9);
    final RemoteChange change = RemoteChange(
      entity: EntityType.event,
      id: 'e-server',
      rev: 12,
      deleted: false,
      data: <String, Object?>{
        'calendarId': 'cal1',
        'title': '服务端事件',
        'description': null,
        'location': null,
        'startUtc': start,
        'endUtc': start + const Duration(hours: 1).inMilliseconds,
        'timezone': 'Asia/Shanghai',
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
    );

    await store.applyPullPage(
      RemotePullPage(
        nextCursor: 12,
        hasMore: false,
        oldestAvailableRev: 1,
        serverTime: 0,
        changes: <RemoteChange>[change],
      ),
    );

    final EventRow? row = await db.eventById('e-server');
    expect(row!.rev, 12);
    expect(row.syncState, SyncState.synced.wireName);
    expect(await store.readCursor(), 12);

    // 重放同一页：不报错、不产生 outbox。
    await store.applyPullPage(
      RemotePullPage(
        nextCursor: 12,
        hasMore: false,
        oldestAvailableRev: 1,
        serverTime: 0,
        changes: <RemoteChange>[change],
      ),
    );
    expect(await store.pendingCount(), 0);
    expect(await db.eventById('e-server'), isNotNull);
  });
}
