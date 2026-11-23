import 'package:flutter/material.dart';

import 'event_editor_panel.dart';

/// 手机端的编辑器容器（由 `showModalBottomSheet` 打开）。
class EventEditorSheet extends StatelessWidget {
  const EventEditorSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double available = media.size.height - media.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: available * 0.9,
        child: EventEditorPanel(
          embedded: false,
          onClose: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }
}
