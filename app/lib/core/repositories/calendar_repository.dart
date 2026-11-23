import '../../domain/domain.dart';
import '../db/local_store.dart';

/// 日历读写的业务门面：每次写都会先落 outbox（见 [LocalStore]）。
class CalendarRepository {
  CalendarRepository(this._store);

  final LocalStore _store;

  Stream<List<Calendar>> watchAll() => _store.watchCalendars();

  Future<List<Calendar>> list() => _store.calendars();

  Future<Calendar> create({
    required String name,
    required String color,
    int sortOrder = 0,
    bool isVisible = true,
    bool isDefault = false,
  }) {
    final int now = _store.nowMillis();
    return _store.saveCalendar(
      Calendar(
        id: _store.nextId(),
        name: name,
        color: color,
        sortOrder: sortOrder,
        isVisible: isVisible,
        isDefault: isDefault,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<Calendar> update(Calendar calendar) => _store.saveCalendar(calendar);

  Future<void> delete(String id) => _store.deleteCalendar(id);
}

/// 标签门面。
class TagRepository {
  TagRepository(this._store);

  final LocalStore _store;

  Stream<List<Tag>> watchAll() => _store.watchTags();

  Future<List<Tag>> list() => _store.tags();

  Future<Tag> create({required String name, required String color}) {
    final int now = _store.nowMillis();
    return _store.saveTag(
      Tag(
        id: _store.nextId(),
        name: name,
        color: color,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<Tag> update(Tag tag) => _store.saveTag(tag);

  Future<void> delete(String id) => _store.deleteTag(id);
}
