import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../domain/reminder.dart';
import 'converters.dart';
import 'tables.dart';

part 'database.g.dart';

/// 本地库。
///
/// 索引不写在表注解里，而是集中在这里的 SQL 中，方便对着查询逐条审阅：
///
/// | 索引 | 服务的查询 |
/// | --- | --- |
/// | `idx_events_range(start_utc, end_utc)` | 视图/提醒按时间区间取事件 |
/// | `idx_events_recurring(rrule) WHERE rrule IS NOT NULL` | 取全部重复 master 做内存展开 |
/// | `idx_events_calendar(calendar_id)` | 按日历过滤 |
/// | `idx_events_rev(rev)` | 按 rev 定位/补拉 |
/// | `idx_overrides_occurrence(event_id, occurrence_start_utc)` | override 覆盖主规则 |
/// | `idx_overrides_rev(rev)` / `idx_calendars_rev(rev)` / `idx_tags_rev(rev)` | 按 rev 查询 |
/// | `idx_outbox_client_op(client_op_id)`（表上 UNIQUE） | push 幂等键去重 |
@DriftDatabase(
  tables: <Type>[
    Calendars,
    Tags,
    Events,
    EventOverrides,
    OutboxEntries,
    SyncMetaEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// 测试用内存库（也用于冷启动冒烟）。
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createIndexes();
    },
    beforeOpen: (OpeningDetails details) async {
      // 幂等：新库与旧库都会补上缺失索引。
      await _createIndexes();
    },
  );

  static const List<String> _indexStatements = <String>[
    'CREATE INDEX IF NOT EXISTS idx_events_range ON events (start_utc, end_utc)',
    'CREATE INDEX IF NOT EXISTS idx_events_recurring ON events (rrule) WHERE rrule IS NOT NULL',
    'CREATE INDEX IF NOT EXISTS idx_events_calendar ON events (calendar_id)',
    'CREATE INDEX IF NOT EXISTS idx_events_rev ON events (rev)',
    'CREATE INDEX IF NOT EXISTS idx_events_updated ON events (updated_at)',
    'CREATE INDEX IF NOT EXISTS idx_overrides_occurrence '
        'ON event_overrides (event_id, occurrence_start_utc)',
    'CREATE INDEX IF NOT EXISTS idx_overrides_rev ON event_overrides (rev)',
    'CREATE INDEX IF NOT EXISTS idx_calendars_rev ON calendars (rev)',
    'CREATE INDEX IF NOT EXISTS idx_tags_rev ON tags (rev)',
  ];

  Future<void> _createIndexes() async {
    for (final String sql in _indexStatements) {
      await customStatement(sql);
    }
  }

  // ------------------------------------------------------------------ 读查询

  Future<List<CalendarRow>> activeCalendars() {
    return (select(calendars)
          ..where((Calendars t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$CalendarsTable>>[
            ($CalendarsTable t) => OrderingTerm(expression: t.sortOrder),
            ($CalendarsTable t) => OrderingTerm(expression: t.name),
          ]))
        .get();
  }

  Stream<List<CalendarRow>> watchActiveCalendars() {
    return (select(calendars)
          ..where((Calendars t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$CalendarsTable>>[
            ($CalendarsTable t) => OrderingTerm(expression: t.sortOrder),
            ($CalendarsTable t) => OrderingTerm(expression: t.name),
          ]))
        .watch();
  }

  Future<CalendarRow?> calendarById(String id) {
    return (select(
      calendars,
    )..where((Calendars t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<List<TagRow>> activeTags() {
    return (select(tags)
          ..where((Tags t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$TagsTable>>[
            ($TagsTable t) => OrderingTerm(expression: t.name),
          ]))
        .get();
  }

  Stream<List<TagRow>> watchActiveTags() {
    return (select(tags)
          ..where((Tags t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$TagsTable>>[
            ($TagsTable t) => OrderingTerm(expression: t.name),
          ]))
        .watch();
  }

  Future<EventRow?> eventById(String id) {
    return (select(
      events,
    )..where((Events t) => t.id.equals(id))).getSingleOrNull();
  }

  /// 单次事件（非重复）中与 `[startUtc, endUtc)` 有交集的。
  Future<List<EventRow>> singleEventsOverlapping(int startUtc, int endUtc) {
    return (select(events)
          ..where(
            (Events t) =>
                t.deletedAt.isNull() &
                t.rrule.isNull() &
                t.startUtc.isSmallerThanValue(endUtc) &
                t.endUtc.isBiggerThanValue(startUtc),
          )
          ..orderBy(<OrderClauseGenerator<$EventsTable>>[
            ($EventsTable t) => OrderingTerm(expression: t.startUtc),
          ]))
        .get();
  }

  /// 重复 master：起点可能远早于窗口，必须全部取出在内存里展开。
  Future<List<EventRow>> recurringEventsStartingBefore(int endUtc) {
    return (select(events)
          ..where(
            (Events t) =>
                t.deletedAt.isNull() &
                t.rrule.isNotNull() &
                t.startUtc.isSmallerThanValue(endUtc),
          )
          ..orderBy(<OrderClauseGenerator<$EventsTable>>[
            ($EventsTable t) => OrderingTerm(expression: t.startUtc),
          ]))
        .get();
  }

  /// 导出用：所有未删除的事件（单次 + 重复 master）。
  Future<List<EventRow>> allEvents() {
    return (select(events)
          ..where((Events t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$EventsTable>>[
            ($EventsTable t) => OrderingTerm(expression: t.startUtc),
          ]))
        .get();
  }

  Future<List<EventOverrideRow>> overridesForEvents(List<String> eventIds) {
    if (eventIds.isEmpty) return Future<List<EventOverrideRow>>.value(const []);
    return (select(eventOverrides)
          ..where(
            (EventOverrides t) =>
                t.deletedAt.isNull() & t.eventId.isIn(eventIds),
          )
          ..orderBy(<OrderClauseGenerator<$EventOverridesTable>>[
            ($EventOverridesTable t) =>
                OrderingTerm(expression: t.occurrenceStartUtc),
          ]))
        .get();
  }

  Future<List<EventOverrideRow>> overridesForEvent(String eventId) {
    return (select(eventOverrides)
          ..where(
            (EventOverrides t) =>
                t.deletedAt.isNull() & t.eventId.equals(eventId),
          )
          ..orderBy(<OrderClauseGenerator<$EventOverridesTable>>[
            ($EventOverridesTable t) =>
                OrderingTerm(expression: t.occurrenceStartUtc),
          ]))
        .get();
  }

  // ------------------------------------------------------------------ outbox

  Future<List<OutboxRow>> pendingOutbox({int limit = 50}) {
    return (select(outboxEntries)
          ..orderBy(<OrderClauseGenerator<$OutboxEntriesTable>>[
            ($OutboxEntriesTable t) => OrderingTerm(expression: t.seq),
          ])
          ..limit(limit))
        .get();
  }

  Future<int> outboxCount() async {
    final Expression<int> count = outboxEntries.seq.count();
    final TypedResult row = await (selectOnly(
      outboxEntries,
    )..addColumns(<Expression<Object>>[count])).getSingle();
    return row.read(count) ?? 0;
  }

  Future<OutboxRow?> outboxByClientOpId(String clientOpId) {
    return (select(outboxEntries)
          ..where((OutboxEntries t) => t.clientOpId.equals(clientOpId)))
        .getSingleOrNull();
  }

  // -------------------------------------------------------------------- meta

  Future<String?> readMeta(String key) async {
    final SyncMetaRow? row = await (select(
      syncMetaEntries,
    )..where((SyncMetaEntries t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeMeta(String key, String value) {
    return into(syncMetaEntries).insertOnConflictUpdate(
      SyncMetaEntriesCompanion.insert(key: key, value: value),
    );
  }

  Future<int> readCursor() async {
    final String? raw = await readMeta('cursor');
    return raw == null ? 0 : int.tryParse(raw) ?? 0;
  }

  /// 换账号：清空全部业务行、outbox 与同步游标（单账号本地库不支持多租户）。
  Future<void> wipeAll() async {
    await transaction(() async {
      await delete(events).go();
      await delete(eventOverrides).go();
      await delete(calendars).go();
      await delete(tags).go();
      await delete(outboxEntries).go();
      await delete(syncMetaEntries).go();
    });
  }
}
