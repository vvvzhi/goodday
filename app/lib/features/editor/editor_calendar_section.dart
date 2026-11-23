import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import 'event_draft.dart';
import 'event_editor_controller.dart';

/// 日历选择；事件颜色跟随日历（契约里没有 per-event color 字段）。
class EditorCalendarSection extends ConsumerWidget {
  const EditorCalendarSection({super.key, required this.draft});

  final EventDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<Calendar>> async = ref.watch(calendarsProvider);
    final List<Calendar> calendars = async.value ?? const <Calendar>[];
    final Calendar? selected = calendars.firstWhereOrNull(
      (Calendar item) => item.id == draft.calendarId,
    );
    final Color color = calendarColor(selected?.color, theme.colorScheme);

    if (calendars.isEmpty) {
      return Text(
        async.isLoading ? '正在加载日历…' : '还没有日历，无法保存事件。',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputDecorator(
          decoration: const InputDecoration(
            labelText: '日历',
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              isDense: true,
              value: selected?.id,
              items: <DropdownMenuItem<String>>[
                for (final Calendar calendar in calendars)
                  DropdownMenuItem<String>(
                    value: calendar.id,
                    child: Row(
                      children: <Widget>[
                        _Dot(
                          color: calendarColor(
                            calendar.color,
                            theme.colorScheme,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            calendar.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (String? value) {
                if (value == null) return;
                ref
                    .read(eventEditorControllerProvider.notifier)
                    .setCalendar(value);
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            _Dot(color: color),
            const SizedBox(width: 8),
            Text(
              '颜色：${selected?.name ?? '默认'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
