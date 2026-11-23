import 'package:test/test.dart';
import 'package:goodday_api/goodday_api.dart';

// tests for Event
void main() {
  final Event? instance = /* Event(...) */ null;
  // TODO add properties to the entity

  group(Event, () {
    // String id
    test('to test the property `id`', () async {
      // TODO
    });

    // String calendarId
    test('to test the property `calendarId`', () async {
      // TODO
    });

    // String title
    test('to test the property `title`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int startUtc
    test('to test the property `startUtc`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int endUtc
    test('to test the property `endUtc`', () async {
      // TODO
    });

    // IANA timezone name, e.g. `Europe/Berlin`
    // String timezone
    test('to test the property `timezone`', () async {
      // TODO
    });

    // bool isAllDay
    test('to test the property `isAllDay`', () async {
      // TODO
    });

    // List<String> tagIds
    test('to test the property `tagIds`', () async {
      // TODO
    });

    // List<Reminder> reminders
    test('to test the property `reminders`', () async {
      // TODO
    });

    // EventStatus status
    test('to test the property `status`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int createdAt
    test('to test the property `createdAt`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int updatedAt
    test('to test the property `updatedAt`', () async {
      // TODO
    });

    // String description
    test('to test the property `description`', () async {
      // TODO
    });

    // String location
    test('to test the property `location`', () async {
      // TODO
    });

    // Calendar date, `YYYY-MM-DD`
    // String allDayStartDate
    test('to test the property `allDayStartDate`', () async {
      // TODO
    });

    // Calendar date, `YYYY-MM-DD`
    // String allDayEndDate
    test('to test the property `allDayEndDate`', () async {
      // TODO
    });

    // RFC5545 RRULE only — no `DTSTART:`, no `EXDATE`, no line folding. 例：`FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20261231T235959Z`。 服务端只做白名单/长度校验，不解析语义、不展开。 拒绝：`FREQ=SECONDLY`、`FREQ=MINUTELY`、`COUNT` > 5000。
    // String rrule
    test('to test the property `rrule`', () async {
      // TODO
    });

    // UTC epoch milliseconds
    // int deletedAt
    test('to test the property `deletedAt`', () async {
      // TODO
    });
  });
}
