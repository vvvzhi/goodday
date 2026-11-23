import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/time_formatter.dart';
import '../../domain/domain.dart';
import '../common/calendar_color.dart';

/// 列表/详情面板里的一条事件。
class EventTile extends ConsumerWidget {
  const EventTile({super.key, required this.instance, this.onTap});

  final EventInstance instance;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final Calendar? calendar = ref
        .watch(calendarsProvider)
        .value
        ?.firstWhereOrNull((Calendar item) => item.id == instance.calendarId);
    final Color color = calendarColor(calendar?.color, theme.colorScheme);

    final String timeLabel;
    if (instance.isAllDay) {
      final String? start = instance.allDayStartDate;
      final String? end = instance.allDayEndDate;
      timeLabel = start != null && end != null
          ? '全天 · ${formatter.formatAllDayRange(start, end)}'
          : '全天';
    } else {
      timeLabel = formatter.formatTimeRange(instance.startUtc, instance.endUtc);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 4,
              height: 40,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    instance.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (instance.location != null &&
                      instance.location!.isNotEmpty)
                    Text(
                      instance.location!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (instance.fromOverride)
              Icon(
                Icons.edit_calendar_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}
