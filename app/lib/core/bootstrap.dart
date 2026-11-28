// `ProviderListenable` 只在 misc 里转出（主入口不导出它）。
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'db/local_store.dart';
import 'providers.dart';
import 'repositories/calendar_repository.dart';

/// 读 provider 的最小抽象：`ProviderContainer.read` 与 `WidgetRef.read` 都满足它。
typedef ProviderReader = T Function<T>(ProviderListenable<T> provider);

/// 保证至少有一个日历，否则编辑器无法保存事件。
///
/// 只在“一个日历都没有”时创建；用户主动删光日历后重启也会重新补一个。
/// 换账号清库之后同样要调用（见 `AccountIsolation`），否则新账号第一次
/// 打开编辑器会报「还没有可用的日历」。
Future<void> ensureDefaultCalendar(ProviderReader read) async {
  final LocalStore store = read(localStoreProvider);
  final calendars = await store.calendars();
  if (calendars.isNotEmpty) return;
  await CalendarRepository(store)
      .create(name: '我的日历', color: '#2F6FEB', isDefault: true);
}
