import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/domain.dart';
import '../calendar/calendar_expander.dart';
import '../sync/conflict_resolver.dart';
import '../sync/sync_transport.dart';
import '../time/utc_clock.dart';
import 'database.dart';
import 'mappers.dart';
import 'tables.dart';

/// 本地写 + 读的唯一入口。
///
/// 所有写操作都在**一个事务**里完成两件事：写业务行（`syncState = pending`）
/// 和写 outbox。因此 UI 立刻能看到数据，push 失败也不会丢。
class LocalStore {
  LocalStore(
    this.db, {
    UtcNow now = systemUtcNow,
    Uuid uuid = const Uuid(),
    CalendarExpander expander = const CalendarExpander(),
    ConflictResolver conflictResolver = const ConflictResolver(),
    this.onMutated,
  }) : _now = now,
       _uuid = uuid,
       _expander = expander,
       _conflictResolver = conflictResolver;

  final AppDatabase db;
  final UtcNow _now;
  final Uuid _uuid;
  final CalendarExpander _expander;
  final ConflictResolver _conflictResolver;

  /// 本地写成功后的回调（用于触发 2s 防抖同步）。
  void Function()? onMutated;

  int nowMillis() => _now();

  String nextId() => _uuid.v7();

  // -------------------------------------------------------------------- 读

  Future<List<Calendar>> calendars() async =>
      (await db.activeCalendars()).map(calendarFromRow).toList(growable: false);

  Stream<List<Calendar>> watchCalendars() => db.watchActiveCalendars().map(
    (List<CalendarRow> rows) =>
        rows.map(calendarFromRow).toList(growable: false),
  );

  Future<List<Tag>> tags() async =>
      (await db.activeTags()).map(tagFromRow).toList(growable: false);

  Stream<List<Tag>> watchTags() => db.watchActiveTags().map(
    (List<TagRow> rows) => rows.map(tagFromRow).toList(growable: false),
  );

  Future<Event?> event(String id) async {
    final EventRow? row = await db.eventById(id);
    return row == null ? null : eventFromRow(row);
  }

  Future<List<EventOverride>> overridesForEvent(String eventId) async =>
      (await db.overridesForEvent(eventId))
          .map(overrideFromRow)
          .toList(growable: false);

  /// 导出用：全部未删除事件 + 按事件分组的 override（含 `kind == deleted`）。
  Future<({List<Event> events, Map<String, List<EventOverride>> overrides})>
  exportSnapshot() async {
    final List<EventRow> rows = await db.allEvents();
    final List<Event> events = rows.map(eventFromRow).toList(growable: false);
    if (events.isEmpty) {
      return (
        events: const <Event>[],
        overrides: const <String, List<EventOverride>>{},
      );
    }
    final List<EventOverrideRow> overrideRows = await db.overridesForEvents(
      <String>[for (final Event event in events) event.id],
    );
    final Map<String, List<EventOverride>> byEvent =
        <String, List<EventOverride>>{};
    for (final EventOverrideRow row in overrideRows) {
      byEvent
          .putIfAbsent(row.eventId, () => <EventOverride>[])
          .add(overrideFromRow(row));
    }
    return (events: events, overrides: byEvent);
  }

  /// 区间 `[startUtc, endUtc)` 内的实例（单次事件 + 重复展开 + override 覆盖）。
  ///
  /// 重复规则只在内存展开，绝不落库。
  Future<List<EventInstance>> instancesInRange(int startUtc, int endUtc) async {
    final List<EventRow> single = await db.singleEventsOverlapping(
      startUtc,
      endUtc,
    );
    final List<EventRow> recurring = await db.recurringEventsStartingBefore(
      endUtc,
    );
    final List<Event> events = <Event>[
      ...single.map(eventFromRow),
      ...recurring.map(eventFromRow),
    ];
    if (events.isEmpty) return const <EventInstance>[];

    final List<String> recurringIds = recurring
        .map((EventRow row) => row.id)
        .toList(growable: false);
    final List<EventOverride> overrides = recurringIds.isEmpty
        ? const <EventOverride>[]
        : (await db.overridesForEvents(recurringIds))
              .map(overrideFromRow)
              .toList(growable: false);

    return _expander.expand(
      events: events,
      overrides: overrides,
      startUtc: startUtc,
      endUtc: endUtc,
    );
  }

