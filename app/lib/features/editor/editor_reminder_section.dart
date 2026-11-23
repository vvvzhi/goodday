import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import 'event_draft.dart';
import 'event_editor_controller.dart';

/// 提醒设置（只影响本地通知，不产生服务端推送）。
class EditorReminderSection extends ConsumerWidget {
  const EditorReminderSection({super.key, required this.draft});

  static const List<int> _presets = <int>[0, 5, 10, 15, 30, 60, 120, 1440];

  final EventDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final EventEditorController controller = ref.read(
      eventEditorControllerProvider.notifier,
    );
    final Set<int> used = draft.reminders
        .map((Reminder reminder) => reminder.minutesBefore)
        .toSet();
    final List<int> available = _presets
        .where((int minutes) => !used.contains(minutes))
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text('提醒', style: theme.textTheme.titleSmall),
            const Spacer(),
            if (available.isNotEmpty)
              PopupMenuButton<int>(
                tooltip: '添加提醒',
                icon: const Icon(Icons.add_alarm),
                onSelected: controller.addReminder,
                itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
                  for (final int minutes in available)
                    PopupMenuItem<int>(
                      value: minutes,
                      child: Text(_reminderLabel(minutes)),
                    ),
                ],
              ),
          ],
        ),
        if (draft.reminders.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '未设置提醒',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final Reminder reminder in draft.reminders)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _reminderLabel(reminder.minutesBefore),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Switch(
                value: reminder.enabled,
                onChanged: (_) => controller.toggleReminder(reminder.id),
              ),
              IconButton(
                tooltip: '移除',
                visualDensity: VisualDensity.compact,
                onPressed: () => controller.removeReminder(reminder.id),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        Text(
          '提醒只在本机调度，不依赖服务端推送。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  static String _reminderLabel(int minutes) {
    if (minutes <= 0) return '准时';
    if (minutes % 1440 == 0) return '${minutes ~/ 1440} 天前';
    if (minutes % 60 == 0) return '${minutes ~/ 60} 小时前';
    return '$minutes 分钟前';
  }
}
