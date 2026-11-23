import 'package:flutter/material.dart';

import '../state/view_state.dart';

IconData viewModeIcon(CalendarViewMode mode) {
  switch (mode) {
    case CalendarViewMode.month:
      return Icons.calendar_month_outlined;
    case CalendarViewMode.week:
      return Icons.view_week_outlined;
    case CalendarViewMode.day:
      return Icons.view_day_outlined;
    case CalendarViewMode.agenda:
      return Icons.view_agenda_outlined;
  }
}
