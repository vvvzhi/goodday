import 'package:flutter/material.dart';

import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import 'timeline_axis.dart';

/// 时间轴顶部：星期 + 日号（今天高亮）。点击可切到日视图。
class TimelineDayHeader extends StatelessWidget {
  const TimelineDayHeader({
    super.key,
    required this.days,
    required this.dates,
    required this.formatter,
    required this.today,
    this.onDayTap,
  });

  final List<DateTime> days;
  final CivilDates dates;
  final TimeFormatter formatter;
  final DateTime today;
  final void Function(DateTime day)? onDayTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return SizedBox(
      height: 52,
      child: Row(
        children: <Widget>[
          const SizedBox(width: timelineGutterWidth),
          for (final DateTime day in days)
            Expanded(
              child: InkWell(
                onTap: onDayTap == null ? null : () => onDayTap!(day),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      formatter.formatWeekdayNarrow(dates.startOfDayUtc(day)),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: _sameDay(day, today)
                          ? BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            )
                          : null,
                      child: Text(
                        formatter.formatDayNumber(dates.startOfDayUtc(day)),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: _sameDay(day, today)
                              ? scheme.onPrimary
                              : scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// 时间轴顶部的全天事件区（每天最多显示 2 条，其余折叠成 `+N`）。
class TimelineAllDayStrip extends StatelessWidget {
  const TimelineAllDayStrip({
    super.key,
    required this.days,
    required this.allDay,
    required this.calendars,
    required this.onOpen,
  });

  final List<DateTime> days;

  /// 天序号 → 该天的全天事件。
  final Map<int, List<EventInstance>> allDay;
  final List<Calendar>? calendars;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      height: 46,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: timelineGutterWidth,
            child: Padding(
              padding: const EdgeInsets.only(top: 6, right: 8),
              child: Text(
                '全天',
                textAlign: TextAlign.right,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          for (int day = 0; day < days.length; day++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final EventInstance instance in allDay[day]!.take(2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: _AllDayChip(
                          instance: instance,
                          color: eventColor(
                            instance,
                            calendars,
                            theme.colorScheme,
                          ),
                          onTap: () => onOpen(instance),
                        ),
                      ),
                    if (allDay[day]!.length > 2)
                      Text(
                        '+${allDay[day]!.length - 2}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({
    required this.instance,
    required this.color,
    required this.onTap,
  });

  final EventInstance instance;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: eventFill(color, theme.brightness),
          borderRadius: BorderRadius.circular(4),
          border: Border(left: BorderSide(color: color, width: 2)),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          instance.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall,
        ),
      ),
    );
  }
}
