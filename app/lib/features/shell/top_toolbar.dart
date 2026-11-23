import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../settings/reminder_diagnostics_sheet.dart';
import '../settings/settings_page.dart';
import '../state/view_state.dart';
import 'calendar_filter_dialog.dart';
import 'view_mode_ui.dart';

/// 顶部工具栏：上一个/今天/下一个、标题、视图切换、搜索、筛选。
class TopToolbar extends ConsumerStatefulWidget {
  const TopToolbar({super.key, required this.compact});

  final bool compact;

  @override
  ConsumerState<TopToolbar> createState() => _TopToolbarState();
}

class _TopToolbarState extends ConsumerState<TopToolbar> {
  late final TextEditingController _search = TextEditingController(
    text: ref.read(searchQueryProvider),
  );
  final FocusNode _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _search.addListener(() {
      ref.read(searchQueryProvider.notifier).update(_search.text);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final bool searchOpen = ref.watch(searchOpenProvider);
    final CalendarViewController navigation = ref.read(
      calendarViewControllerProvider.notifier,
    );

    ref.listen<bool>(searchOpenProvider, (bool? previous, bool next) {
      if (!next) _search.clear();
    });

    return Column(
      children: <Widget>[
        SizedBox(
          height: 54,
          child: Row(
            children: <Widget>[
              IconButton(
                tooltip: '上一个',
                onPressed: navigation.previous,
                icon: const Icon(Icons.chevron_left),
              ),
              if (!widget.compact)
                TextButton(onPressed: navigation.today, child: const Text('今天'))
              else
                IconButton(
                  tooltip: '今天',
                  onPressed: navigation.today,
                  icon: const Icon(Icons.today_outlined),
                ),
              IconButton(
                tooltip: '下一个',
                onPressed: navigation.next,
                icon: const Icon(Icons.chevron_right),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _title(view, dates, formatter),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (!widget.compact)
                SegmentedButton<CalendarViewMode>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: <ButtonSegment<CalendarViewMode>>[
                    for (final CalendarViewMode mode in CalendarViewMode.values)
                      ButtonSegment<CalendarViewMode>(
                        value: mode,
                        icon: Icon(viewModeIcon(mode), size: 16),
                        label: Text(mode.label),
                      ),
                  ],
                  selected: <CalendarViewMode>{view.mode},
                  onSelectionChanged: (Set<CalendarViewMode> selected) {
                    if (selected.isEmpty) return;
                    navigation.setMode(selected.first);
                  },
                )
              else
                PopupMenuButton<CalendarViewMode>(
                  tooltip: '切换视图',
                  icon: Icon(viewModeIcon(view.mode)),
                  onSelected: navigation.setMode,
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<CalendarViewMode>>[
                        for (final CalendarViewMode mode
                            in CalendarViewMode.values)
                          CheckedPopupMenuItem<CalendarViewMode>(
                            value: mode,
                            checked: mode == view.mode,
                            child: Text(mode.label),
                          ),
                      ],
                ),
              IconButton(
                tooltip: searchOpen ? '关闭搜索' : '搜索',
                isSelected: searchOpen,
                onPressed: _toggleSearch,
                icon: const Icon(Icons.search),
              ),
              IconButton(
                tooltip: '筛选日历',
                onPressed: () => showCalendarFilterDialog(context),
                icon: const Icon(Icons.filter_list),
              ),
              IconButton(
                tooltip: '提醒调度',
                onPressed: () => showReminderDiagnosticsSheet(context),
                icon: const Icon(Icons.notifications_active_outlined),
              ),
              IconButton(
                tooltip: '设置',
                onPressed: () => unawaited(showSettingsPage(context)),
                icon: const Icon(Icons.settings_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
        if (searchOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              controller: _search,
              focusNode: _searchFocus,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '搜索标题、备注、地点',
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空',
                        onPressed: _search.clear,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
      ],
    );
  }

  void _toggleSearch() {
    final bool willOpen = !ref.read(searchOpenProvider);
    ref.read(searchOpenProvider.notifier).toggle();
    if (willOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  String _title(
    CalendarViewState view,
    CivilDates dates,
    TimeFormatter formatter,
  ) {
    final DateTime anchor = view.anchor;
    switch (view.mode) {
      case CalendarViewMode.month:
        return formatter.formatMonth(
          dates.startOfDayUtc(dates.startOfMonth(anchor)),
        );
      case CalendarViewMode.week:
        final DateTime start = dates.startOfWeek(anchor);
        return '${formatter.formatMonthDay(dates.startOfDayUtc(start))} – '
            '${formatter.formatMonthDay(dates.startOfDayUtc(dates.addDays(start, 6)))}';
      case CalendarViewMode.day:
        return formatter.formatWeekdayDate(dates.startOfDayUtc(anchor));
      case CalendarViewMode.agenda:
        return '${formatter.formatMonthDay(dates.startOfDayUtc(anchor))} 起';
    }
  }
}
