import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/local_store.dart';
import 'providers.dart';
import 'repositories/calendar_repository.dart';

/// 首次启动时保证至少有一个日历，否则编辑器无法保存事件。
///
/// 只在“一个日历都没有”时创建；用户主动删光日历后重启也会重新补一个。
Future<void> ensureDefaultCalendar(ProviderContainer container) async {
  final LocalStore store = container.read(localStoreProvider);
  final calendars = await store.calendars();
  if (calendars.isNotEmpty) return;
  await CalendarRepository(store)
      .create(name: '我的日历', color: '#2F6FEB', isDefault: true);
}
