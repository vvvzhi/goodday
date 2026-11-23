import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../domain/domain.dart';
import 'view_state.dart';

/// 某个窗口内的实例流（首次立即给快照，之后随本地写入刷新）。
final instancesProvider = StreamProvider.autoDispose
    .family<List<EventInstance>, UtcRange>((Ref ref, UtcRange range) {
      return ref
          .watch(eventRepositoryProvider)
          .watchInstancesInRange(range.startUtc, range.endUtc);
    });

/// 应用「隐藏日历 + 搜索词」之后的实例列表。
final filteredRangeInstancesProvider = Provider.autoDispose
    .family<AsyncValue<List<EventInstance>>, UtcRange>((
      Ref ref,
      UtcRange range,
    ) {
      final AsyncValue<List<EventInstance>> async = ref.watch(
        instancesProvider(range),
      );
      final Set<String> hidden = ref.watch(hiddenCalendarsProvider);
      final List<Calendar>? calendars = ref.watch(calendarsProvider).value;
      final String query = ref.watch(searchQueryProvider).trim().toLowerCase();
      final Set<String> visibleCalendars = <String>{
        for (final Calendar calendar in calendars ?? const <Calendar>[])
          if (calendar.isVisible && !hidden.contains(calendar.id)) calendar.id,
      };
      // 日历表还没加载时不要把所有事件藏起来。
      final bool filterByCalendar = calendars != null && calendars.isNotEmpty;
      return async.whenData(
        (List<EventInstance> list) => list
            .where((EventInstance item) {
              if (filterByCalendar &&
                  item.calendarId != null &&
                  !visibleCalendars.contains(item.calendarId)) {
                return false;
              }
              if (query.isEmpty) return true;
              final String haystack =
                  '${item.title}\n${item.description ?? ''}\n'
                          '${item.location ?? ''}'
                      .toLowerCase();
              return haystack.contains(query);
            })
            .toList(growable: false),
      );
    });

/// 当前视图窗口内、过滤后的实例。
final Provider<AsyncValue<List<EventInstance>>> visibleInstancesProvider =
    Provider<AsyncValue<List<EventInstance>>>((Ref ref) {
      return ref.watch(
        filteredRangeInstancesProvider(ref.watch(visibleRangeProvider)),
      );
    });

/// 单日窗口（详情面板 / 日视图的辅助查询）。
final dayRangeProvider = Provider.family<UtcRange, DateTime>((
  Ref ref,
  DateTime day,
) {
  final CivilDates dates = ref.watch(civilDatesProvider);
  return UtcRange(
    startUtc: dates.startOfDayUtc(day),
    endUtc: dates.endOfDayUtc(day),
  );
});

final dayInstancesProvider =
    Provider.family<AsyncValue<List<EventInstance>>, DateTime>((
      Ref ref,
      DateTime day,
    ) {
      return ref.watch(
        filteredRangeInstancesProvider(ref.watch(dayRangeProvider(day))),
      );
    });

/// 列表视图的一组：某一天 + 当天实例。
@immutable
class InstanceDayGroup {
  const InstanceDayGroup({required this.day, required this.instances});

  final DateTime day;
  final List<EventInstance> instances;
}

/// 按开始日分组（组内全天在前，再按开始时间）。
List<InstanceDayGroup> groupByDay(
  List<EventInstance> instances,
  CivilDates dates,
) {
  final Map<DateTime, List<EventInstance>> buckets =
      <DateTime, List<EventInstance>>{};
  for (final EventInstance instance in instances) {
    final DateTime day = dates.fromUtc(instance.startUtc);
    (buckets[day] ??= <EventInstance>[]).add(instance);
  }
  final List<DateTime> days = buckets.keys.toList()..sort();
  return <InstanceDayGroup>[
    for (final DateTime day in days)
      InstanceDayGroup(
        day: day,
        instances: buckets[day]!
          ..sort((EventInstance a, EventInstance b) {
            if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
            return a.startUtc.compareTo(b.startUtc);
          }),
      ),
  ];
}

/// 与某一天有交集的实例（含跨天事件与全天事件）。
List<EventInstance> instancesOnDay(
  List<EventInstance> instances,
  DateTime day,
  CivilDates dates,
) {
  return instances
      .where((EventInstance instance) {
        final int dayStart = dates.startOfDayUtc(day);
        final int dayEnd = dates.endOfDayUtc(day);
        return instance.startUtc < dayEnd && instance.endUtc > dayStart;
      })
      .toList(growable: false);
}
