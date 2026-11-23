import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/civil_dates.dart';
import '../../core/time/time_formatter.dart';
import '../state/view_state.dart';
import 'event_draft.dart';
import 'event_editor_controller.dart';

/// 编辑器里的时间/全天设置。
class EditorTimeSection extends ConsumerWidget {
  const EditorTimeSection({super.key, required this.draft});

  final EventDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final CivilDates dates = ref.watch(civilDatesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.isAllDay,
          onChanged: (bool value) =>
              ref.read(eventEditorControllerProvider.notifier).setAllDay(value),
          title: const Text('全天'),
          dense: true,
        ),
        const SizedBox(height: 4),
        if (draft.isAllDay) ...<Widget>[
          _DateRow(
            label: '开始日期',
            value: draft.allDayStart,
            formatter: formatter,
            dates: dates,
            onPick: (DateTime value) => ref
                .read(eventEditorControllerProvider.notifier)
                .setStart(value),
          ),
          const SizedBox(height: 8),
          _DateRow(
            label: '结束日期',
            // 存储是右开区间，展示时取最后一天。
            value: dates.addDays(draft.allDayEnd, -1),
            formatter: formatter,
            dates: dates,
            onPick: (DateTime value) =>
                ref.read(eventEditorControllerProvider.notifier).setEnd(value),
          ),
        ] else ...<Widget>[
          _TimedRow(
            label: '开始',
            value: draft.start,
            formatter: formatter,
            dates: dates,
            onPickDate: (DateTime value) => ref
                .read(eventEditorControllerProvider.notifier)
                .setStart(value),
            onPickTime: (DateTime value) => ref
                .read(eventEditorControllerProvider.notifier)
                .setStart(value),
          ),
          const SizedBox(height: 8),
          _TimedRow(
            label: '结束',
            value: draft.end,
            formatter: formatter,
            dates: dates,
            onPickDate: (DateTime value) =>
                ref.read(eventEditorControllerProvider.notifier).setEnd(value),
            onPickTime: (DateTime value) =>
                ref.read(eventEditorControllerProvider.notifier).setEnd(value),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          draft.isAllDay
              ? '全天事件按自然日计，结束日期包含当天。'
              : '时区：${ref.watch(appTimeZoneProvider)}',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.value,
    required this.formatter,
    required this.dates,
    required this.onPick,
  });

  final String label;
  final DateTime value;
  final TimeFormatter formatter;
  final CivilDates dates;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    return _LabeledRow(
      label: label,
      child: Expanded(
        child: OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(
            formatter.formatDate(dates.startOfDayUtc(value)),
            overflow: TextOverflow.ellipsis,
          ),
          onPressed: () async {
            final DateTime? picked = await showDatePicker(
              context: context,
              initialDate: DateTime(value.year, value.month, value.day),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked == null || !context.mounted) return;
            onPick(
              DateTime.utc(picked.year, picked.month, picked.day, value.hour),
            );
          },
        ),
      ),
    );
  }
}

class _TimedRow extends StatelessWidget {
  const _TimedRow({
    required this.label,
    required this.value,
    required this.formatter,
    required this.dates,
    required this.onPickDate,
    required this.onPickTime,
  });

  final String label;
  final DateTime value;
  final TimeFormatter formatter;
  final CivilDates dates;
  final ValueChanged<DateTime> onPickDate;
  final ValueChanged<DateTime> onPickTime;

  @override
  Widget build(BuildContext context) {
    return _LabeledRow(
      label: label,
      child: Expanded(
        child: Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime(value.year, value.month, value.day),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked == null || !context.mounted) return;
                  onPickDate(
                    DateTime.utc(
                      picked.year,
                      picked.month,
                      picked.day,
                      value.hour,
                      value.minute,
                    ),
                  );
                },
                child: Text(
                  formatter.formatDate(dates.startOfDayUtc(value)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 92,
              child: OutlinedButton(
                onPressed: () async {
                  final TimeOfDay? picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: value.hour,
                      minute: value.minute,
                    ),
                  );
                  if (picked == null || !context.mounted) return;
                  onPickTime(
                    DateTime.utc(
                      value.year,
                      value.month,
                      value.day,
                      picked.hour,
                      picked.minute,
                    ),
                  );
                },
                child: Text(formatter.formatTime(dates.wallTimeToUtc(value))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabeledRow extends StatelessWidget {
  const _LabeledRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 58,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        child,
      ],
    );
  }
}
