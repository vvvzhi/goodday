import 'package:flutter/material.dart';

import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';

/// 时间轴左侧小时刻度栏的宽度（周/日视图共用）。
const double timelineGutterWidth = 52;

/// 当前时间红线的颜色。
const Color timelineNowColor = Color(0xFFE53935);

/// 整点横线（每 6 小时加深一次，便于定位）。
List<Widget> timelineHourLines({
  required Color faded,
  required Color strong,
  required double hourHeight,
}) {
  return <Widget>[
    for (int hour = 0; hour <= 24; hour++)
      Positioned(
        top: hour * hourHeight,
        left: timelineGutterWidth,
        right: 0,
        child: Divider(
          height: 1,
          thickness: 1,
          color: hour % 6 == 0 ? strong : faded,
        ),
      ),
  ];
}

/// 左侧 `01:00 … 23:00` 刻度。
List<Widget> timelineHourLabels({
  required List<DateTime> days,
  required CivilDates dates,
  required TimeFormatter formatter,
  required TextStyle? style,
  required double hourHeight,
}) {
  final DateTime first = days.first;
  return <Widget>[
    for (int hour = 1; hour < 24; hour++)
      Positioned(
        top: hour * hourHeight - 7,
        left: 0,
        width: timelineGutterWidth - 8,
        child: Text(
          formatter.formatTime(
            dates.wallTimeToUtc(
              DateTime.utc(first.year, first.month, first.day, hour),
            ),
          ),
          textAlign: TextAlign.right,
          style: style,
        ),
      ),
  ];
}

/// 天与天之间的竖分隔线。
List<Widget> timelineDayDividers({
  required int dayCount,
  required double columnWidth,
  required Color color,
}) {
  return <Widget>[
    for (int index = 1; index < dayCount; index++)
      Positioned(
        top: 0,
        bottom: 0,
        left: timelineGutterWidth + index * columnWidth,
        child: VerticalDivider(width: 1, thickness: 1, color: color),
      ),
  ];
}

/// 每小时 × 每天的点击区域（点空白处新建事件）。
List<Widget> timelineHourTapAreas({
  required List<DateTime> days,
  required double columnWidth,
  required double hourHeight,
  required void Function(DateTime day, int hour) onCreate,
}) {
  return <Widget>[
    for (int day = 0; day < days.length; day++)
      for (int hour = 0; hour < 24; hour++)
        Positioned(
          left: timelineGutterWidth + day * columnWidth,
          top: hour * hourHeight,
          width: columnWidth,
          height: hourHeight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onCreate(days[day], hour),
          ),
        ),
  ];
}

/// 当前时间红线 + 起点圆点（不在可见范围内时返回空列表）。
List<Widget> timelineNowLine({
  required List<DateTime> days,
  required CivilDates dates,
  required double columnWidth,
  required double hourHeight,
  required int nowUtc,
}) {
  final DateTime today = dates.fromUtc(nowUtc);
  final int index = dates.dayDifference(days.first, today);
  if (index < 0 || index >= days.length) return const <Widget>[];
  final int dayStart = dates.startOfDayUtc(today);
  final int dayEnd = dates.endOfDayUtc(today);
  if (nowUtc < dayStart || nowUtc >= dayEnd) return const <Widget>[];
  final double top =
      (nowUtc - dayStart) / Duration.millisecondsPerHour * hourHeight;
  return <Widget>[
    Positioned(
      top: top,
      left: timelineGutterWidth,
      right: 0,
      child: IgnorePointer(
        child: Container(height: 2, color: timelineNowColor),
      ),
    ),
    Positioned(
      top: top - 3,
      left: timelineGutterWidth + index * columnWidth - 3,
      child: IgnorePointer(
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: timelineNowColor,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  ];
}
