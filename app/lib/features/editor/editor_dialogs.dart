import 'package:flutter/material.dart';

import 'event_draft.dart';

/// 普通事件删除的二次确认。
Future<bool> confirmDeleteSingle(
  BuildContext context, {
  required String title,
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: const Text('删除事件？'),
      content: Text('「$title」将从所有视图中移除。'),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// 重复事件删除：取消 / 仅此次 / 全部。
Future<EditScope?> askDeleteScope(BuildContext context) {
  return _scopeDialog(
    context,
    title: '删除重复事件',
    message: '这是一次重复事件，要删除哪一部分？',
    confirmColor: Theme.of(context).colorScheme.error,
  );
}

/// 重复事件保存：取消 / 仅此次 / 全部。
Future<EditScope?> askSaveScope(BuildContext context) {
  return _scopeDialog(context, title: '保存修改', message: '这是一次重复事件，修改应用到：');
}

Future<EditScope?> _scopeDialog(
  BuildContext context, {
  required String title,
  required String message,
  Color? confirmColor,
}) {
  return showDialog<EditScope>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(EditScope.thisOnly),
          child: const Text('仅此次'),
        ),
        FilledButton(
          style: confirmColor == null
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: confirmColor,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
          onPressed: () => Navigator.of(context).pop(EditScope.all),
          child: const Text('全部'),
        ),
      ],
    ),
  );
}
