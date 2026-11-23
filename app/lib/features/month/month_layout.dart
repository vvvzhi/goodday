import 'package:meta/meta.dart';

import '../../../core/time/civil_dates.dart';
import '../../../domain/domain.dart';

/// 月视图中的一段事件条（已裁剪到某一周）。
@immutable
class MonthSegment {
  const MonthSegment({
    required this.instance,
    required this.startCol,
    required this.endCol,
    required this.lane,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final EventInstance instance;

  /// 列区间 `[startCol, endCol)`，0..6 / 1..7。
  final int startCol;
  final int endCol;

  /// 第几条横向栏（0 起）。
  final int lane;

  /// 事件在这一周之前/之后还有延续（用于圆角与省略号）。
  final bool continuesBefore;
  final bool continuesAfter;

  int get span => endCol - startCol;
}

@immutable
class MonthWeekLayout {
  const MonthWeekLayout({required this.visible, required this.overflow});

  /// 能放进当前行高的分段（`lane < maxLanes`）。
  final List<MonthSegment> visible;

  /// 每列放不下的事件数（用于 `+N` 角标）。
  final List<int> overflow;
}

/// 按“开始列 → 跨度”排序后贪心分配横向栏。
///
/// 规则：
/// * 同一周内，跨天事件被裁剪成一段；
/// * 先放开始更早的，再放更长的；
/// * 栏内事件互不重叠（下一段的 startCol ≥ 上一段的 endCol）。
MonthWeekLayout layoutMonthWeek({
  required List<EventInstance> instances,
  required DateTime weekStart,
  required CivilDates dates,
  int maxLanes = 3,
}) {
  final List<MonthSegment> segments = <MonthSegment>[];
  for (final EventInstance instance in instances) {
    final DateTime first = dates.fromUtc(instance.startUtc);
    final DateTime last = dates.lastDayOf(instance.startUtc, instance.endUtc);
    final int rawStart = dates.dayDifference(weekStart, first);
    final int rawEnd = dates.dayDifference(weekStart, last) + 1;
    if (rawEnd <= 0 || rawStart >= 7) continue;
    segments.add(
      MonthSegment(
        instance: instance,
        startCol: rawStart < 0 ? 0 : rawStart,
        endCol: rawEnd > 7 ? 7 : rawEnd,
        lane: 0,
        continuesBefore: rawStart < 0,
        continuesAfter: rawEnd > 7,
      ),
    );
  }

  segments.sort((MonthSegment a, MonthSegment b) {
    final int byStart = a.startCol.compareTo(b.startCol);
    if (byStart != 0) return byStart;
    final int bySpan = b.span.compareTo(a.span);
    if (bySpan != 0) return bySpan;
    return a.instance.startUtc.compareTo(b.instance.startUtc);
  });

  final List<int> laneEnds = <int>[];
  final List<MonthSegment> placed = <MonthSegment>[];
  for (final MonthSegment segment in segments) {
    int lane = 0;
    while (lane < laneEnds.length && laneEnds[lane] > segment.startCol) {
      lane++;
    }
    if (lane == laneEnds.length) {
      laneEnds.add(segment.endCol);
    } else {
      laneEnds[lane] = segment.endCol;
    }
    placed.add(
      MonthSegment(
        instance: segment.instance,
        startCol: segment.startCol,
        endCol: segment.endCol,
        lane: lane,
        continuesBefore: segment.continuesBefore,
        continuesAfter: segment.continuesAfter,
      ),
    );
  }

  final List<int> overflow = List<int>.filled(7, 0);
  final List<MonthSegment> visible = <MonthSegment>[];
  for (final MonthSegment segment in placed) {
    if (segment.lane < maxLanes) {
      visible.add(segment);
      continue;
    }
    for (int col = segment.startCol; col < segment.endCol; col++) {
      overflow[col]++;
    }
  }

  final int lanesUsed = laneEnds.length < maxLanes ? laneEnds.length : maxLanes;
  visible.sort((MonthSegment a, MonthSegment b) {
    final int byLane = a.lane.compareTo(b.lane);
    if (byLane != 0) return byLane;
    return a.startCol.compareTo(b.startCol);
  });
  assert(visible.every((MonthSegment segment) => segment.lane < lanesUsed));
  return MonthWeekLayout(
    visible: List<MonthSegment>.unmodifiable(visible),
    overflow: List<int>.unmodifiable(overflow),
  );
}
