import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/sync/conflict_resolver.dart';
import 'package:goodday/domain/entity_types.dart';

void main() {
  const ConflictResolver resolver = ConflictResolver();

  PendingChange local({
    int updatedAt = 2000,
    SyncOpKind kind = SyncOpKind.upsert,
  }) {
    return PendingChange(
      clientOpId: 'op-1',
      entity: EntityType.event,
      kind: kind,
      entityId: 'e1',
      baseRev: 5,
      clientUpdatedAt: updatedAt,
      payload: const <String, Object?>{'id': 'e1'},
    );
  }

  test('本地 updatedAt 更大 → 本地赢（重推）', () {
    expect(
      resolver.decide(
        local: local(updatedAt: 2000),
        serverUpdatedAt: 1999,
        serverDeleted: false,
      ),
      ConflictWinner.local,
    );
  });

  test('updatedAt 相等 → 服务端赢（避免无限互推）', () {
    expect(
      resolver.decide(
        local: local(updatedAt: 2000),
        serverUpdatedAt: 2000,
        serverDeleted: false,
      ),
      ConflictWinner.server,
    );
  });

  test('本地更旧 → 服务端赢（覆盖本地）', () {
    expect(
      resolver.decide(
        local: local(updatedAt: 1000),
        serverUpdatedAt: 2000,
        serverDeleted: false,
      ),
      ConflictWinner.server,
    );
  });

  test('服务端是墓碑：本地也是删除 → 服务端赢（无需重推）', () {
    expect(
      resolver.decide(
        local: local(kind: SyncOpKind.delete),
        serverUpdatedAt: null,
        serverDeleted: true,
      ),
      ConflictWinner.server,
    );
  });

  test('服务端是墓碑：本地是 upsert → 本地赢（resurrect）', () {
    expect(
      resolver.decide(
        local: local(),
        serverUpdatedAt: null,
        serverDeleted: true,
      ),
      ConflictWinner.local,
    );
  });
}
