import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';
import '../state/view_state.dart';
import 'mini_month.dart';

/// 桌面三栏的左侧：迷你月历 + 日历筛选。
class SidebarPanel extends ConsumerWidget {
  const SidebarPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<Calendar>> async = ref.watch(calendarsProvider);
    final List<Calendar> calendars = async.value ?? const <Calendar>[];
    final Set<String> hidden = ref.watch(hiddenCalendarsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: MiniMonth(),
        ),
        const Divider(height: 20),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
          child: Row(
            children: <Widget>[
              Text('日历', style: theme.textTheme.titleSmall),
              const Spacer(),
              if (hidden.isNotEmpty)
                TextButton(
                  onPressed: () =>
                      ref.read(hiddenCalendarsProvider.notifier).clear(),
                  child: const Text('全部显示'),
                ),
            ],
          ),
        ),
        Expanded(
          child: calendars.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    async.isLoading ? '正在加载日历…' : '还没有日历',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 8),
                  children: <Widget>[
                    for (final Calendar calendar in calendars)
                      CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: const EdgeInsets.only(
                          left: 12,
                          right: 4,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        secondary: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: calendarColor(
                              calendar.color,
                              theme.colorScheme,
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(
                          calendar.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '筛选只影响本机展示，不会改动服务端数据。',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
