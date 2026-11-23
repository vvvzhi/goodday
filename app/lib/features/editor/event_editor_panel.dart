import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'editor_calendar_section.dart';
import 'editor_dialogs.dart';
import 'editor_recurrence_section.dart';
import 'editor_reminder_section.dart';
import 'editor_time_section.dart';
import 'event_draft.dart';
import 'event_editor_controller.dart';

/// 新建/编辑面板：桌面端内嵌在右栏，手机端放在底部弹层里。
class EventEditorPanel extends ConsumerStatefulWidget {
  const EventEditorPanel({
    super.key,
    required this.onClose,
    this.embedded = true,
  });

  final VoidCallback onClose;
  final bool embedded;

  @override
  ConsumerState<EventEditorPanel> createState() => _EventEditorPanelState();
}

class _EventEditorPanelState extends ConsumerState<EventEditorPanel> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _location;
  String? _error;
  bool _busy = false;

  EventEditorController get _controller =>
      ref.read(eventEditorControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    final EventDraft draft = ref.read(eventEditorControllerProvider)!;
    _title = TextEditingController(text: draft.title);
    _description = TextEditingController(text: draft.description);
    _location = TextEditingController(text: draft.location);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EventDraft? draft = ref.watch(eventEditorControllerProvider);
    if (draft == null) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  draft.isNew ? '新建事件' : '编辑事件',
                  style: theme.textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (draft.editsOccurrence)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('重复'),
                  ),
                ),
              if (!draft.isNew)
                IconButton(
                  tooltip: '删除',
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                ),
              IconButton(
                tooltip: '关闭',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              widget.embedded ? 16 : 12,
              12,
              widget.embedded ? 16 : 12,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  controller: _title,
                  autofocus: draft.isNew && widget.embedded,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '标题',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                EditorTimeSection(draft: draft),
                const Divider(height: 24),
                EditorCalendarSection(draft: draft),
                const Divider(height: 24),
                EditorRecurrenceSection(draft: draft),
                const Divider(height: 24),
                EditorReminderSection(draft: draft),
                const Divider(height: 24),
                TextField(
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: '地点',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: '备注',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              if (!widget.embedded)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : widget.onClose,
                    child: const Text('取消'),
                  ),
                ),
              if (!widget.embedded) const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? '保存中…' : '保存'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final EventDraft? draft = ref.read(eventEditorControllerProvider);
    if (draft == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    EditScope scope = EditScope.all;
    if (draft.editsOccurrence) {
      final EditScope? chosen = await askSaveScope(context);
      if (chosen == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      scope = chosen;
    }
    final String? error = await _controller.save(
      scope: scope,
      title: _title.text,
      description: _description.text,
      location: _location.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      widget.onClose();
    } else {
      setState(() => _error = error);
    }
  }

  Future<void> _delete() async {
    final EventDraft? draft = ref.read(eventEditorControllerProvider);
    if (draft == null) return;
    setState(() => _error = null);
    final bool repeating =
        draft.master?.isRecurring == true && draft.instance != null;
    EditScope? scope;
    if (repeating) {
      scope = await askDeleteScope(context);
    } else {
      final bool confirmed = await confirmDeleteSingle(
        context,
        title: draft.title.trim().isEmpty ? '未命名事件' : draft.title.trim(),
      );
      if (confirmed) scope = EditScope.all;
    }
    if (scope == null) return;
    setState(() => _busy = true);
    final String? error = await _controller.delete(scope: scope);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      widget.onClose();
    } else {
      setState(() => _error = error);
    }
  }
}
