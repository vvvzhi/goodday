import 'package:flutter/material.dart';

import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import 'month_layout.dart';

/// 月视图的一行（一周 7 格 + 跨格事件条）。
class MonthWeekRow extends StatelessWidget {
  const MonthWeekRow({
    super.key,
    required this.days,
    required this.layout,
    required this.today,
    required this.anchorMonth,
    required this.calendars,
    required this.formatter,
    required this.dates,
    required this.onCreate,
    required this.onOpen,
  });

  final List<DateTime> days;
  final MonthWeekLayout layout;
  final DateTime today;
  final int anchorMonth;
  final List<Calendar>? calendars;
  final TimeFormatter formatter;
  final CivilDates dates;
  final void Function(DateTime day) onCreate;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double headerHeight = scaler.scale(12) + 12;
    final double barHeight = (scaler.scale(11) + 8).clamp(18, 30);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double columnWidth = constraints.maxWidth / 7;
        return Stack(
          children: <Widget>[
            Row(
              children: <Widget>[
                for (int index = 0; index < 7; index++)
                  Expanded(
                    child: _DayCell(
                      day: days[index],
                      dayLabel: formatter.formatDayNumber(
                        dates.startOfDayUtc(days[index]),
                      ),
                      isToday: _sameDay(days[index], today),
                      inMonth: days[index].month == anchorMonth,
                      overflow: layout.overflow[index],
                      onTap: () => onCreate(days[index]),
                    ),
                  ),
              ],
            ),
            for (final MonthSegment segment in layout.visible)
              Positioned(
                left: segment.startCol * columnWidth + 2,
                top: headerHeight + segment.lane * barHeight,
                width: (segment.span * columnWidth - 4).clamp(
                  0,
                  double.infinity,
                ),
                height: barHeight - 2,
                child: _EventBar(
                  segment: segment,
                  color: eventColor(
                    segment.instance,
                    calendars,
                    theme.colorScheme,
                  ),
                  onTap: () => onOpen(segment.instance),
                ),
              ),
          ],
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.dayLabel,
    required this.isToday,
    required this.inMonth,
    required this.overflow,
    required this.onTap,
  });

  final DateTime day;
  final String dayLabel;
  final bool isToday;
  final bool inMonth;
  final int overflow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color text = inMonth
        ? scheme.onSurface
        : scheme.onSurfaceVariant.withValues(alpha: 0.55);

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: isToday
                  ? BoxDecoration(color: scheme.primary, shape: BoxShape.circle)
                  : null,
              child: Text(
                dayLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isToday ? scheme.onPrimary : text,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const Spacer(),
            if (overflow > 0)
              Text(
                '+$overflow',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EventBar extends StatelessWidget {
  const _EventBar({
    required this.segment,
    required this.color,
    required this.onTap,
  });

  final MonthSegment segment;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final EventInstance instance = segment.instance;
    final BorderRadius radius = BorderRadius.horizontal(
      left: Radius.circular(segment.continuesBefore ? 2 : 6),
      right: Radius.circular(segment.continuesAfter ? 2 : 6),
    );
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          decoration: BoxDecoration(
            color: eventFill(color, theme.brightness),
            borderRadius: radius,
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.centerLeft,
          child: Text(
            instance.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
