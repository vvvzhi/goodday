import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/db/database.dart';
import 'package:goodday/core/db/local_store.dart';
import 'package:goodday/core/sync/backoff.dart';
import 'package:goodday/core/sync/sync_engine.dart';
import 'package:goodday/core/sync/sync_status.dart';
import 'package:goodday/core/sync/sync_transport.dart';
import 'package:goodday/domain/domain.dart';

/// 假传输层：按测试设定返回分页/推送结果，并记录调用参数。
class FakeTransport implements SyncTransport {
  final List<int> pullSinceCalls = <int>[];
  final List<List<RemoteOp>> pushCalls = <List<RemoteOp>>[];

  Future<RemotePullPage> Function(int since)? onPull;
  Future<RemotePushResult> Function(List<RemoteOp> ops)? onPush;

  @override
  Future<RemotePullPage> pull({required int since, int? limit}) async {
    pullSinceCalls.add(since);
    final Future<RemotePullPage> Function(int since)? handler = onPull;
    if (handler == null) {
      return RemotePullPage(
        nextCursor: since,
        hasMore: false,
        oldestAvailableRev: 0,
        serverTime: 0,
        changes: const <RemoteChange>[],
      );
    }
    return handler(since);
  }

  @override
  Future<RemotePushResult> push({
    required String deviceId,
    required List<RemoteOp> ops,
    bool? atomic,
  }) async {
    pushCalls.add(ops);
    final Future<RemotePushResult> Function(List<RemoteOp> ops)? handler =
        onPush;
    if (handler == null) {
      return RemotePushResult(
        cursor: 0,
        serverTime: 0,
        committed: true,
        results: ops
            .map(
              (RemoteOp op) => RemoteOpResult(
                clientOpId: op.clientOpId,
                status: RemoteOpStatus.applied,
                rev: 100,
              ),
            )
            .toList(growable: false),
      );
    }
    return handler(ops);
  }
}

class FakeConnectivity implements ConnectivityMonitor {
  FakeConnectivity({this.online = true});

  bool online;
  final StreamController<bool> controller = StreamController<bool>.broadcast();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onStatusChange => controller.stream;

  Future<void> dispose() => controller.close();
}

Map<String, Object?> calendarDoc({
  required String id,
  required String name,
  required int updatedAt,
  bool isDefault = false,
}) {
  return <String, Object?>{
    'id': id,
    'name': name,
    'color': '#112233',
    'sortOrder': 0,
    'isVisible': true,
    'isDefault': isDefault,
    'createdAt': 1,
    'updatedAt': updatedAt,
    'deletedAt': null,
  };
}

Calendar calendar({
  required String id,
  String name = 'calendar',
  int updatedAt = 1,
  bool isDefault = false,
}) {
  return Calendar(
    id: id,
    name: name,
    color: '#112233',
    sortOrder: 0,
    isVisible: true,
    isDefault: isDefault,
    createdAt: 1,
    updatedAt: updatedAt,
  );
}

