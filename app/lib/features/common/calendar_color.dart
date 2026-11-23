import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '../../domain/domain.dart';

/// 解析服务端下发的 `#RRGGBB` / `#AARRGGBB`，无法解析时回退主题色。
Color calendarColor(String? value, ColorScheme scheme) {
  if (value == null) return scheme.primary;
  final String hex = value.trim().replaceFirst('#', '');
  if (hex.length != 6 && hex.length != 8) return scheme.primary;
  final int? parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return scheme.primary;
  return Color(hex.length == 6 ? 0xFF000000 | parsed : parsed);
}

/// 事件所属日历的颜色（没有日历信息时用主题色）。
Color eventColor(
  EventInstance instance,
  List<Calendar>? calendars,
  ColorScheme scheme,
) {
  final Calendar? calendar = calendars?.firstWhereOrNull(
    (Calendar item) => item.id == instance.calendarId,
  );
  return calendarColor(calendar?.color, scheme);
}

/// 事件底色：同色系浅色块，保证深浅色主题下文字都可读。
Color eventFill(Color color, Brightness brightness) {
  final double alpha = brightness == Brightness.dark ? 0.32 : 0.16;
  return color.withValues(alpha: alpha);
}
