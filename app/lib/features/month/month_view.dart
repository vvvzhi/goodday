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
import 'month_layout.dart';
import 'month_week_row.dart';

/// 月视图：固定 6 行 × 7 列，跨天事件按周裁剪后横跨多格。
class MonthView extends ConsumerWidget {
  const MonthView({super.key, required this.onCreate, required this.onOpen});

  final void Function(DateTime day) onCreate;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final AsyncValue<List<EventInstance>> async = ref.watch(
      visibleInstancesProvider,
    );
    final List<Calendar>? calendars = ref.watch(calendarsProvider).value;
    final DateTime today = dates.fromUtc(DateTime.now().millisecondsSinceEpoch);

    final DateTime gridStart = dates.monthGridStart(view.anchor);
    final List<DateTime> days = List<DateTime>.generate(
      42,
      (int index) => dates.addDays(gridStart, index),
    );

    return async.when(
      skipLoadingOnReload: true,
      loading: () => const LoadingSkeleton(rows: 5),
      error: (Object error, StackTrace stack) => ErrorRetry(
        message: '$error',
        onRetry: () => ref.invalidate(instancesProvider),
      ),
      data: (List<EventInstance> instances) {
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final double weekdayHeight = scaler.scale(12) + 12;
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double rowHeight =
                (constraints.maxHeight - weekdayHeight) / 6;
            final double headerHeight = scaler.scale(12) + 12;
            final double barHeight = (scaler.scale(11) + 8).clamp(18, 30);
            final int maxLanes = ((rowHeight - headerHeight - 4) / barHeight)
                .floor()
                .clamp(1, 3);

            return Column(
              children: <Widget>[
                SizedBox(
                  height: weekdayHeight,
                  child: Row(
                    children: <Widget>[
                      for (int index = 0; index < 7; index++)
                        Expanded(
                          child: Center(
                            child: Text(
                              formatter.formatWeekdayNarrow(
                                dates.startOfDayUtc(days[index]),
                              ),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      for (int week = 0; week < 6; week++)
                        Expanded(
                          child: MonthWeekRow(
                            days: days.sublist(week * 7, week * 7 + 7),
                            layout: layoutMonthWeek(
                              instances: instances,
                              weekStart: days[week * 7],
                              dates: dates,
                              maxLanes: maxLanes,
                            ),
                            today: today,
                            anchorMonth: view.anchor.month,
                            calendars: calendars,
                            formatter: formatter,
                            dates: dates,
                            onCreate: onCreate,
                            onOpen: onOpen,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
