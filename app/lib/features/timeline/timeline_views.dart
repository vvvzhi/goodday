import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/error_retry.dart';
import '../common/loading_skeleton.dart';
import '../state/event_queries.dart';
import '../state/view_state.dart';
import 'timeline_grid.dart';

/// 周视图：7 天时间轴，重叠事件在各自日内横向分栏。
class WeekView extends ConsumerWidget {
  const WeekView({
    super.key,
    required this.onCreate,
    required this.onOpen,
    this.onSelectDay,
  });

  final void Function(DateTime day, int hour) onCreate;
  final void Function(EventInstance instance) onOpen;
  final void Function(DateTime day)? onSelectDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final DateTime start = dates.startOfWeek(view.anchor);
    final List<DateTime> days = List<DateTime>.generate(
      7,
      (int index) => dates.addDays(start, index),
    );

    return _TimelineAsync(
      days: days,
      hourHeight: 52,
      onCreate: onCreate,
      onOpen: onOpen,
      onSelectDay: onSelectDay,
    );
  }
}

/// 日视图：单日时间轴 + 当前时间红线。
class DayView extends ConsumerWidget {
  const DayView({super.key, required this.onCreate, required this.onOpen});

  final void Function(DateTime day, int hour) onCreate;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    return _TimelineAsync(
      days: <DateTime>[view.anchor],
      hourHeight: 64,
      onCreate: onCreate,
      onOpen: onOpen,
    );
  }
}

class _TimelineAsync extends ConsumerWidget {
  const _TimelineAsync({
    required this.days,
    required this.hourHeight,
    required this.onCreate,
    required this.onOpen,
    this.onSelectDay,
  });

  final List<DateTime> days;
  final double hourHeight;
  final void Function(DateTime day, int hour) onCreate;
  final void Function(EventInstance instance) onOpen;
  final void Function(DateTime day)? onSelectDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<EventInstance>> async = ref.watch(
      visibleInstancesProvider,
    );
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final List<Calendar>? calendars = ref.watch(calendarsProvider).value;

    return async.when(
      skipLoadingOnReload: true,
      loading: () => const LoadingSkeleton(rows: 6),
      error: (Object error, StackTrace stack) => ErrorRetry(
        message: '$error',
        onRetry: () => ref.invalidate(instancesProvider),
      ),
      data: (List<EventInstance> instances) => TimelineGrid(
        key: ValueKey<int>(days.first.millisecondsSinceEpoch),
        days: days,
        instances: instances,
        dates: dates,
        formatter: formatter,
        calendars: calendars,
        hourHeight: hourHeight,
        onCreate: onCreate,
        onOpen: onOpen,
        onDayHeaderTap: onSelectDay,
      ),
    );
  }
}