  /// 区间实例的响应式版本：先给一次快照，之后 events / overrides 变更时重查。
  Stream<List<EventInstance>> watchInstancesInRange(
    int startUtc,
    int endUtc,
  ) async* {
    yield await instancesInRange(startUtc, endUtc);
    final Stream<Set<TableUpdate>> updates = db.tableUpdates(
      TableUpdateQuery.allOf(<TableUpdateQuery>[
        TableUpdateQuery.onTable(db.events),
        TableUpdateQuery.onTable(db.eventOverrides),
      ]),
    );
    await for (final Set<TableUpdate> _ in updates) {
      yield await instancesInRange(startUtc, endUtc);
    }
  }

  // ------------------------------------------------------------- 日历 / 标签

  Future<Calendar> saveCalendar(Calendar calendar) async {
    final Calendar stamped = await db.transaction(() async {
      final CalendarRow? existing = await db.calendarById(calendar.id);
      final int stamp = nowMillis();
      final Calendar value = calendar.copyWith(
        createdAt: existing?.createdAt ?? calendar.createdAt,
        updatedAt: stamp,
        clearDeletedAt: true,
      );
      final String opId = nextId();
      await db
          .into(db.calendars)
          .insertOnConflictUpdate(
            calendarCompanion(
              value,
              syncState: SyncState.pending,
              rev: existing?.rev,
              clientOpId: opId,
            ),
          );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.calendar,
          kind: SyncOpKind.upsert,
          entityId: value.id,
          baseRev: existing?.rev,
          clientUpdatedAt: stamp,
          payload: value.toWireJson(),
        ),
      );
      return value;
    });
    onMutated?.call();
    return stamped;
  }

  Future<void> deleteCalendar(String id) async {
    await db.transaction(() async {
      final CalendarRow? existing = await db.calendarById(id);
      if (existing == null) return;
      final int stamp = nowMillis();
      final String opId = nextId();
      await (db.update(
        db.calendars,
      )..where((Calendars t) => t.id.equals(id))).write(
        CalendarsCompanion(
          deletedAt: Value<int>(stamp),
          updatedAt: Value<int>(stamp),
          syncState: Value<String>(SyncState.pending.wireName),
          clientOpId: Value<String>(opId),
        ),
      );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.calendar,
          kind: SyncOpKind.delete,
          entityId: id,
          baseRev: existing.rev,
          clientUpdatedAt: stamp,
        ),
      );
    });
    onMutated?.call();
  }

  Future<Tag> saveTag(Tag tag) async {
    final Tag stamped = await db.transaction(() async {
      final TagRow? existing = await (db.select(
        db.tags,
      )..where((Tags t) => t.id.equals(tag.id))).getSingleOrNull();
      final int stamp = nowMillis();
      final Tag value = tag.copyWith(
        createdAt: existing?.createdAt ?? tag.createdAt,
        updatedAt: stamp,
        clearDeletedAt: true,
      );
      final String opId = nextId();
      await db
          .into(db.tags)
          .insertOnConflictUpdate(
            tagCompanion(
              value,
              syncState: SyncState.pending,
              rev: existing?.rev,
              clientOpId: opId,
            ),
          );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.tag,
          kind: SyncOpKind.upsert,
          entityId: value.id,
          baseRev: existing?.rev,
          clientUpdatedAt: stamp,
          payload: value.toWireJson(),
        ),
      );
      return value;
    });
    onMutated?.call();
    return stamped;
  }

  Future<void> deleteTag(String id) async {
    await db.transaction(() async {
      final TagRow? existing = await (db.select(
        db.tags,
      )..where((Tags t) => t.id.equals(id))).getSingleOrNull();
      if (existing == null) return;
      final int stamp = nowMillis();
      final String opId = nextId();
      await (db.update(db.tags)..where((Tags t) => t.id.equals(id))).write(
        TagsCompanion(
          deletedAt: Value<int>(stamp),
          updatedAt: Value<int>(stamp),
          syncState: Value<String>(SyncState.pending.wireName),
          clientOpId: Value<String>(opId),
        ),
      );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.tag,
          kind: SyncOpKind.delete,
          entityId: id,
          baseRev: existing.rev,
          clientUpdatedAt: stamp,
        ),
      );
    });
    onMutated?.call();
  }

  // -------------------------------------------------------------------- 事件

  Future<Event> saveEvent(Event event) async {
    final Event stamped = await db.transaction(() async {
      final EventRow? existing = await db.eventById(event.id);
      final int stamp = nowMillis();
      final Event value = event.copyWith(
        createdAt: existing?.createdAt ?? event.createdAt,
        updatedAt: stamp,
        clearDeletedAt: true,
      );
      final String opId = nextId();
      await db
          .into(db.events)
          .insertOnConflictUpdate(
            eventCompanion(
              value,
              syncState: SyncState.pending,
              rev: existing?.rev,
              clientOpId: opId,
            ),
          );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.event,
          kind: SyncOpKind.upsert,
          entityId: value.id,
          baseRev: existing?.rev,
          clientUpdatedAt: stamp,
          payload: value.toWireJson(),
        ),
      );
      return value;
    });
    onMutated?.call();
    return stamped;
  }

  Future<void> deleteEvent(String id) async {
    await db.transaction(() async {
      final EventRow? existing = await db.eventById(id);
      if (existing == null) return;
      final int stamp = nowMillis();
      final String opId = nextId();
      await (db.update(db.events)..where((Events t) => t.id.equals(id))).write(
        EventsCompanion(
          deletedAt: Value<int>(stamp),
          updatedAt: Value<int>(stamp),
          syncState: Value<String>(SyncState.pending.wireName),
          clientOpId: Value<String>(opId),
        ),
      );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.event,
          kind: SyncOpKind.delete,
          entityId: id,
          baseRev: existing.rev,
          clientUpdatedAt: stamp,
        ),
      );
    });
    onMutated?.call();
  }

  Future<EventOverride> saveOverride(EventOverride override) async {
    final EventOverride stamped = await db.transaction(() async {
      final EventOverrideRow? existing =
          await (db.select(db.eventOverrides)
                ..where((EventOverrides t) => t.id.equals(override.id)))
              .getSingleOrNull();
      final int stamp = nowMillis();
      final EventOverride value = override.copyWith(
        createdAt: existing?.createdAt ?? override.createdAt,
        updatedAt: stamp,
        clearDeletedAt: true,
      );
      final String opId = nextId();
      await db
          .into(db.eventOverrides)
          .insertOnConflictUpdate(
            overrideCompanion(
              value,
              syncState: SyncState.pending,
              rev: existing?.rev,
              clientOpId: opId,
            ),
          );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.eventOverride,
          kind: SyncOpKind.upsert,
          entityId: value.id,
          baseRev: existing?.rev,
          clientUpdatedAt: stamp,
          payload: value.toWireJson(),
        ),
      );
      return value;
    });
    onMutated?.call();
    return stamped;
  }

  Future<void> deleteOverride(String id) async {
    await db.transaction(() async {
      final EventOverrideRow? existing = await (db.select(
        db.eventOverrides,
      )..where((EventOverrides t) => t.id.equals(id))).getSingleOrNull();
      if (existing == null) return;
      final int stamp = nowMillis();
      final String opId = nextId();
      await (db.update(
        db.eventOverrides,
      )..where((EventOverrides t) => t.id.equals(id))).write(
        EventOverridesCompanion(
          deletedAt: Value<int>(stamp),
          updatedAt: Value<int>(stamp),
          syncState: Value<String>(SyncState.pending.wireName),
          clientOpId: Value<String>(opId),
        ),
      );
      await _enqueue(
        PendingChange(
          clientOpId: opId,
          entity: EntityType.eventOverride,
          kind: SyncOpKind.delete,
          entityId: id,
          baseRev: existing.rev,
          clientUpdatedAt: stamp,
        ),
      );
    });
    onMutated?.call();
  }

  // ------------------------------------------------------------------ outbox

  /// 事务内调用：把待推送 op 写进 outbox。
  Future<void> _enqueue(PendingChange change) async {
    await db
        .into(db.outboxEntries)
        .insert(outboxCompanion(change, createdAt: nowMillis()));
  }

  Future<void> enqueuePending(PendingChange change) => _enqueue(change);

  /// 推送前消除本地重复默认日历。
  ///
  /// 纯本地模式首次登录已有账号时，本机的「我的日历」和服务端拉下来的默认日历
  /// 都会带 `isDefault = true`。服务端 `ux_calendars_default` 只允许一个默认日历，
  /// 直接推送会让整批 op 触发唯一约束（409 conflict）。这里优先保留已同步的
  /// 服务端默认日历，把其余本地默认日历降级，并同步改写尚未推送的 outbox
  /// payload，让本机日历和事件能正常并入账号。
  Future<void> normalizeDefaultCalendars() async {
    await db.transaction(() async {
      final List<CalendarRow> live = await db.activeCalendars();
      final List<CalendarRow> defaults = live
          .where((CalendarRow row) => row.isDefault)
          .toList(growable: false);
      if (defaults.length <= 1) return;

      CalendarRow keep = defaults.first;
      for (final CalendarRow row in defaults) {
        if (row.syncState == SyncState.synced.wireName) {
          keep = row;
          break;
        }
      }
      for (final CalendarRow row in defaults) {
        if (row.id == keep.id) continue;
        final int stamp = nowMillis();
        final List<OutboxRow> pendingUpserts =
            await (db.select(db.outboxEntries)..where(
                  (OutboxEntries t) =>
                      t.entity.equals(EntityType.calendar.wireName) &
                      t.entityId.equals(row.id) &
                      t.op.equals(SyncOpKind.upsert.wireName),
                ))
                .get();

        if (pendingUpserts.isEmpty) {
          // 极少见：被降级的是已同步日历（正常服务端不会有两个默认）。
          // 重新入队一条 upsert，让服务端也收到降级结果。
          final String opId = nextId();
          final Calendar value = calendarFromRow(
            row.copyWith(isDefault: false, updatedAt: stamp),
          );
          await (db.update(
            db.calendars,
          )..where((Calendars t) => t.id.equals(row.id))).write(
            CalendarsCompanion(
              isDefault: const Value<bool>(false),
              updatedAt: Value<int>(stamp),
              syncState: Value<String>(SyncState.pending.wireName),
              clientOpId: Value<String?>(opId),
            ),
          );
          await _enqueue(
            PendingChange(
              clientOpId: opId,
              entity: EntityType.calendar,
              kind: SyncOpKind.upsert,
              entityId: value.id,
              baseRev: row.rev,
              clientUpdatedAt: stamp,
              payload: value.toWireJson(),
            ),
          );
          continue;
        }

        await (db.update(
          db.calendars,
        )..where((Calendars t) => t.id.equals(row.id))).write(
          CalendarsCompanion(
            isDefault: const Value<bool>(false),
            updatedAt: Value<int>(stamp),
          ),
        );
        for (final OutboxRow pending in pendingUpserts) {
          final String? raw = pending.payload;
          if (raw == null) continue;
          final Object? decoded = jsonDecode(raw);
          if (decoded is! Map<Object?, Object?>) continue;
          final Map<String, Object?> payload = decoded.cast<String, Object?>();
          payload['isDefault'] = false;
          payload['updatedAt'] = stamp;
          await (db.update(
            db.outboxEntries,
          )..where((OutboxEntries t) => t.seq.equals(pending.seq))).write(
            OutboxEntriesCompanion(
              payload: Value<String?>(jsonEncode(payload)),
            ),
          );
        }
      }
    });
  }

  Future<List<PendingChange>> pendingChanges({int limit = 50}) async {
    final List<OutboxRow> rows = await db.pendingOutbox(limit: limit);
    return rows.map(pendingFromRow).toList(growable: false);
  }

  Future<int> pendingCount() => db.outboxCount();

  Future<void> dropPending(String clientOpId) async {
    await (db.delete(
      db.outboxEntries,
    )..where((OutboxEntries t) => t.clientOpId.equals(clientOpId))).go();
  }

  // -------------------------------------------------------------- 远端事件应用

  /// pull 的一页：所有变更 + cursor 在**同一事务**里提交。
  ///
  /// 只有事务成功后才推进 cursor，保证“崩在中间”时下次会重放这一页。
  Future<void> applyPullPage(RemotePullPage page) async {
    await db.transaction(() async {
      for (final RemoteChange change in page.changes) {
        await applyRemoteChange(change);
      }
      await writeCursor(page.nextCursor);
    });
  }

  /// `cursor_too_old`：清掉已同步的行（保留 pending 与 outbox），cursor 归零。
  Future<void> resetForFullResync() async {
    await db.transaction(() async {
      await (db.delete(db.events)..where(
            (Events t) => t.syncState.equals(SyncState.pending.wireName).not(),
          ))
          .go();
      await (db.delete(db.eventOverrides)..where(
            (EventOverrides t) =>
                t.syncState.equals(SyncState.pending.wireName).not(),
          ))
          .go();
      await (db.delete(db.calendars)..where(
            (Calendars t) =>
                t.syncState.equals(SyncState.pending.wireName).not(),
          ))
          .go();
      await (db.delete(db.tags)..where(
            (Tags t) => t.syncState.equals(SyncState.pending.wireName).not(),
          ))
          .go();
      await writeCursor(0);
    });
  }

  /// pull 应用一条变更。返回 false 表示该行有本地待推送的改动，**不**被覆盖。
  Future<bool> applyRemoteChange(
    RemoteChange change, {
    bool force = false,
  }) async {
    final RowState? existing = await rowState(change.entity, change.id);
    if (!force && existing != null && existing.state == SyncState.pending) {
      return false;
    }
    if (change.deleted) {
      await _applyRemoteDelete(change.entity, change.id, change.rev);
      return true;
    }
    final Map<String, Object?>? data = change.data;
    if (data == null) return false;
    await _applyRemoteDocument(change.entity, change.id, data, change.rev);
    return true;
  }

  Future<RowState?> rowState(EntityType entity, String id) async {
    switch (entity) {
      case EntityType.calendar:
        final CalendarRow? row = await db.calendarById(id);
        return row == null
            ? null
            : RowState(rev: row.rev, state: SyncState.fromWire(row.syncState));
      case EntityType.tag:
        final TagRow? row = await (db.select(
          db.tags,
        )..where((Tags t) => t.id.equals(id))).getSingleOrNull();
        return row == null
            ? null
            : RowState(rev: row.rev, state: SyncState.fromWire(row.syncState));
      case EntityType.event:
        final EventRow? row = await db.eventById(id);
        return row == null
            ? null
            : RowState(rev: row.rev, state: SyncState.fromWire(row.syncState));
      case EntityType.eventOverride:
        final EventOverrideRow? row = await (db.select(
          db.eventOverrides,
        )..where((EventOverrides t) => t.id.equals(id))).getSingleOrNull();
        return row == null
            ? null
            : RowState(rev: row.rev, state: SyncState.fromWire(row.syncState));
    }
  }

  Future<void> _applyRemoteDocument(
    EntityType entity,
    String id,
    Map<String, Object?> data,
    int rev,
  ) async {
    final Map<String, Object?> document = <String, Object?>{...data, 'id': id};
    switch (entity) {
      case EntityType.calendar:
        await db
            .into(db.calendars)
            .insertOnConflictUpdate(
              calendarCompanion(
                Calendar.fromJson(document),
                syncState: SyncState.synced,
                rev: rev,
              ),
            );
      case EntityType.tag:
        await db
            .into(db.tags)
            .insertOnConflictUpdate(
              tagCompanion(
                Tag.fromJson(document),
                syncState: SyncState.synced,
                rev: rev,
              ),
            );
      case EntityType.event:
        await db
            .into(db.events)
            .insertOnConflictUpdate(
              eventCompanion(
                Event.fromJson(document),
                syncState: SyncState.synced,
                rev: rev,
              ),
            );
      case EntityType.eventOverride:
        await db
            .into(db.eventOverrides)
            .insertOnConflictUpdate(
              overrideCompanion(
                EventOverride.fromJson(document),
                syncState: SyncState.synced,
                rev: rev,
              ),
            );
    }
  }

  Future<void> _applyRemoteDelete(EntityType entity, String id, int rev) async {
    final int stamp = nowMillis();
    switch (entity) {
      case EntityType.calendar:
        await (db.update(
          db.calendars,
        )..where((Calendars t) => t.id.equals(id))).write(
          CalendarsCompanion(
            deletedAt: Value<int>(stamp),
            rev: Value<int>(rev),
            syncState: Value<String>(SyncState.synced.wireName),
            clientOpId: const Value<String?>(null),
          ),
        );
      case EntityType.tag:
        await (db.update(db.tags)..where((Tags t) => t.id.equals(id))).write(
          TagsCompanion(
            deletedAt: Value<int>(stamp),
            rev: Value<int>(rev),
            syncState: Value<String>(SyncState.synced.wireName),
            clientOpId: const Value<String?>(null),
          ),
        );
      case EntityType.event:
        await (db.update(
          db.events,
        )..where((Events t) => t.id.equals(id))).write(
          EventsCompanion(
            deletedAt: Value<int>(stamp),
            rev: Value<int>(rev),
            syncState: Value<String>(SyncState.synced.wireName),
            clientOpId: const Value<String?>(null),
          ),
        );
      case EntityType.eventOverride:
        await (db.update(
          db.eventOverrides,
        )..where((EventOverrides t) => t.id.equals(id))).write(
          EventOverridesCompanion(
            deletedAt: Value<int>(stamp),
            rev: Value<int>(rev),
            syncState: Value<String>(SyncState.synced.wireName),
            clientOpId: const Value<String?>(null),
          ),
        );
    }
  }

  /// push 成功后：本地行标成 synced 并写入服务端 rev，同时删除 outbox 项。
  Future<void> completeApplied(PendingChange op, int rev) async {
    await db.transaction(() async {
      await _setRowSyncState(
        op.entity,
        op.entityId,
        SyncState.synced,
        rev: rev,
      );
      await dropPending(op.clientOpId);
    });
  }

  /// 服务端 `rejected`（如 `calendar_not_found`）：不再重试，避免死循环。
  Future<void> dropRejected(PendingChange op) async {
    await db.transaction(() async {
      await _setRowSyncState(op.entity, op.entityId, SyncState.synced);
      await dropPending(op.clientOpId);
    });
  }

  /// 处理一条 `conflict` 结果：按 `updatedAt` 定胜负，本地赢则重挂 outbox。
  Future<ConflictOutcome> resolveConflict({
    required PendingChange local,
    required int? currentRev,
    required Map<String, Object?>? serverDocument,
  }) async {
    final bool serverDeleted = serverDocument == null;
    final int? serverUpdatedAt = serverDeleted
        ? null
        : _readUpdatedAt(serverDocument);
    final ConflictWinner winner = _conflictResolver.decide(
      local: local,
      serverUpdatedAt: serverUpdatedAt,
      serverDeleted: serverDeleted,
    );

    if (winner == ConflictWinner.server) {
      if (serverDeleted) {
        await applyRemoteChange(
          RemoteChange(
            entity: local.entity,
            id: local.entityId,
            rev: currentRev ?? local.baseRev ?? 0,
            deleted: true,
          ),
          force: true,
        );
      } else {
        await applyRemoteChange(
          RemoteChange(
            entity: local.entity,
            id: local.entityId,
            rev: currentRev ?? 0,
            deleted: false,
            data: serverDocument,
          ),
          force: true,
        );
      }
      await dropPending(local.clientOpId);
      return serverDeleted
          ? ConflictOutcome.localDeleteConfirmed
          : ConflictOutcome.serverApplied;
    }

    final Map<String, Object?>? payload =
        await currentPayload(local.entity, local.entityId) ?? local.payload;
    final String newOpId = nextId();
    await db.transaction(() async {
      await dropPending(local.clientOpId);
      await _enqueue(
        local.copyWith(
          clientOpId: newOpId,
          baseRev: currentRev,
          payload: payload,
        ),
      );
      await _setRowSyncState(
        local.entity,
        local.entityId,
        SyncState.pending,
        rev: currentRev,
        clientOpId: newOpId,
      );
    });
    onMutated?.call();
    return ConflictOutcome.localWins;
  }

  int? _readUpdatedAt(Map<String, Object?> document) {
    final Object? value = document['updatedAt'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  /// 本地行的当前 payload（重推时用最新数据，而不是旧快照）。
  Future<Map<String, Object?>?> currentPayload(
    EntityType entity,
    String id,
  ) async {
    switch (entity) {
      case EntityType.calendar:
        final CalendarRow? row = await db.calendarById(id);
        return row == null ? null : calendarFromRow(row).toWireJson();
      case EntityType.tag:
        final TagRow? row = await (db.select(
          db.tags,
        )..where((Tags t) => t.id.equals(id))).getSingleOrNull();
        return row == null ? null : tagFromRow(row).toWireJson();
      case EntityType.event:
        final EventRow? row = await db.eventById(id);
        return row == null ? null : eventFromRow(row).toWireJson();
      case EntityType.eventOverride:
        final EventOverrideRow? row = await (db.select(
          db.eventOverrides,
        )..where((EventOverrides t) => t.id.equals(id))).getSingleOrNull();
        return row == null ? null : overrideFromRow(row).toWireJson();
    }
  }

  Future<void> _setRowSyncState(
    EntityType entity,
    String id,
    SyncState state, {
    int? rev,
    String? clientOpId,
  }) async {
    final Value<int?> revValue = rev == null
        ? const Value<int?>.absent()
        : Value<int?>(rev);
    final Value<String?> opValue = Value<String?>(clientOpId);
    switch (entity) {
      case EntityType.calendar:
        await (db.update(
          db.calendars,
        )..where((Calendars t) => t.id.equals(id))).write(
          CalendarsCompanion(
            rev: revValue,
            syncState: Value<String>(state.wireName),
            clientOpId: opValue,
          ),
        );
      case EntityType.tag:
        await (db.update(db.tags)..where((Tags t) => t.id.equals(id))).write(
          TagsCompanion(
            rev: revValue,
            syncState: Value<String>(state.wireName),
            clientOpId: opValue,
          ),
        );
      case EntityType.event:
        await (db.update(
          db.events,
        )..where((Events t) => t.id.equals(id))).write(
          EventsCompanion(
            rev: revValue,
            syncState: Value<String>(state.wireName),
            clientOpId: opValue,
          ),
        );
      case EntityType.eventOverride:
        await (db.update(
          db.eventOverrides,
        )..where((EventOverrides t) => t.id.equals(id))).write(
          EventOverridesCompanion(
            rev: revValue,
            syncState: Value<String>(state.wireName),
            clientOpId: opValue,
          ),
        );
    }
  }

  /// 服务端游标：**本地事务提交后**才推进（见 architecture）。
  Future<int> readCursor() => db.readCursor();

  Future<void> writeCursor(int cursor) => db.writeMeta('cursor', '$cursor');
}

/// outbox 行 → 待推送 op。
PendingChange pendingFromRow(OutboxRow row) {
  final String? payload = row.payload;
  return PendingChange(
    clientOpId: row.clientOpId,
    entity: EntityType.fromWire(row.entity),
    kind: SyncOpKind.fromWire(row.op),
    entityId: row.entityId,
    baseRev: row.baseRev,
    clientUpdatedAt: row.clientUpdatedAt,
    payload: payload == null
        ? null
        : (jsonDecode(payload) as Map<Object?, Object?>)
              .cast<String, Object?>(),
  );
}

/// 冲突处理结果（测试与状态上报用）。
enum ConflictOutcome { localWins, serverApplied, localDeleteConfirmed }

/// 某一行当前的同步元数据快照。
class RowState {
  const RowState({required this.rev, required this.state});

  final int? rev;
  final SyncState state;
}
