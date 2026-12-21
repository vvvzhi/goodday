import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/sync/sync_status.dart';
import '../../core/time/time_formatter.dart';
import '../auth/login_page.dart';

/// 顶部同步状态条：offline / syncing / synced / error，未登录时显示本地模式。
class SyncStatusBar extends ConsumerWidget {
  const SyncStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool enabled = ref.watch(syncEnabledProvider);

    if (!enabled) {
      return _Bar(
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
        icon: Icons.cloud_off_outlined,
        text: '本地模式 · 未登录，数据只保存在这台设备',
      );
    }

    final AsyncValue<SyncStatus> async = ref.watch(syncStatusProvider);
    // 首个事件到来之前不能误报“离线”：那只是状态流还在加载。
    final SyncStatus status = async.value ?? const SyncStatusSyncing();
    switch (status) {
      case SyncStatusOffline():
        return _Bar(
          background: scheme.tertiaryContainer,
          foreground: scheme.onTertiaryContainer,
          icon: Icons.wifi_off_outlined,
          text: '离线 · 修改会在网络恢复后同步',
        );
      case SyncStatusSyncing():
        return _Bar(
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
          icon: Icons.sync,
          text: '同步中…',
        );
      case SyncStatusSynced(:final int at):
        final TimeFormatter formatter = ref.watch(timeFormatterProvider);
        return _Bar(
          background: scheme.surfaceContainerHighest,
          foreground: scheme.onSurfaceVariant,
          icon: Icons.cloud_done_outlined,
          text: '已同步 ${formatter.formatTime(at)}',
        );
      case SyncStatusError(
        :final String message,
        :final int? retryAt,
        :final bool requiresReauth,
      ):
        final TimeFormatter formatter = ref.watch(timeFormatterProvider);
        return _Bar(
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
          icon: Icons.sync_problem_outlined,
          text: requiresReauth
              ? '$message · 这台设备可能已被移除'
              : retryAt == null
              ? message
              : '$message · ${formatter.formatTime(retryAt)} 重试',
          action: requiresReauth
              ? TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onErrorContainer,
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(48, 24),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => LoginPage.show(context),
                  child: const Text('重新登录'),
                )
              : TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onErrorContainer,
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(48, 24),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => ref.read(syncEngineProvider).syncNow(),
                  child: const Text('立即重试'),
                ),
        );
    }
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.text,
    this.action,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      height: 30,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: foreground),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
