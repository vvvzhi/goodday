import 'package:flutter/material.dart';

import '../../core/time/time_formatter.dart';
import '../common/calendar_color.dart';
import 'timeline_layout.dart';

/// 时间轴上的一张事件卡片。
class TimelineEventCard extends StatelessWidget {
  const TimelineEventCard({
    super.key,
    required this.block,
    required this.color,
    required this.formatter,
    required this.onTap,
  });

  final TimelineBlock block;
  final Color color;
  final TimeFormatter formatter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool roomy = block.height >= 38;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          decoration: BoxDecoration(
            color: eventFill(color, theme.brightness),
            borderRadius: BorderRadius.circular(6),
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: roomy ? 3 : 1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                block.instance.title,
                maxLines: roomy ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (roomy)
                Text(
                  formatter.formatTimeRange(block.startUtc, block.endUtc),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
