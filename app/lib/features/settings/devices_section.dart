import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/account_gateway.dart';
import '../../../core/auth/devices_controller.dart';
import '../../../core/providers.dart';
import '../../../core/time/time_formatter.dart';

/// 设置页「设备」区：列当前账号已登录的设备，可踢掉其它设备。
///
/// 契约 `GET /v1/devices` 最多返回 3 台，`DELETE /v1/devices/{id}` 会清掉
/// 该设备的 refreshToken 哈希（服务端行保留为墓碑，之前会话无法再刷新）。
///
/// 交互约束：
/// * 本机不能踢自己（踢了会立刻掉线且没法再刷新），按钮禁用并标「这台设备」；
/// * 踢之前必须二次确认，被踢的设备下次刷新令牌时会收到 `token_invalid`。
class DevicesSection extends ConsumerStatefulWidget {
  const DevicesSection({super.key});

  @override
  ConsumerState<DevicesSection> createState() => _DevicesSectionState();
}

class _DevicesSectionState extends ConsumerState<DevicesSection> {
  @override
  void initState() {
    super.initState();
    // 首帧后拉一次，避免在 build 里触发状态写入。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(devicesProvider.notifier).refresh();
    });
  }

  Future<void> _revoke(DeviceSummary device) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('移除设备'),
        content: Text(
          '「${device.name}」会立刻失去同步能力，下次刷新登录态时会收到'
          '「登录已过期」，需要重新登录。\n\n服务器上的日程数据不受影响。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final bool ok = await ref.read(devicesProvider.notifier).revoke(device.id);
    if (!mounted) return;
    final String? error = ref.read(devicesProvider).error;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(ok ? '已移除「${device.name}」' : (error ?? '移除失败'))),
      );
  }

  Future<void> _editProfile(AccountProfile profile) async {
    final String? saved = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _DisplayNameDialog(initial: profile.displayName ?? ''),
    );

    if (saved == null || !mounted) return;
    if (saved == (profile.displayName ?? '')) return;

    final bool ok = await ref
        .read(devicesProvider.notifier)
        .updateDisplayName(saved.isEmpty ? null : saved);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(ref.read(devicesProvider).error ?? '保存失败')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final DevicesState state = ref.watch(devicesProvider);
    final AuthSessionLike? self = _selfOf(ref);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text('已登录的设备', style: theme.textTheme.titleSmall),
            const Spacer(),
            if (state.loading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              IconButton(
                tooltip: '刷新设备列表',
                visualDensity: VisualDensity.compact,
                onPressed: () => ref.read(devicesProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh, size: 18),
              ),
          ],
        ),
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              state.error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        if (state.devices.isEmpty && !state.loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('还没有拿到设备列表', style: theme.textTheme.bodySmall),
          ),
        for (final DeviceSummary device in state.devices)
          _DeviceTile(
            device: device,
            isSelf: self != null && self.deviceId == device.id,
            formatter: formatter,
            onRevoke: state.loading ? null : () => _revoke(device),
          ),
        const SizedBox(height: 8),
        Text(
          '同一账号最多同时登录 3 台设备。超出时会自动替换同平台最久未使用的设备。',
          style: theme.textTheme.bodySmall,
        ),
        if (state.profile != null) ...<Widget>[
          const Divider(height: 24),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('账号资料', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      state.profile!.email,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: state.loading
                    ? null
                    : () => _editProfile(state.profile!),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('改显示名称'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// 只需读当前设备 id；单独抽出来避免 widget 里到处 `ref.read`。
  AuthSessionLike? _selfOf(WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    return session == null
        ? null
        : AuthSessionLike(userId: session.userId, deviceId: session.deviceId);
  }
}

/// 只保留 UI 需要的两个 id，避免在 widget 层依赖完整 `AuthSession`。
class AuthSessionLike {
  const AuthSessionLike({required this.userId, required this.deviceId});

  final String userId;
  final String deviceId;
}

/// 改显示名称的弹窗。
///
/// 必须做成独立的 `StatefulWidget`：如果在调用方创建 `TextEditingController`
/// 再 `dispose()`，对话框的退场动画还在跑时就会用到已释放的 controller。
class _DisplayNameDialog extends StatefulWidget {
  const _DisplayNameDialog({required this.initial});

  final String initial;

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('显示名称'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 64,
        decoration: const InputDecoration(
          labelText: '显示名称',
          helperText: '留空表示不设置',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (String value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.isSelf,
    required this.formatter,
    required this.onRevoke,
  });

  final DeviceSummary device;
  final bool isSelf;
  final TimeFormatter formatter;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String platformLabel = device.isWindows ? 'Windows' : 'Android';
    final String subtitle =
        '$platformLabel · 最近活跃 ${formatter.formatDateTime(device.lastSeenAt)}'
        '${device.appVersion == null || device.appVersion!.isEmpty ? '' : ' · v${device.appVersion}'}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              device.isWindows
                  ? Icons.desktop_windows_outlined
                  : Icons.smartphone,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(text: device.name),
                      if (isSelf)
                        TextSpan(
                          text: '  这台设备',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (isSelf)
            const Padding(
              padding: EdgeInsets.only(left: 8, top: 4),
              child: Tooltip(
                message: '不能移除当前正在使用的设备',
                child: Icon(Icons.lock_outline, size: 16),
              ),
            )
          else
            TextButton(
              onPressed: onRevoke,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('移除'),
            ),
        ],
      ),
    );
  }
}
