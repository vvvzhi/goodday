import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/time/civil_dates.dart';

/// 主视图的四种模式。
enum CalendarViewMode {
  month('月'),
  week('周'),
  day('日'),
  agenda('列表');

  const CalendarViewMode(this.label);

  final String label;
}

/// 视图状态：模式 + 锚点日（只看 Y/M/D，`DateTime.utc` 承载）。
@immutable
class CalendarViewState {
  const CalendarViewState({required this.mode, required this.anchor});

  final CalendarViewMode mode;
  final DateTime anchor;

  CalendarViewState copyWith({CalendarViewMode? mode, DateTime? anchor}) =>
      CalendarViewState(mode: mode ?? this.mode, anchor: anchor ?? this.anchor);
}

/// 与 `appTimeZoneProvider` + 设置（每周起始日）绑定的“墙上日期”运算器。
final Provider<CivilDates> civilDatesProvider = Provider<CivilDates>((Ref ref) {
  return CivilDates(
    timeZone: ref.watch(appTimeZoneProvider),
    weekStart: ref.watch(appSettingsProvider).weekStart,
  );
});

/// 事件查询窗口（UTC 毫秒，半开区间）。
@immutable
class UtcRange {
  const UtcRange({required this.startUtc, required this.endUtc});

  final int startUtc;
  final int endUtc;

  @override
  bool operator ==(Object other) =>
      other is UtcRange && other.startUtc == startUtc && other.endUtc == endUtc;

  @override
  int get hashCode => Object.hash(startUtc, endUtc);
}

class CalendarViewController extends Notifier<CalendarViewState> {
  @override
  CalendarViewState build() {
    // 用 read 而不是 watch：改「每周起始日」不应该把视图重置回月视图。
    final CivilDates dates = ref.read(civilDatesProvider);
    final int now = DateTime.now().millisecondsSinceEpoch;
    return CalendarViewState(
      mode: CalendarViewMode.month,
      anchor: dates.fromUtc(now),
    );
  }

  void setMode(CalendarViewMode mode) => state = state.copyWith(mode: mode);

  void setAnchor(DateTime day) => state = state.copyWith(
    anchor: DateTime.utc(day.year, day.month, day.day),
  );

  /// 点侧边迷你月历：切到该日，并让月视图跳到那个月。
  void jumpTo(DateTime day) => setAnchor(day);

  void today() {
    final CivilDates dates = ref.read(civilDatesProvider);
    setAnchor(dates.fromUtc(DateTime.now().millisecondsSinceEpoch));
  }

  void previous() => setAnchor(_shift(state, -1));

  void next() => setAnchor(_shift(state, 1));

  DateTime _shift(CalendarViewState value, int direction) {
    final CivilDates dates = ref.read(civilDatesProvider);
    switch (value.mode) {
      case CalendarViewMode.month:
        return dates.addMonths(value.anchor, direction);
      case CalendarViewMode.week:
        return dates.addDays(value.anchor, 7 * direction);
      case CalendarViewMode.day:
        return dates.addDays(value.anchor, direction);
      case CalendarViewMode.agenda:
        return dates.addDays(value.anchor, 30 * direction);
    }
  }
}

final NotifierProvider<CalendarViewController, CalendarViewState>
calendarViewControllerProvider =
    NotifierProvider<CalendarViewController, CalendarViewState>(
      CalendarViewController.new,
    );

class SearchQueryController extends Notifier<String> {
  @override
  String build() => '';

  void update(String value) => state = value;

  void clear() => state = '';
}

final NotifierProvider<SearchQueryController, String> searchQueryProvider =
    NotifierProvider<SearchQueryController, String>(SearchQueryController.new);

/// 搜索框是否展开（Esc 关闭、桌面快捷键时要用）。
class SearchOpenController extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  void close() => state = false;

  void open() => state = true;
}

final NotifierProvider<SearchOpenController, bool> searchOpenProvider =
    NotifierProvider<SearchOpenController, bool>(SearchOpenController.new);

/// 用户手动隐藏的日历 id（只影响本机展示，不写回服务端）。
class HiddenCalendarsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void toggle(String calendarId) {
    final Set<String> next = <String>{...state};
    if (!next.remove(calendarId)) next.add(calendarId);
    state = next;
  }

  void clear() => state = const <String>{};
}

final NotifierProvider<HiddenCalendarsController, Set<String>>
hiddenCalendarsProvider =
    NotifierProvider<HiddenCalendarsController, Set<String>>(
      HiddenCalendarsController.new,
    );

/// 当前视图要查询的时间窗口。
final Provider<UtcRange> visibleRangeProvider = Provider<UtcRange>((Ref ref) {
  final CalendarViewState view = ref.watch(calendarViewControllerProvider);
  final CivilDates dates = ref.watch(civilDatesProvider);
  final DateTime anchor = view.anchor;
  switch (view.mode) {
    case CalendarViewMode.month:
      final DateTime start = dates.monthGridStart(anchor);
      return UtcRange(
        startUtc: dates.startOfDayUtc(start),
        endUtc: dates.startOfDayUtc(dates.addDays(start, 42)),
      );
    case CalendarViewMode.week:
      final DateTime start = dates.startOfWeek(anchor);
      return UtcRange(
        startUtc: dates.startOfDayUtc(start),
        endUtc: dates.startOfDayUtc(dates.addDays(start, 7)),
      );
    case CalendarViewMode.day:
      return UtcRange(
        startUtc: dates.startOfDayUtc(anchor),
        endUtc: dates.endOfDayUtc(anchor),
      );
    case CalendarViewMode.agenda:
      // 列表默认展示「锚点前一天起 120 天」，搜索只在这段窗口内过滤。
      return UtcRange(
        startUtc: dates.startOfDayUtc(dates.addDays(anchor, -1)),
        endUtc: dates.startOfDayUtc(dates.addDays(anchor, 120)),
      );
  }
});

/// 侧边迷你月历的窗口（锚点所在月的 6×7 网格）。
final Provider<UtcRange> sidebarRangeProvider = Provider<UtcRange>((Ref ref) {
  final CalendarViewState view = ref.watch(calendarViewControllerProvider);
  final CivilDates dates = ref.watch(civilDatesProvider);
  final DateTime start = dates.monthGridStart(view.anchor);
  return UtcRange(
    startUtc: dates.startOfDayUtc(start),
    endUtc: dates.startOfDayUtc(dates.addDays(start, 42)),
  );
});
