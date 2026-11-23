import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/view_state.dart';
import 'view_mode_ui.dart';

/// 手机端底部导航：四种视图。
class BottomNavBar extends ConsumerWidget {
  const BottomNavBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    return NavigationBar(
      selectedIndex: view.mode.index,
      height: 64,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      onDestinationSelected: (int index) => ref
          .read(calendarViewControllerProvider.notifier)
          .setMode(CalendarViewMode.values[index]),
      destinations: <NavigationDestination>[
        for (final CalendarViewMode mode in CalendarViewMode.values)
          NavigationDestination(
            icon: Icon(viewModeIcon(mode)),
            selectedIcon: Icon(viewModeIcon(mode)),
            label: mode.label,
          ),
      ],
    );
  }
}
