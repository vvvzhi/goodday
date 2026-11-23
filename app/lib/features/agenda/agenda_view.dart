import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/empty_state.dart';
import '../common/error_retry.dart';
import '../common/event_tile.dart';
import '../common/loading_skeleton.dart';
import '../state/event_queries.dart';
import '../state/view_state.dart';

/// 列表视图：按日期分组，标题/备注/地点参与搜索。
class AgendaView extends ConsumerWidget {
  const AgendaView({super.key, required this.onCreate, required this.onOpen});

  final void Function(DateTime day) onCreate;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<EventInstance>> async = ref.watch(
      visibleInstancesProvider,
    );
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final String query = ref.watch(searchQueryProvider).trim();
    final DateTime today = dates.fromUtc(DateTime.now().millisecondsSinceEpoch);

    return async.when(
      skipLoadingOnReload: true,
      loading: () => const LoadingSkeleton(rows: 7, compact: true),
      error: (Object error, StackTrace stack) => ErrorRetry(
        message: '$error',
        onRetry: () => ref.invalidate(instancesProvider),
      ),
      data: (List<EventInstance> instances) {
        final List<InstanceDayGroup> groups = groupByDay(instances, dates);
        if (groups.isEmpty) {
          return EmptyState(
            icon: query.isEmpty ? Icons.event_available : Icons.search_off,
            title: query.isEmpty ? '这段时间没有安排' : '没有找到「$query」',
            message: query.isEmpty ? '点击空白时间或右下角的 + 新建事件。' : '换个关键词，或检查日历筛选。',
            actionLabel: '新建事件',
            onAction: () =>
                onCreate(dates.fromUtc(DateTime.now().millisecondsSinceEpoch)),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: groups.length,
          itemBuilder: (BuildContext context, int index) {
            final InstanceDayGroup group = groups[index];
            return _DaySection(
              group: group,
              isToday: dates.isSameDay(group.day, today),
              formatter: formatter,
              dates: dates,
              onOpen: onOpen,
            );
          },
        );
      },
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.group,
    required this.isToday,
    required this.formatter,
    required this.dates,
    required this.onOpen,
  });

  final InstanceDayGroup group;
  final bool isToday;
  final TimeFormatter formatter;
  final CivilDates dates;
  final void Function(EventInstance instance) onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Row(
            children: <Widget>[
              Text(
                formatter.formatWeekdayDate(dates.startOfDayUtc(group.day)),
                style: theme.textTheme.titleSmall,
              ),
              if (isToday) ...<Widget>[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '今天',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '${group.instances.length} 项',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        for (final EventInstance instance in group.instances)
          EventTile(instance: instance, onTap: () => onOpen(instance)),
        const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}
