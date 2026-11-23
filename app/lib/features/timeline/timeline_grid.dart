import 'package:flutter/material.dart';

import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import '../state/event_queries.dart';
import 'timeline_axis.dart';
import 'timeline_event_card.dart';
import 'timeline_grid_chrome.dart';
import 'timeline_layout.dart';

/// 周/日视图共用的时间轴（0–24 小时）。
///
/// [days] 长度为 1 时是日视图，7 时是周视图；全天事件固定在顶部，
/// 定时事件按 [layoutTimelineDay] 的贪心分栏结果绝对定位。
class TimelineGrid extends StatefulWidget {
  const TimelineGrid({
    super.key,
    required this.days,
    required this.instances,
    required this.dates,
    required this.formatter,
    required this.calendars,
    required this.onCreate,
    required this.onOpen,
    this.hourHeight = 56,
    this.showNowLine = true,
    this.onDayHeaderTap,
  });

  final List<DateTime> days;
  final List<EventInstance> instances;
  final CivilDates dates;
  final TimeFormatter formatter;
  final List<Calendar>? calendars;
  final void Function(DateTime day, int hour) onCreate;
  final void Function(EventInstance instance) onOpen;
  final double hourHeight;
  final bool showNowLine;
  final void Function(DateTime day)? onDayHeaderTap;

  @override
  State<TimelineGrid> createState() => _TimelineGridState();
}

class _TimelineGridState extends State<TimelineGrid> {
  late final ScrollController _scrollController = ScrollController(
    initialScrollOffset: 8 * widget.hourHeight,
  );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final int now = DateTime.now().millisecondsSinceEpoch;
    final DateTime today = widget.dates.fromUtc(now);

    final List<EventInstance> allDayInstances = widget.instances
        .where((EventInstance item) => item.isAllDay)
        .toList(growable: false);
    final Map<int, List<EventInstance>> allDay = <int, List<EventInstance>>{
      for (int index = 0; index < widget.days.length; index++)
        index: instancesOnDay(
          allDayInstances,
          widget.days[index],
          widget.dates,
        ),
    };
    final bool hasAllDay = allDay.values.any(
      (List<EventInstance> items) => items.isNotEmpty,
    );

    return Column(
      children: <Widget>[
        TimelineDayHeader(
          days: widget.days,
          dates: widget.dates,
          formatter: widget.formatter,
          today: today,
          onDayTap: widget.onDayHeaderTap,
        ),
        if (hasAllDay)
          TimelineAllDayStrip(
            days: widget.days,
            allDay: allDay,
            calendars: widget.calendars,
            onOpen: widget.onOpen,
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double columnWidth =
                  (constraints.maxWidth - timelineGutterWidth) /
                  widget.days.length;
              return SingleChildScrollView(
                controller: _scrollController,
                child: SizedBox(
                  height: 24 * widget.hourHeight + 8,
                  child: Stack(
                    children: <Widget>[
                      ...timelineHourLines(
                        faded: scheme.outlineVariant.withValues(alpha: 0.35),
                        strong: scheme.outlineVariant.withValues(alpha: 0.8),
                        hourHeight: widget.hourHeight,
                      ),
                      ...timelineHourLabels(
                        days: widget.days,
                        dates: widget.dates,
                        formatter: widget.formatter,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        hourHeight: widget.hourHeight,
                      ),
                      ...timelineDayDividers(
                        dayCount: widget.days.length,
                        columnWidth: columnWidth,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      ...timelineHourTapAreas(
                        days: widget.days,
                        columnWidth: columnWidth,
                        hourHeight: widget.hourHeight,
                        onCreate: widget.onCreate,
                      ),
                      for (int day = 0; day < widget.days.length; day++)
                        ..._buildBlocks(context, day, columnWidth),
                      if (widget.showNowLine)
                        ...timelineNowLine(
                          days: widget.days,
                          dates: widget.dates,
                          columnWidth: columnWidth,
                          hourHeight: widget.hourHeight,
                          nowUtc: now,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBlocks(BuildContext context, int day, double columnWidth) {
    final ThemeData theme = Theme.of(context);
    final List<TimelineBlock> blocks = layoutTimelineDay(
      instances: widget.instances,
      day: widget.days[day],
      dates: widget.dates,
      hourHeight: widget.hourHeight,
    );
    return <Widget>[
      for (final TimelineBlock block in blocks)
        Positioned(
          left:
              timelineGutterWidth +
              day * columnWidth +
              block.column * (columnWidth / block.columns) +
              1.5,
          top: block.top,
          width: (columnWidth / block.columns - 3).clamp(8, double.infinity),
          height: block.height,
          child: TimelineEventCard(
            block: block,
            color: eventColor(
              block.instance,
              widget.calendars,
              theme.colorScheme,
            ),
            formatter: widget.formatter,
            onTap: () => widget.onOpen(block.instance),
          ),
        ),
    ];
  }
}
