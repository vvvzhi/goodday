import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/auth/token_store.dart';
import '../../core/desktop/windows_host.dart';
import '../../core/export/ics_exporter.dart';
import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/time/time_formatter.dart';
import '../../core/time/time_zone_service.dart';
import '../../domain/domain.dart';
import '../auth/login_page.dart';
import 'devices_section.dart';

/// 打开设置页（整页而不是弹层：桌面端窗口足够大，内容也较多）。
Future<void> showSettingsPage(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) => const SettingsPage(),
    ),
  );
}

/// 设置页：
/// * 服务器地址（改动需重启）；
/// * 账号（登录态来自 `flutter_secure_storage`，可退出登录）；
/// * 时区 / 每周起始日 / 默认提醒（即时生效并落盘）；
/// * 数据导出（ICS）；
/// * Windows：关闭按钮行为、开机自启。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _server = TextEditingController(
    text: ref.read(appSettingsProvider).serverBaseUrl,
  );

  bool _sessionLoaded = false;
  bool _busy = false;
  String? _lastExportPath;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSession());
  }

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    AuthSession? session;
    try {
      session = await ref.read(tokenStoreProvider).read();
    } on Object catch (error) {
      debugPrint('读取登录态失败：$error');
    }
    if (!mounted) return;
    // `main()` 已经 seed 过一次；这里只在测试或未 seed 时补上。
    if (ref.read(authSessionProvider) == null && session != null) {
      ref.read(authSessionProvider.notifier).seed(session);
    }
    if (mounted) setState(() => _sessionLoaded = true);
  }

  Future<void> _saveServer() async {
    final String value = _server.text.trim();
    final AppSettings settings = ref.read(appSettingsProvider);
    if (value == settings.serverBaseUrl) return;
    await ref
        .read(appSettingsProvider.notifier)
        .update(settings.copyWith(serverBaseUrl: value));
    if (!mounted) return;
    _notify('服务器地址已保存。重启应用后生效。');
  }

  Future<void> _exportIcs() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? error;
    String? path;
    try {
      final ({List<Event> events, Map<String, List<EventOverride>> overrides})
      snapshot = await ref.read(localStoreProvider).exportSnapshot();
      final int now = DateTime.now().millisecondsSinceEpoch;
      final String ics = buildIcs(
        events: snapshot.events,
        overridesByEvent: snapshot.overrides,
      );
      final Directory dir = await _outputDirectory();
      final File file = File(p.join(dir.path, icsFileName(now)));
      await file.writeAsString(ics, flush: true);
      path = file.path;
    } on Object catch (exception) {
      error = '$exception';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _lastExportPath = path;
    });
    if (error != null) {
      _notify('导出失败：$error');
      return;
    }
    _notify(
      '已导出：$path',
      action: SnackBarAction(
        label: '复制路径',
        onPressed: () =>
            unawaited(Clipboard.setData(ClipboardData(text: path!))),
      ),
    );
  }

  /// 导出的落盘位置：
  ///
  /// * Android → 应用外部存储（`Android/data/<包名>/files`，USB / 文件管理器可见）；
  /// * 桌面 → 系统「下载」目录；
  /// * 都拿不到时回落到应用文档目录。
  ///
  /// `getDownloadsDirectory()` 在 Android 上会直接抛 `UnimplementedError`，
  /// 不能无条件调用。
  Future<Directory> _outputDirectory() async {
    try {
      if (Platform.isAndroid) {
        final Directory? external = await getExternalStorageDirectory();
        if (external != null) return external;
      } else {
        final Directory? downloads = await getDownloadsDirectory();
        if (downloads != null) return downloads;
      }
    } on Object {
      // 拿不到就回落到应用文档目录（至少导出不会整个失败）。
    }
    return getApplicationDocumentsDirectory();
  }

  Future<void> _signOut() async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text('退出登录'),
            content: const Text(
              '将清除本机保存的令牌并立即停止同步，本地日程数据保留。\n\n'
              '之后如果登录另一个账号，应用会先清空本机数据（两个账号不会混在一起）。',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('退出登录'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    try {
      await ref.read(authServiceProvider).logout();
    } on Object catch (error) {
      // 通常是 provider 未装配（测试）或网络失败；本地令牌必须清掉。
      debugPrint('注销登录态失败：$error');
      try {
        await ref.read(tokenStoreProvider).clear();
      } on Object catch (clearError) {
        _notify('清除登录态失败：$clearError');
        return;
      }
    }
    ref.read(authSessionProvider.notifier).clear();
    if (!mounted) return;
    _notify('已退出登录，同步已停止');
  }

  Future<void> _openLogin() async {
    await LoginPage.show(context);
    // 登录成功由 `authSessionProvider` 驱动界面重建，这里不需要额外刷新。
  }

  Future<void> _setTimeZone(String name) async {
    ref.read(appTimeZoneProvider.notifier).update(name);
    await ref.read(appSettingsProvider.notifier).setTimeZone(name);
    if (!mounted) return;
    _notify('时区已切换为 $name');
  }

  Future<void> _pickTimeZone() async {
    final String? picked = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _TimeZoneDialog(current: ref.read(appTimeZoneProvider)),
    );
    if (picked == null) return;
    await _setTimeZone(picked);
  }

  Future<void> _setCloseToTray(bool value) async {
    await ref
        .read(appSettingsProvider.notifier)
        .update(ref.read(appSettingsProvider).copyWith(closeToTray: value));
    if (Platform.isWindows) {
      WindowsHost.instance.applyCloseToTray(value);
    }
  }

  Future<void> _setLaunchAtStartup(bool value) async {
    final AppSettingsController controller = ref.read(
      appSettingsProvider.notifier,
    );
    if (!Platform.isWindows) {
      await controller.update(
        ref.read(appSettingsProvider).copyWith(launchAtStartup: value),
      );
      return;
    }
    final bool ok = await WindowsHost.instance.applyLaunchAtStartup(value);
    if (!ok) {
      _notify('写入开机自启失败（注册表不可写或被安全软件拦截）');
      return;
    }
    await controller.update(
      ref.read(appSettingsProvider).copyWith(launchAtStartup: value),
    );
  }

  void _notify(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppSettings settings = ref.watch(appSettingsProvider);
    final String timeZone = ref.watch(appTimeZoneProvider);
    final TimeFormatter formatter = ref.watch(timeFormatterProvider);
    final AuthSession? session = ref.watch(authSessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: <Widget>[
            _Section(
              title: '服务器',
              subtitle: '自建 Cloudflare Worker 的地址。改动后需重启应用。',
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _server,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: '服务器地址',
                          hintText: 'https://goodday.example.com',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (_) => unawaited(_saveServer()),
                        onTapOutside: (_) => unawaited(_saveServer()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: FilledButton.tonal(
                        onPressed: () => unawaited(_saveServer()),
                        child: const Text('保存'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '留空表示纯本地使用（不同步）。编译期 `--dart-define=GOODDAY_API_BASE_URL` 优先于这里的值。',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            _Section(
              title: '账号',
              subtitle: '本机登录态只保存在系统的安全存储里（Windows DPAPI / Android Keystore）。',
              children: <Widget>[
                if (!_sessionLoaded)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  )
                else if (session == null) ...<Widget>[
                  Text('未登录 · 纯本地模式', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => unawaited(_openLogin()),
                    icon: const Icon(Icons.login, size: 18),
                    label: const Text('登录 / 注册'),
                  ),
                ] else ...<Widget>[
                  _row('用户 ID', session.userId),
                  _row('设备 ID', session.deviceId),
                  _row(
                    '访问令牌到期',
                    session.accessExpiresAt <= 0
                        ? '未知'
                        : formatter.formatDateTime(session.accessExpiresAt),
                  ),
                  _row(
                    '刷新令牌到期',
                    session.refreshExpiresAt <= 0
                        ? '未知'
                        : formatter.formatDateTime(session.refreshExpiresAt),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_signOut()),
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('退出登录'),
                  ),
                ],
              ],
            ),
            if (session != null && _sessionLoaded)
              _Section(
                title: '设备',
                subtitle: '这个账号已经登录的设备。踢掉一台后，它下次刷新登录态就要重新登录。',
                children: <Widget>[const DevicesSection()],
              ),
            _Section(
              title: '时间',
              children: <Widget>[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('时区'),
                  subtitle: Text(timeZone),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => unawaited(_pickTimeZone()),
                ),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    const SizedBox(width: 72, child: Text('每周起始')),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: settings.weekStart,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: <DropdownMenuItem<int>>[
                          for (
                            int day = DateTime.monday;
                            day <= DateTime.sunday;
                            day++
                          )
                            DropdownMenuItem<int>(
                              value: day,
                              child: Text(_weekdayLabel(day)),
                            ),
                        ],
                        onChanged: (int? value) {
                          if (value == null) return;
                          unawaited(
                            ref
                                .read(appSettingsProvider.notifier)
                                .update(
                                  ref
                                      .read(appSettingsProvider)
                                      .copyWith(weekStart: value),
                                ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '只影响月/周视图的排布，不改变事件本身的时间。',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            _Section(
              title: '默认提醒',
              subtitle: '新建事件时自动带上的提醒，可多选；事件里仍可单独修改。',
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final int minutes in _reminderPresets)
                      FilterChip(
                        label: Text(_reminderLabel(minutes)),
                        selected: settings.defaultReminderMinutes.contains(
                          minutes,
                        ),
                        onSelected: (bool selected) {
                          final Set<int> next = <int>{
                            ...settings.defaultReminderMinutes,
                          };
                          if (selected) {
                            next.add(minutes);
                          } else {
                            next.remove(minutes);
                          }
                          final List<int> sorted = next.toList()..sort();
                          unawaited(
                            ref
                                .read(appSettingsProvider.notifier)
                                .setDefaultReminderMinutes(sorted),
                          );
                        },
                      ),
                  ],
                ),
                if (settings.defaultReminderMinutes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('当前为「不提醒」', style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
            _Section(
              title: '数据',
              subtitle: '导出全部事件为 .ics，可导入其它日历应用。重复日程保留 RRULE 规则。',
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => unawaited(_exportIcs()),
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: Text(_busy ? '导出中…' : '导出 ICS'),
                    ),
                    if (_lastExportPath != null)
                      TextButton(
                        onPressed: () => unawaited(
                          Clipboard.setData(
                            ClipboardData(text: _lastExportPath!),
                          ),
                        ),
                        child: const Text('复制上次路径'),
                      ),
                  ],
                ),
                if (_lastExportPath != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SelectableText(
                      _lastExportPath!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
            if (Platform.isWindows)
              _Section(
                title: 'Windows',
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('关闭按钮最小化到托盘'),
                    subtitle: const Text('关闭后进程仍在运行，提醒照常触发。'),
                    value: settings.closeToTray,
                    onChanged: (bool value) =>
                        unawaited(_setCloseToTray(value)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('开机自启'),
                    subtitle: Text(
                      WindowsHost.isPackaged
                          ? 'MSIX 安装版：请在 Windows「设置 → 应用 → 启动」中打开。'
                          : '写入当前用户的启动项，默认关闭。',
                    ),
                    // 打包应用写 Run 键会被虚拟化，交给系统启动项管理。
                    value: WindowsHost.isPackaged
                        ? false
                        : settings.launchAtStartup,
                    onChanged: WindowsHost.isPackaged
                        ? null
                        : (bool value) => unawaited(_setLaunchAtStartup(value)),
                  ),
                  Text(
                    '全局快捷键：Ctrl + Alt + N 唤起快速新建。',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            const SizedBox(height: 24),
            Text(
              '每分钟自动检查同步状态；令牌只存系统安全存储，任何时候都不会写进明文配置。',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 108, child: Text(label)),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }

  static const List<int> _reminderPresets = <int>[
    0,
    5,
    10,
    15,
    30,
    60,
    120,
    24 * 60,
  ];

  static String _weekdayLabel(int weekday) {
    const List<String> labels = <String>[
      '周一',
      '周二',
      '周三',
      '周四',
      '周五',
      '周六',
      '周日',
    ];
    return labels[weekday - 1];
  }

  static String _reminderLabel(int minutes) {
    if (minutes == 0) return '准时';
    if (minutes < 60) return '$minutes 分钟前';
    if (minutes % (24 * 60) == 0) return '${minutes ~/ (24 * 60)} 天前';
    if (minutes % 60 == 0) return '${minutes ~/ 60} 小时前';
    return '$minutes 分钟前';
  }
}

/// 时区选择：IANA 名有 400+ 条，用带搜索的列表而不是下拉框。
class _TimeZoneDialog extends StatefulWidget {
  const _TimeZoneDialog({required this.current});

  final String current;

  @override
  State<_TimeZoneDialog> createState() => _TimeZoneDialogState();
}

class _TimeZoneDialogState extends State<_TimeZoneDialog> {
  late final List<String> _all = const TimeZoneService().availableZoneNames();
  late List<String> _filtered = _all;
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String value) {
    final String needle = value.trim().toLowerCase();
    setState(() {
      _filtered = needle.isEmpty
          ? _all
          : _all
                .where((String zone) => zone.toLowerCase().contains(needle))
                .toList(growable: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text('选择时区'),
      content: SizedBox(
        width: 420,
        height: 460,
        child: Column(
          children: <Widget>[
            TextField(
              controller: _query,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 18),
                hintText: '搜索，例如 Shanghai / Tokyo',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: _search,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _filtered.isEmpty
                  ? Center(
                      child: Text('没有匹配的时区', style: theme.textTheme.bodySmall),
                    )
                  : ListView.builder(
                      itemCount: _filtered.length,
                      itemBuilder: (BuildContext context, int index) {
                        final String zone = _filtered[index];
                        final bool selected = zone == widget.current;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          title: Text(zone),
                          trailing: selected
                              ? const Icon(Icons.check, size: 18)
                              : null,
                          onTap: () => Navigator.of(context).pop(zone),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, this.subtitle, required this.children});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? subtitle = this.subtitle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(subtitle, style: theme.textTheme.bodySmall),
            ),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}
