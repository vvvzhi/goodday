/// Drift 表结构：与服务端一一对应，额外增加同步元数据列：
/// `rev`、`sync_state(pending/synced)`、`client_op_id`。
///
/// 约定：
/// * 所有时间列都是 **UTC 毫秒** INTEGER；
/// * `deleted_at` 是软删除墓碑（服务端语义），非 null 即删除；
/// * 索引在 `AppDatabase.migration` 里显式建（见 `database.dart`），
///   方便审阅“哪个查询走哪个索引”。
library;

import 'package:drift/drift.dart';

import 'converters.dart';

/// 日历。
@DataClassName('CalendarRow')
class Calendars extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get color => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isVisible => boolean().withDefault(const Constant(true))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  // ---- 本地同步元数据
  IntColumn get rev => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('synced'))();
  TextColumn get clientOpId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 标签。
@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get color => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  IntColumn get rev => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('synced'))();
  TextColumn get clientOpId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 事件（单次 + 重复 master 共用；**不存展开结果**）。
@DataClassName('EventRow')
class Events extends Table {
  TextColumn get id => text()();
  TextColumn get calendarId => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get location => text().nullable()();
  IntColumn get startUtc => integer()();
  IntColumn get endUtc => integer()();
  TextColumn get timezone => text()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  TextColumn get allDayStartDate => text().nullable()();
  TextColumn get allDayEndDate => text().nullable()();
  TextColumn get rrule => text().nullable()();
  TextColumn get tagIds => text().map(const StringListConverter())();
  TextColumn get reminders => text().map(const ReminderListConverter())();
  TextColumn get status => text().withDefault(const Constant('confirmed'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  IntColumn get rev => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('synced'))();
  TextColumn get clientOpId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 重复系列的“某一次”例外。业务键 `(event_id, occurrence_start_utc)`。
@DataClassName('EventOverrideRow')
class EventOverrides extends Table {
  TextColumn get id => text()();
  TextColumn get eventId => text()();
  IntColumn get occurrenceStartUtc => integer()();
  TextColumn get kind => text()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  TextColumn get title => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get location => text().nullable()();
  IntColumn get startUtc => integer().nullable()();
  IntColumn get endUtc => integer().nullable()();
  TextColumn get timezone => text().nullable()();
  TextColumn get allDayStartDate => text().nullable()();
  TextColumn get allDayEndDate => text().nullable()();
  TextColumn get reminders => text().map(const ReminderListConverter())();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  IntColumn get rev => integer().nullable()();
  TextColumn get syncState => text().withDefault(const Constant('synced'))();
  TextColumn get clientOpId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 本地写操作队列：先落 outbox，再写业务行（同一事务）。
@DataClassName('OutboxRow')
class OutboxEntries extends Table {
  /// 本地自增序号，push 时按此顺序提交。
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get clientOpId => text().unique()();
  TextColumn get entity => text()();
  TextColumn get op => text()();
  TextColumn get entityId => text()();

  /// 客户端所知的 rev；新建为 null。
  IntColumn get baseRev => integer().nullable()();
  IntColumn get clientUpdatedAt => integer()();

  /// upsert 的严格 payload（JSON 字符串），delete 为 null。
  TextColumn get payload => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
}

/// 同步元数据（cursor / lastSyncAt …），key-value 存储。
@DataClassName('SyncMetaRow')
class SyncMetaEntries extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}