void main() {
  late AppDatabase db;
  late LocalStore store;
  late FakeTransport transport;
  late FakeConnectivity connectivity;
  late SyncEngine engine;
  late int clock;

  setUp(() {
    clock = 2000;
    db = AppDatabase.memory();
    store = LocalStore(db, now: () => clock);
    transport = FakeTransport();
    connectivity = FakeConnectivity();
    engine = SyncEngine(
      transport: transport,
      store: store,
      connectivity: connectivity,
      deviceId: 'device-1',
      now: () => clock,
      backoff: const ExponentialBackoff(
        initialDelay: Duration(seconds: 1),
        maxDelay: Duration(seconds: 60),
      ),
      debounce: const Duration(milliseconds: 20),
    );
  });

  tearDown(() async {
    await engine.dispose();
    await connectivity.dispose();
    await db.close();
  });

  Future<void> seedSyncedCalendar({
    String id = 'c1',
    String name = 'server',
    int updatedAt = 1000,
    int rev = 5,
  }) async {
    await store.applyRemoteChange(
      RemoteChange(
        entity: EntityType.calendar,
        id: id,
        rev: rev,
        deleted: false,
        data: calendarDoc(id: id, name: name, updatedAt: updatedAt),
      ),
    );
  }

  test('冲突且本地更新 → 用 currentRev 重推，最终落成服务端 rev', () async {
    await seedSyncedCalendar();
    final Calendar local = (await store.calendars()).single;
    await store.saveCalendar(local.copyWith(name: 'mine'));

    transport.onPush = (List<RemoteOp> ops) async {
      if (transport.pushCalls.length == 1) {
        return RemotePushResult(
          cursor: 9,
          serverTime: 0,
          committed: false,
          results: <RemoteOpResult>[
            RemoteOpResult(
              clientOpId: ops.single.clientOpId,
              status: RemoteOpStatus.conflict,
              currentRev: 9,
              serverDocument: calendarDoc(
                id: 'c1',
                name: 'server',
                updatedAt: 1000,
              ),
            ),
          ],
        );
      }
      return RemotePushResult(
        cursor: 10,
        serverTime: 0,
        committed: true,
        results: <RemoteOpResult>[
          RemoteOpResult(
            clientOpId: ops.single.clientOpId,
            status: RemoteOpStatus.applied,
            rev: 10,
          ),
        ],
      );
    };

    await engine.syncNow();

    expect(transport.pushCalls, hasLength(2));
    final RemoteOp rebased = transport.pushCalls[1].single;
    expect(rebased.baseRev, 9, reason: '重推必须以服务端 currentRev 作为新 baseRev');
    expect(rebased.clientOpId, isNot(transport.pushCalls[0].single.clientOpId));
    expect(rebased.data?['name'], 'mine');

    final Calendar stored = (await store.calendars()).single;
    expect(stored.name, 'mine');
    expect(store.pendingCount(), completion(0));
    final row = await store.rowState(EntityType.calendar, 'c1');
    expect(row?.rev, 10);
    expect(row?.state, SyncState.synced);
    expect(engine.status, isA<SyncStatusSynced>());
  });

  test('冲突且服务端更新 → 覆盖本地并清空 outbox', () async {
    await seedSyncedCalendar();
    final Calendar local = (await store.calendars()).single;
    await store.saveCalendar(local.copyWith(name: 'mine'));

    transport.onPush = (List<RemoteOp> ops) async {
      return RemotePushResult(
        cursor: 9,
        serverTime: 0,
        committed: false,
        results: <RemoteOpResult>[
          RemoteOpResult(
            clientOpId: ops.single.clientOpId,
            status: RemoteOpStatus.conflict,
            currentRev: 9,
            serverDocument: calendarDoc(
              id: 'c1',
              name: 'server-newer',
              updatedAt: 3000,
            ),
          ),
        ],
      );
    };

    await engine.syncNow();

    expect(transport.pushCalls, hasLength(1));
    final Calendar stored = (await store.calendars()).single;
    expect(stored.name, 'server-newer');
    expect(await store.pendingCount(), 0);
    final row = await store.rowState(EntityType.calendar, 'c1');
    expect(row?.rev, 9);
    expect(row?.state, SyncState.synced);
  });

  test('pull 按 nextCursor 推进，并用 since 增量拉取', () async {
    transport.onPull = (int since) async {
      if (since == 0) {
        return RemotePullPage(
          nextCursor: 3,
          hasMore: false,
          oldestAvailableRev: 1,
          serverTime: 0,
          changes: <RemoteChange>[
            RemoteChange(
              entity: EntityType.calendar,
              id: 'c2',
              rev: 3,
              deleted: false,
              data: calendarDoc(id: 'c2', name: 'pulled', updatedAt: 500),
            ),
          ],
        );
      }
      return RemotePullPage(
        nextCursor: since,
        hasMore: false,
        oldestAvailableRev: 1,
        serverTime: 0,
        changes: const <RemoteChange>[],
      );
    };

    await engine.syncNow();
    expect(await store.readCursor(), 3);
    expect((await store.calendars()).single.name, 'pulled');

    await engine.syncNow();
    expect(transport.pullSinceCalls, <int>[0, 3]);
  });

  test('pull 不覆盖本地 pending 行；push 成功后 pending 清空', () async {
    await store.saveCalendar(calendar(id: 'c3', name: 'mine'));
    expect(await store.pendingCount(), 1);

    transport.onPull = (int since) async {
      return RemotePullPage(
        nextCursor: 4,
        hasMore: false,
        oldestAvailableRev: 1,
        serverTime: 0,
        changes: <RemoteChange>[
          RemoteChange(
            entity: EntityType.calendar,
            id: 'c3',
            rev: 4,
            deleted: false,
            data: calendarDoc(id: 'c3', name: 'server', updatedAt: 9999),
          ),
        ],
      );
    };

    await engine.syncNow();

    final Calendar stored = (await store.calendars()).single;
    expect(stored.name, 'mine');
    expect(await store.pendingCount(), 0);
    final row = await store.rowState(EntityType.calendar, 'c3');
    expect(row?.state, SyncState.synced);
    expect(row?.rev, 100);
  });

  test('登录合并纯本地数据：降级本机默认日历后再推送，避免唯一约束冲突', () async {
    // 本机纯本地模式：默认日历 + 引用它的事件，都在 outbox 里等待首次推送。
    await store.saveCalendar(
      calendar(id: 'local-cal', name: '我的日历', isDefault: true),
    );
    await store.saveEvent(
      Event(
        id: 'local-evt',
        calendarId: 'local-cal',
        title: '本地事件',
        startUtc: 10000,
        endUtc: 20000,
        timezone: 'Asia/Shanghai',
        isAllDay: false,
        tagIds: const <String>[],
        reminders: const <Reminder>[],
        status: EventStatus.confirmed,
        createdAt: 1,
        updatedAt: 1,
      ),
    );

    // 登录后先 pull 到账号里已有的服务端默认日历。
    transport.onPull = (int since) async {
      return RemotePullPage(
        nextCursor: 5,
        hasMore: false,
        oldestAvailableRev: 1,
        serverTime: 0,
        changes: <RemoteChange>[
          RemoteChange(
            entity: EntityType.calendar,
            id: 'server-cal',
            rev: 5,
            deleted: false,
            data: calendarDoc(
              id: 'server-cal',
              name: '我的日历',
              updatedAt: 1000,
              isDefault: true,
            ),
          ),
        ],
      );
    };

    await engine.syncNow();

    expect(transport.pushCalls, hasLength(1));
    final List<RemoteOp> pushed = transport.pushCalls.single;
    expect(pushed, hasLength(2));
    final RemoteOp calendarOp = pushed.firstWhere(
      (RemoteOp op) => op.entity == EntityType.calendar,
    );
    expect(
      calendarOp.data?['isDefault'],
      isFalse,
      reason: '账号已有默认日历，本机默认日历必须降级后再推送',
    );

    expect(engine.status, isA<SyncStatusSynced>());
    final List<Calendar> calendars = await store.calendars();
    expect(calendars, hasLength(2));
    final Calendar local = calendars.singleWhere(
      (Calendar item) => item.id == 'local-cal',
    );
    final Calendar server = calendars.singleWhere(
      (Calendar item) => item.id == 'server-cal',
    );
    expect(server.isDefault, isTrue);
    expect(local.isDefault, isFalse);
    expect(await store.pendingCount(), 0);
  });

  test('没有服务端默认日历时，本机默认日历保持默认', () async {
    await store.saveCalendar(
      calendar(id: 'local-cal', name: '我的日历', isDefault: true),
    );

    await engine.syncNow();

    final RemoteOp calendarOp = transport.pushCalls.single.single;
    expect(calendarOp.data?['isDefault'], isTrue);
    final Calendar stored = (await store.calendars()).single;
    expect(stored.isDefault, isTrue);
  });

  test('晚订阅 statusStream 也会立即收到当前状态', () async {
    await engine.syncNow();
    expect(engine.status, isA<SyncStatusSynced>());

    // 模拟冷启动/登录后 UI 才挂载并订阅：不能丢失已完成的 synced 状态。
    final SyncStatus replayed = await engine.statusStream.first;
    expect(replayed, isA<SyncStatusSynced>());
    expect((replayed as SyncStatusSynced).at, 2000);
  });

  test('statusStream 回放之后继续收到后续状态变化', () async {
    await engine.syncNow();
    final List<SyncStatus> seen = <SyncStatus>[];
    final StreamSubscription<SyncStatus> subscription = engine.statusStream
        .listen(seen.add);
    await pumpEventQueue();
    expect(seen.single, isA<SyncStatusSynced>());

    connectivity.online = false;
    await engine.syncNow();
    await pumpEventQueue();
    expect(seen, hasLength(2));
    expect(seen.last, isA<SyncStatusOffline>());
    await subscription.cancel();
  });

  test('离线：状态 offline，且不发任何请求', () async {
    connectivity.online = false;

    await engine.syncNow();

    expect(engine.status, isA<SyncStatusOffline>());
    expect(transport.pullSinceCalls, isEmpty);
    expect(transport.pushCalls, isEmpty);
  });

  test('在线失败按 1s/2s/4s 退避并记录 retryAt', () async {
    transport.onPull = (int since) async {
      throw const SyncNetworkException('boom');
    };

    clock = 5000;
    await engine.syncNow();
    expect(engine.status, isA<SyncStatusError>());
    expect((engine.status as SyncStatusError).retryAt, 5000 + 1000);

    clock = 6000;
    await engine.syncNow();
    expect((engine.status as SyncStatusError).retryAt, 6000 + 2000);

    clock = 8000;
    await engine.syncNow();
    expect((engine.status as SyncStatusError).retryAt, 8000 + 4000);
  });

  test('401 且刷新失败：状态带 requiresReauth，且不排重试', () async {
    transport.onPull = (int since) async {
      throw const SyncHttpException(
        statusCode: 401,
        code: 'token_revoked',
        message: 'token revoked',
      );
    };

    await engine.syncNow();

    final SyncStatusError status = engine.status as SyncStatusError;
    expect(status.requiresReauth, isTrue);
    expect(status.retryAt, isNull, reason: '401 不该自动重试');
    expect(status.message, '登录已过期，请重新登录');
  });

  test('cursor_too_old：清掉已同步行、保留 pending，并从 0 全量重拉', () async {
    await seedSyncedCalendar(id: 'c1', name: 'server', rev: 3);
    await store.saveCalendar(calendar(id: 'c-pending', name: 'pending-local'));
    int pulls = 0;

    transport.onPull = (int since) async {
      pulls++;
      if (pulls == 1) {
        throw const SyncHttpException(
          statusCode: 409,
          code: 'cursor_too_old',
          message: 'cursor too old',
        );
      }
      return RemotePullPage(
        nextCursor: 7,
        hasMore: false,
        oldestAvailableRev: 5,
        serverTime: 0,
        changes: <RemoteChange>[
          RemoteChange(
            entity: EntityType.calendar,
            id: 'c1',
            rev: 7,
            deleted: false,
            data: calendarDoc(
              id: 'c1',
              name: 'server-after-reset',
              updatedAt: 7000,
            ),
          ),
        ],
      );
    };

    await engine.syncNow();

    final List<Calendar> calendars = await store.calendars();
    expect(
      calendars.map((Calendar c) => c.name),
      containsAll(<String>['server-after-reset', 'pending-local']),
    );
    expect(await store.readCursor(), 7);
  });
}
