import 'package:flutter_test/flutter_test.dart';
import 'package:goodday/core/reminders/notification_id.dart';

void main() {
  test('同一 event + 实例 + 提醒下标 → 稳定且落在业务区间', () {
    final int id = notificationIdFor(
      eventId: 'event-1',
      occurrenceStartUtc: 1770000000000,
      reminderIndex: 0,
    );

    expect(
      id,
      notificationIdFor(
        eventId: 'event-1',
        occurrenceStartUtc: 1770000000000,
        reminderIndex: 0,
      ),
    );
    expect(id, greaterThanOrEqualTo(100));
    expect(id, lessThan(0x7FFFFFFF));
  });

  test('同一实例的多个提醒互不覆盖', () {
    final Set<int> ids = <int>{
      for (int index = 0; index < 5; index++)
        notificationIdFor(
          eventId: 'event-1',
          occurrenceStartUtc: 1770000000000,
          reminderIndex: index,
        ),
    };
    expect(ids, hasLength(5));
  });

  test('不同实例 / 不同事件互不覆盖', () {
    final Set<int> ids = <int>{
      notificationIdFor(
        eventId: 'event-1',
        occurrenceStartUtc: 1770000000000,
        reminderIndex: 0,
      ),
      notificationIdFor(
        eventId: 'event-1',
        occurrenceStartUtc: 1770086400000,
        reminderIndex: 0,
      ),
      notificationIdFor(
        eventId: 'event-2',
        occurrenceStartUtc: 1770000000000,
        reminderIndex: 0,
      ),
    };
    expect(ids, hasLength(3));
  });

  test('测试提醒 id 避开业务区间（1..99）', () {
    for (int slot = 0; slot < probeNotificationIdCount; slot++) {
      final int id = probeNotificationId(slot);
      expect(id, greaterThanOrEqualTo(probeNotificationIdBase));
      expect(id, lessThan(100));
    }
  });
}
