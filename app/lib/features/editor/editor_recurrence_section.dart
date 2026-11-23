import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../state/view_state.dart';
import 'event_draft.dart';
import 'event_editor_controller.dart';
import 'recurrence_spec.dart';

/// 可视化重复规则：每天/每周/每月/每年 + 结束条件。
class EditorRecurrenceSection extends ConsumerWidget {
  const EditorRecurrenceSection({super.key, required this.draft});

  final EventDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    final String timeZone = ref.watch(appTimeZoneProvider);
    final RecurrenceSpec spec = RecurrenceSpec.parse(
      draft.rrule,
      timeZone: timeZone,
    );
    final EventEditorController controller = ref.read(
      eventEditorControllerProvider.notifier,
    );

    final _EndMode mode = spec.count != null
        ? _EndMode.count
        : spec.untilDate != null
        ? _EndMode.date
        : _EndMode.never;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputDecorator(
          decoration: const InputDecoration(
            labelText: '重复',
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<RecurrenceFrequency>(
              isExpanded: true,
              isDense: true,
              value: spec.frequency,
              items: <DropdownMenuItem<RecurrenceFrequency>>[
                for (final RecurrenceFrequency frequency
                    in RecurrenceFrequency.values)
                  DropdownMenuItem<RecurrenceFrequency>(
                    value: frequency,
                    child: Text(frequency.label),
                  ),
              ],
              onChanged: (RecurrenceFrequency? value) {
                if (value == null) return;
                if (value == RecurrenceFrequency.none) {
                  controller.setRecurrence(const RecurrenceSpec());
                  return;
                }
                controller.setRecurrence(spec.copyWith(frequency: value));
              },
            ),
          ),
        ),
        if (spec.isRecurring) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final _EndMode item in _EndMode.values)
                ChoiceChip(
                  label: Text(item.label),
                  selected: mode == item,
                  onSelected: (_) => controller.setRecurrence(
                    _withEndMode(spec, item, draft, dates),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (mode == _EndMode.date && spec.untilDate != null)
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined, size: 18),
              label: Text(
                '结束于 ${formatter.formatDate(dates.startOfDayUtc(spec.untilDate!))}',
              ),
              onPressed: () async {
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime(
                    spec.untilDate!.year,
                    spec.untilDate!.month,
                    spec.untilDate!.day,
                  ),
                  firstDate: DateTime(
                    draft.start.year,
                    draft.start.month,
                    draft.start.day,
                  ),
                  lastDate: DateTime(2100),
                );
                if (picked == null || !context.mounted) return;
                controller.setRecurrence(
                  spec.copyWith(
                    untilDate: DateTime.utc(
                      picked.year,
                      picked.month,
                      picked.day,
                    ),
                    clearCount: true,
                  ),
                );
              },
            ),
          if (mode == _EndMode.count)
            Row(
              children: <Widget>[
                IconButton(
                  tooltip: '减少',
                  onPressed: (spec.count ?? 10) <= 1
                      ? null
                      : () => controller.setRecurrence(
                          spec.copyWith(
                            count: (spec.count ?? 10) - 1,
                            clearUntil: true,
                          ),
                        ),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('共 ${spec.count ?? 10} 次'),
                IconButton(
                  tooltip: '增加',
                  onPressed: (spec.count ?? 10) >= 99
                      ? null
                      : () => controller.setRecurrence(
                          spec.copyWith(
                            count: (spec.count ?? 10) + 1,
                            clearUntil: true,
                          ),
                        ),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
        ],
        const SizedBox(height: 4),
        Text(
          draft.editsOccurrence
              ? '这是重复系列的某一次：选择「仅此次」保存时规则不变。'
              : '重复规则只在本地展开，不会在服务端生成多条记录。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  RecurrenceSpec _withEndMode(
    RecurrenceSpec spec,
    _EndMode mode,
    EventDraft draft,
    CivilDates dates,
  ) {
    switch (mode) {
      case _EndMode.never:
        return spec.copyWith(clearUntil: true, clearCount: true);
      case _EndMode.date:
        return spec.copyWith(
          untilDate: spec.untilDate ?? dates.addDays(draft.start, 30),
          clearCount: true,
        );
      case _EndMode.count:
        return spec.copyWith(count: spec.count ?? 10, clearUntil: true);
    }
  }
}

enum _EndMode {
  never('永不结束'),
  date('指定日期'),
  count('指定次数');

  const _EndMode(this.label);

  final String label;
}
