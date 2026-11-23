import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../state/event_queries.dart';
import '../state/view_state.dart';

/// 侧边栏的迷你月历：显示事件圆点，点击跳转日期。
class MiniMonth extends ConsumerWidget {
  const MiniMonth({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final AsyncValue<List<EventInstance>> async = ref.watch(
      filteredRangeInstancesProvider(ref.watch(sidebarRangeProvider)),
    );
    final List<EventInstance> instances =
        async.value ?? const <EventInstance>[];
    final DateTime today = dates.fromUtc(DateTime.now().millisecondsSinceEpoch);
    final DateTime gridStart = dates.monthGridStart(view.anchor);
    final List<DateTime> days = List<DateTime>.generate(
      42,
      (int index) => dates.addDays(gridStart, index),
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                tooltip: '上个月',
                visualDensity: VisualDensity.compact,
                onPressed: () => ref
                    .read(calendarViewControllerProvider.notifier)
                    .setAnchor(dates.addMonths(view.anchor, -1)),
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              Expanded(
                child: Text(
                  formatter.formatMonth(
                    dates.startOfDayUtc(dates.startOfMonth(view.anchor)),
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: '下个月',
                visualDensity: VisualDensity.compact,
                onPressed: () => ref
                    .read(calendarViewControllerProvider.notifier)
                    .setAnchor(dates.addMonths(view.anchor, 1)),
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              for (int index = 0; index < 7; index++)
                Expanded(
                  child: Center(
                    child: Text(
                      formatter.formatWeekdayNarrow(
                        dates.startOfDayUtc(days[index]),
                      ),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          for (int week = 0; week < 6; week++)
            SizedBox(
              height: 32,
              child: Row(
                children: <Widget>[
                  for (int col = 0; col < 7; col++)
                    Expanded(
                      child: _MiniDay(
                        label: formatter.formatDayNumber(
                          dates.startOfDayUtc(days[week * 7 + col]),
                        ),
                        isToday: dates.isSameDay(days[week * 7 + col], today),
                        isSelected: dates.isSameDay(
                          days[week * 7 + col],
                          view.anchor,
                        ),
                        inMonth:
                            days[week * 7 + col].month == view.anchor.month,
                        hasEvents: instancesOnDay(
                          instances,
                          days[week * 7 + col],
                          dates,
                        ).isNotEmpty,
                        onTap: () => ref
                            .read(calendarViewControllerProvider.notifier)
                            .jumpTo(days[week * 7 + col]),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniDay extends StatelessWidget {
  const _MiniDay({
    required this.label,
    required this.isToday,
    required this.isSelected,
    required this.inMonth,
    required this.hasEvents,
    required this.onTap,
  });

  final String label;
  final bool isToday;
  final bool isSelected;
  final bool inMonth;
  final bool hasEvents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color textColor = isSelected
        ? scheme.onPrimary
        : inMonth
        ? scheme.onSurface
        : scheme.onSurfaceVariant.withValues(alpha: 0.45);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 22,
            height: 20,
            alignment: Alignment.center,
            decoration: isSelected
                ? BoxDecoration(color: scheme.primary, shape: BoxShape.circle)
                : isToday
                ? BoxDecoration(
                    border: Border.all(color: scheme.primary),
                    shape: BoxShape.circle,
                  )
                : null,
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 1),
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: hasEvents
                  ? (isSelected ? scheme.onSurface : scheme.primary)
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
