import 'package:meta/meta.dart';

import '../../../core/time/civil_dates.dart';
import '../../../domain/domain.dart';

/// 时间轴上的一块事件（已裁剪到当天并分好栏）。
@immutable
class TimelineBlock {
  const TimelineBlock({
    required this.instance,
    required this.startUtc,
    required this.endUtc,
    required this.top,
    required this.height,
    required this.column,
    required this.columns,
  });

  final EventInstance instance;
  final int startUtc;
  final int endUtc;
  final double top;
  final double height;

  /// 横向分栏下标与总栏数。
  final int column;
  final int columns;
}

/// 重叠事件按“贪心分组 + 最早可用栏”布局。
///
/// * 先按开始时间排序，把互相重叠（传递闭包）的事件切成一个 cluster；
/// * cluster 内每次放进第一个已经空闲的栏，栏数即该 cluster 的总栏数；
/// * 全天事件不参与，由调用方放到顶部“全天”区。
List<TimelineBlock> layoutTimelineDay({
  required List<EventInstance> instances,
  required DateTime day,
  required CivilDates dates,
  required double hourHeight,
  double minHeight = 20,
}) {
  final int dayStart = dates.startOfDayUtc(day);
  final int dayEnd = dates.endOfDayUtc(day);

  final List<TimelineBlock> blocks = <TimelineBlock>[];
  final List<_Span> spans = <_Span>[];
  for (final EventInstance instance in instances) {
    if (instance.isAllDay) continue;
    if (instance.startUtc >= dayEnd || instance.endUtc <= dayStart) continue;
    final int start = instance.startUtc < dayStart
        ? dayStart
        : instance.startUtc;
    final int end = instance.endUtc > dayEnd ? dayEnd : instance.endUtc;
    if (end <= start) continue;
    spans.add(_Span(instance: instance, start: start, end: end));
  }
  spans.sort((_Span a, _Span b) {
    final int byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    return b.end.compareTo(a.end);
  });

  int index = 0;
  while (index < spans.length) {
    int clusterEnd = spans[index].end;
    int next = index + 1;
    while (next < spans.length && spans[next].start < clusterEnd) {
      if (spans[next].end > clusterEnd) clusterEnd = spans[next].end;
      next++;
    }

    final List<int> columnEnds = <int>[];
    final List<int> assigned = <int>[];
    for (int i = index; i < next; i++) {
      int column = 0;
      while (column < columnEnds.length &&
          columnEnds[column] > spans[i].start) {
        column++;
      }
      if (column == columnEnds.length) {
        columnEnds.add(spans[i].end);
      } else {
        columnEnds[column] = spans[i].end;
      }
      assigned.add(column);
    }
    final int columns = columnEnds.length;

    for (int i = index; i < next; i++) {
      final _Span span = spans[i];
      final double top =
          (span.start - dayStart) / Duration.millisecondsPerHour * hourHeight;
      double height =
          (span.end - span.start) / Duration.millisecondsPerHour * hourHeight;
      if (height < minHeight) height = minHeight;
      blocks.add(
        TimelineBlock(
          instance: span.instance,
          startUtc: span.start,
          endUtc: span.end,
          top: top,
          height: height,
          column: assigned[i - index],
          columns: columns,
        ),
      );
    }
    index = next;
  }

  return blocks;
}

class _Span {
  const _Span({required this.instance, required this.start, required this.end});

  final EventInstance instance;
  final int start;
  final int end;
}
