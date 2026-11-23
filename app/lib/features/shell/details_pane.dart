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
import '../editor/event_editor_controller.dart';
import '../editor/event_editor_panel.dart';
import '../state/event_queries.dart';
import '../state/view_state.dart';

/// 桌面三栏的右侧：空闲时显示当天概览，编辑时显示表单。
class DetailsPane extends ConsumerWidget {
  const DetailsPane({super.key, required this.onCreate});

  final void Function(DateTime day) onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool editing = ref.watch(eventEditorControllerProvider) != null;
    if (editing) {
      return EventEditorPanel(
        onClose: () => ref.read(eventEditorControllerProvider.notifier).close(),
      );
    }
    return _DayOverview(onCreate: onCreate);
  }
}

class _DayOverview extends ConsumerWidget {
  const _DayOverview({required this.onCreate});

  final void Function(DateTime day) onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final CalendarViewState view = ref.watch(calendarViewControllerProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final AsyncValue<List<EventInstance>> async = ref.watch(
      dayInstancesProvider(view.anchor),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  formatter.formatWeekdayDate(dates.startOfDayUtc(view.anchor)),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: '在这一天新建事件',
                onPressed: () => onCreate(view.anchor),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: async.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingSkeleton(rows: 4, compact: true),
            error: (Object error, StackTrace stack) => ErrorRetry(
              message: '$error',
              compact: true,
              onRetry: () => ref.invalidate(instancesProvider),
            ),
            data: (List<EventInstance> instances) {
              if (instances.isEmpty) {
                return EmptyState(
                  compact: true,
                  icon: Icons.event_note_outlined,
                  title: '这一天没有安排',
                  message: '点击右上角 + 或直接在日历格子里新建事件。',
                );
              }
              final List<EventInstance> sorted =
                  List<EventInstance>.of(instances)
                    ..sort((EventInstance a, EventInstance b) {
                      if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
                      return a.startUtc.compareTo(b.startUtc);
                    });
              return ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: <Widget>[
                  for (final EventInstance instance in sorted)
                    EventTile(
                      instance: instance,
                      onTap: () async {
                        await ref
                            .read(eventEditorControllerProvider.notifier)
                            .openInstance(instance);
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
