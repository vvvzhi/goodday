import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/reminders/android_permissions.dart';
import '../../core/reminders/reminder_manifest.dart';
import '../../core/reminders/reminder_scheduler.dart';
import '../../core/time/time_formatter.dart';

/// 打开「提醒调度」诊断面板。
Future<void> showReminderDiagnosticsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext context) => const ReminderDiagnosticsSheet(),
  );
}

/// 提醒自测面板：
/// * 查看权限状态与电池优化引导；
/// * 查看最近一次重算结果与已调度清单；
/// * 安排 10 秒 / 1 分钟 / 5 分钟 / 1 小时后的测试提醒。
///
/// 这是「如何验证提醒真的会响」的可操作入口，说明见 `app/README.md`。
class ReminderDiagnosticsSheet extends ConsumerStatefulWidget {
  const ReminderDiagnosticsSheet({super.key});

  @override
  ConsumerState<ReminderDiagnosticsSheet> createState() =>
      _ReminderDiagnosticsSheetState();
}

class _ReminderDiagnosticsSheetState
    extends ConsumerState<ReminderDiagnosticsSheet> {
  final AndroidReminderPermissions _permissions = AndroidReminderPermissions();

  AndroidPermissionState _permissionsState = AndroidPermissionState.notAndroid;
  ReminderManifestData? _manifest;
  ReminderSyncResult? _result;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final ReminderScheduler? scheduler = ref.read(reminderSchedulerProvider);
    final AndroidPermissionState permission = await _permissions.read();
    ReminderManifestData? manifest;
    if (scheduler != null) {
      manifest = await scheduler.snapshot();
    }
    if (!mounted) return;
    setState(() {
      _permissionsState = permission;
      _manifest = manifest;
      _result = scheduler?.lastResult;
    });
  }

  Future<void> _run(Future<String?> Function(ReminderScheduler) action) async {
    final ReminderScheduler? scheduler = ref.read(reminderSchedulerProvider);
    if (scheduler == null || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action(scheduler);
    } on Object catch (error) {
      message = '失败：$error';
    }
    await _reload();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message ?? '完成';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ReminderScheduler? scheduler = ref.watch(reminderSchedulerProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final List<ScheduledReminderRecord> entries =
        _manifest?.entries ?? const <ScheduledReminderRecord>[];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.notifications_active_outlined, size: 20),
                  const SizedBox(width: 8),
                  Text('提醒调度', style: theme.textTheme.titleMedium),
                  const Spacer(),
                  IconButton(
                    tooltip: '刷新',
                    onPressed: _busy ? null : () => unawaited(_reload()),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('提醒全部由本机调度，不经过服务端推送。', style: theme.textTheme.bodySmall),
              if (scheduler == null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  '提醒调度器尚未装配（当前运行环境没有通知插件）。',
                  style: theme.textTheme.bodyMedium,
                ),
              ] else ...<Widget>[
                const SizedBox(height: 16),
                _Section(
                  title: '调度状态',
                  children: <Widget>[
                    _row('时区', scheduler.timeZone),
                    _row('窗口', '现在起 ${scheduler.window.inDays} 天'),
                    _row('最近重算', _describeResult(formatter, _result)),
                    _row(
                      '已调度',
                      '${entries.length} 条'
                          '${_manifest == null ? '' : '（${_manifest!.timeZone}）'}',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _Section(
                  title: '操作',
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilledButton.tonal(
                          onPressed: _busy
                              ? null
                              : () => unawaited(
                                  _run((ReminderScheduler s) async {
                                    final ReminderSyncResult result = await s
                                        .syncNow();
                                    return '重算完成：计划 ${result.planned} 条，'
                                        '新调度 ${result.scheduled} 条，'
                                        '取消 ${result.cancelled} 条'
                                        '${result.ok ? '' : '，失败 ${result.failures.length} 条'}';
                                  }),
                                ),
                          child: const Text('立即重算'),
                        ),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => unawaited(
                                  _run((ReminderScheduler s) async {
                                    await s.showTestNotification();
                                    return '已请求立即显示一条通知';
                                  }),
                                ),
                          child: const Text('立即弹一条'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('按延迟调度（用于验证到点真的会响）', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final (String, Duration) probe in _probeDelays)
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => unawaited(
                                    _run((ReminderScheduler s) async {
                                      final ReminderProbe result = await s
                                          .scheduleProbe(probe.$2);
                                      return '已调度（id ${result.notificationId}），'
                                          '预计 ${formatter.formatTimeWithSeconds(result.triggerUtc)} 触发';
                                    }),
                                  ),
                            child: Text(probe.$1),
                          ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => unawaited(
                                  _run((ReminderScheduler s) async {
                                    await s.cancelProbes();
                                    return '已取消所有测试提醒';
                                  }),
                                ),
                          child: const Text('取消测试提醒'),
                        ),
                      ],
                    ),
                    if (_message != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(_message!, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
                if (_permissionsState.isAndroid) ...<Widget>[
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Android 权限',
                    children: <Widget>[
                      _row('通知权限（13+）', _permissionsState.notificationsLabel),
                      _row('精确闹钟（12+）', _permissionsState.exactAlarmsLabel),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton(
                            onPressed: () => unawaited(
                              _requestPermission(
                                () => _permissions.requestNotifications(),
                                '通知权限',
                              ),
                            ),
                            child: const Text('申请通知权限'),
                          ),
                          OutlinedButton(
                            onPressed: () => unawaited(
                              _requestPermission(
                                () => _permissions.requestExactAlarms(),
                                '精确闹钟',
                              ),
                            ),
                            child: const Text('申请精确闹钟'),
                          ),
                          TextButton(
                            onPressed: () => unawaited(
                              _permissions.openNotificationSettings(),
                            ),
                            child: const Text('通知设置'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: '厂商省电策略（会导致提醒延迟或丢失）',
                    children: <Widget>[
                      for (final String line in androidBatteryGuide)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '· $line',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ],
                if (Platform.isWindows) ...<Widget>[
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Windows 说明',
                    children: <Widget>[
                      Text(
                        '· 关闭窗口只会隐藏到托盘，进程继续运行，提醒照常触发。\n'
                        '· 通知由系统“计划通知”保存，应用完全退出后仍会响，'
                        '但退出期间不会重算 14 天窗口。\n'
                        '· 已默认写入注册表开机自启（HKCU\\...\\Run\\GoodDay）。',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                _Section(
                  title: '已调度的提醒',
                  children: <Widget>[
                    if (entries.isEmpty)
                      Text('暂无（窗口内没有启用的提醒）', style: theme.textTheme.bodySmall)
                    else
                      for (final ScheduledReminderRecord entry in entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              SizedBox(
                                width: 132,
                                child: Text(
                                  formatter.formatDateTime(entry.triggerUtc),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  entry.title.isEmpty
                                      ? entry.eventId
                                      : entry.title,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '#${entry.notificationId}',
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static const List<(String, Duration)> _probeDelays = <(String, Duration)>[
    ('10 秒后', Duration(seconds: 10)),
    ('1 分钟后', Duration(minutes: 1)),
    ('5 分钟后', Duration(minutes: 5)),
    ('1 小时后', Duration(hours: 1)),
  ];

  Future<void> _requestPermission(
    Future<bool> Function() request,
    String label,
  ) async {
    final bool granted = await request();
    await _reload();
    if (!mounted) return;
    setState(() {
      _message = granted ? '$label已授权' : '$label未授权或被拒绝';
    });
  }

  String _describeResult(TimeFormatter formatter, ReminderSyncResult? result) {
    if (result == null) return '尚未重算';
    final String failures = result.ok ? '' : '，失败 ${result.failures.length} 条';
    return '${formatter.formatTimeWithSeconds(result.finishedAtUtc)}'
        ' · 计划 ${result.planned}，调度 ${result.scheduled}，'
        '取消 ${result.cancelled}$failures';
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 108, child: Text(label)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 6),
        ...children,
      ],
    );
  }
}
