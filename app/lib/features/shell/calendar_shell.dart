import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/time/civil_dates.dart';
import '../../domain/domain.dart';
import '../agenda/agenda_view.dart';
import '../editor/event_editor_controller.dart';
import '../editor/event_editor_sheet.dart';
import '../month/month_view.dart';
import '../state/desktop_intents.dart';
import '../state/view_state.dart';
import '../timeline/timeline_views.dart';
import 'bottom_nav.dart';
import 'details_pane.dart';
import 'sidebar_panel.dart';
import 'sync_status_bar.dart';
import 'top_toolbar.dart';

/// 应用外壳：
/// * 宽度 > 900 → 侧边日历 + 主视图 + 详情/编辑三栏；
/// * 否则 → 单栏 + 底部导航 + 编辑器底部弹层；
/// * 桌面快捷键 N / T / ← / → / Esc；Android 返回键逐级关闭面板。
class CalendarShell extends ConsumerStatefulWidget {
  const CalendarShell({super.key});

  @override
  ConsumerState<CalendarShell> createState() => _CalendarShellState();
}

class _CalendarShellState extends ConsumerState<CalendarShell> {
  final FocusNode _shortcutFocus = FocusNode(debugLabel: 'calendar-shortcuts');

  EventEditorController get _editor =>
      ref.read(eventEditorControllerProvider.notifier);

  @override
  void dispose() {
    _shortcutFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool editing = ref.watch(eventEditorControllerProvider) != null;
    final bool searchOpen = ref.watch(searchOpenProvider);

    ref.listen<DesktopIntent?>(desktopIntentProvider, (
      DesktopIntent? previous,
      DesktopIntent? next,
    ) {
      if (next == null) return;
      // 弹层/设置页在前台时不抢焦点（避免编辑器被压在下面打开）。
      if (ModalRoute.of(context)?.isCurrent != true) return;
      switch (next.kind) {
        case DesktopIntentKind.today:
          ref.read(calendarViewControllerProvider.notifier).today();
        case DesktopIntentKind.quickAdd:
          unawaited(_quickAddFromDesktop());
      }
    });

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth > 900;
        return PopScope(
          canPop: !editing && !searchOpen,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop) return;
            if (editing) {
              _editor.close();
            } else if (searchOpen) {
              _closeSearch();
            }
          },
          child: Focus(
            focusNode: _shortcutFocus,
            autofocus: true,
            onKeyEvent: _onKey,
            child: Scaffold(
              body: SafeArea(
                child: Column(
                  children: <Widget>[
                    const SyncStatusBar(),
                    TopToolbar(compact: !wide),
                    const Divider(height: 1),
                    Expanded(child: wide ? _buildDesktop() : _buildMainView()),
                  ],
                ),
              ),
              floatingActionButton: wide
                  ? null
                  : FloatingActionButton(
                      tooltip: '新建事件',
                      onPressed: () => _createAt(
                        ref.read(calendarViewControllerProvider).anchor,
                        9,
                      ),
                      child: const Icon(Icons.add),
                    ),
              bottomNavigationBar: wide ? null : const BottomNavBar(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktop() {
    return Row(
      children: <Widget>[
        const SizedBox(width: 236, child: SidebarPanel()),
        const VerticalDivider(width: 1),
        Expanded(child: _buildMainView()),
        const VerticalDivider(width: 1),
        SizedBox(
          width: 320,
          child: DetailsPane(onCreate: (DateTime day) => _createAt(day, 9)),
        ),
      ],
    );
  }

  Widget _buildMainView() {
    final CalendarViewMode mode = ref.watch(
      calendarViewControllerProvider.select(
        (CalendarViewState state) => state.mode,
      ),
    );
    switch (mode) {
      case CalendarViewMode.month:
        return MonthView(
          onCreate: (DateTime day) => _createAt(day, 9),
          onOpen: _openInstance,
        );
      case CalendarViewMode.week:
        return WeekView(
          onCreate: _createAt,
          onOpen: _openInstance,
          onSelectDay: _selectDay,
        );
      case CalendarViewMode.day:
        return DayView(onCreate: _createAt, onOpen: _openInstance);
      case CalendarViewMode.agenda:
        return AgendaView(
          onCreate: (DateTime day) => _createAt(day, 9),
          onOpen: _openInstance,
        );
    }
  }

  void _selectDay(DateTime day) {
    final CalendarViewController controller = ref.read(
      calendarViewControllerProvider.notifier,
    );
    controller.setAnchor(day);
    controller.setMode(CalendarViewMode.day);
  }

  Future<void> _createAt(DateTime day, int hour, {int minute = 0}) async {
    await _editor.openNew(day: day, hour: hour, minute: minute);
    if (!mounted) return;
    if (!_isWide) await _openEditorSheet();
  }

  /// 托盘 / `Ctrl+Alt+N`：以「现在」为开始时间打开新建面板。
  Future<void> _quickAddFromDesktop() async {
    final CivilDates dates = ref.read(civilDatesProvider);
    final DateTime now = dates.civilFromUtc(
      DateTime.now().millisecondsSinceEpoch,
    );
    await _createAt(now, now.hour, minute: now.minute);
  }

  Future<void> _openInstance(EventInstance instance) async {
    await _editor.openInstance(instance);
    if (!mounted) return;
    if (ref.read(eventEditorControllerProvider) == null) return;
    if (!_isWide) await _openEditorSheet();
  }

  bool get _isWide => MediaQuery.sizeOf(context).width > 900;

  Future<void> _openEditorSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => const EventEditorSheet(),
    );
    if (!mounted) return;
    if (ref.read(eventEditorControllerProvider) != null) {
      _editor.close();
    }
    _shortcutFocus.requestFocus();
  }

  void _closeSearch() {
    ref.read(searchOpenProvider.notifier).close();
    ref.read(searchQueryProvider.notifier).clear();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // 弹窗/底部弹层打开时，快捷键不生效。
    if (ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }
    if (_isTextEditing()) return KeyEventResult.ignored;

    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyN) {
      final DateTime anchor = ref.read(calendarViewControllerProvider).anchor;
      _createAt(anchor, 9);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyT) {
      ref.read(calendarViewControllerProvider.notifier).today();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (ref.read(eventEditorControllerProvider) != null) {
        _editor.close();
      } else if (ref.read(searchOpenProvider)) {
        _closeSearch();
      } else {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      if (ref.read(eventEditorControllerProvider) != null) {
        return KeyEventResult.ignored;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        ref.read(calendarViewControllerProvider.notifier).previous();
      } else {
        ref.read(calendarViewControllerProvider.notifier).next();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _isTextEditing() {
    final BuildContext? focusContext =
        FocusManager.instance.primaryFocus?.context;
    return focusContext != null && focusContext.widget is EditableText;
  }
}
