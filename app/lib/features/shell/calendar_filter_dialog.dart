import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import '../state/view_state.dart';

Future<void> showCalendarFilterDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => const CalendarFilterDialog(),
  );
}

/// 顶部工具栏「筛选」按钮的弹窗：勾选要显示的日历。
class CalendarFilterDialog extends ConsumerWidget {
  const CalendarFilterDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Calendar> calendars =
        ref.watch(calendarsProvider).value ?? const <Calendar>[];
    final Set<String> hidden = ref.watch(hiddenCalendarsProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: <Widget>[
          const Text('显示日历'),
          const Spacer(),
          if (hidden.isNotEmpty)
            TextButton(
              onPressed: () =>
                  ref.read(hiddenCalendarsProvider.notifier).clear(),
              child: const Text('全部显示'),
            ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: calendars.isEmpty
            ? const Text('还没有日历')
            : ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final Calendar calendar in calendars)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      secondary: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: calendarColor(calendar.color, scheme),
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(calendar.name),
                      value:
                          calendar.isVisible && !hidden.contains(calendar.id),
                      onChanged: calendar.isVisible
                          ? (_) => ref
                                .read(hiddenCalendarsProvider.notifier)
                                .toggle(calendar.id)
                          : null,
                    ),
                ],
              ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('完成'),
        ),
      ],
    );
  }
}
