import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:win32/win32.dart';
import 'package:win32_registry/win32_registry.dart';
import 'package:window_manager/window_manager.dart';

import 'global_hotkey.dart';

/// Windows 桌面常驻：托盘图标 + 关闭按钮收进托盘 + 开机自启 + 全局快捷键。
///
/// 已知限制（见 `BUILD.md`）：Windows 的本地通知由系统保存，**应用被完全
/// 退出后仍会响**；但只有进程活着时才能重算提醒窗口、响应设置改动，因此默认
/// 关闭按钮只是隐藏窗口（用户可在设置里改成直接退出）。
///
/// 所有调用都在 `Platform.isWindows` 且 try/catch 内，避免测试 / 其它平台触发
/// `MissingPluginException`。
class WindowsHost with WindowListener, TrayListener {
  WindowsHost._();

  static final WindowsHost instance = WindowsHost._();

  /// 最小窗口尺寸（三栏布局需要的最小宽度）。
  static const Size minimumSize = Size(1000, 700);

  static const String _runKeyPath =
      r'Software\Microsoft\Windows\CurrentVersion\Run';
  static const String _runValueName = 'GoodDay';
  static const String _trayIconAsset = 'assets/tray_icon.ico';

  bool _installed = false;
  bool _quitting = false;

  /// 点关闭按钮时收进托盘（true）还是直接退出（false），来自设置页。
  bool _closeToTray = true;

  /// 托盘菜单「今天」：把主视图跳到今天。
  ///
  /// 桌面层不依赖 Riverpod / UI，回调由 `main.dart` 注入。
  void Function()? onTodayRequested;

  /// 托盘「快速新建」与全局快捷键 `Ctrl+Alt+N` 共用。
  void Function()? onQuickAddRequested;

  /// 窗口被调回前台时触发（用于补算提醒）。
  void Function()? onWindowShown;

  bool get isInstalled => _installed;

  /// 是否以 MSIX 打包方式运行（可执行文件位于 `...\WindowsApps\...`）。
  ///
  /// 打包应用对 `HKCU\Software` 的写入会被注册表虚拟化，写 `Run` 键不会真的
  /// 添加启动项；MSIX 安装版的开机自启由清单里的 `startupTask` 控制
  /// （见 `pubspec.yaml` 的 `msix_config.startup_task`），设置页据此提示。
  static bool get isPackaged =>
      Platform.isWindows &&
      Platform.resolvedExecutable.toLowerCase().contains(r'\windowsapps\');

  /// 需要 `main()` 在 `runApp` 之前调用一次。
  ///
  /// [closeToTray] / [launchAtStartup] 来自本地设置；这里会按设置**对齐**注册表
  /// （默认关闭时会删掉旧版本无条件写入的启动项）。
  Future<void> install({
    bool closeToTray = true,
    bool launchAtStartup = false,
  }) async {
    if (!Platform.isWindows || _installed) return;
    _installed = true;
    _closeToTray = closeToTray;
    try {
      await windowManager.ensureInitialized();
      await windowManager.waitUntilReadyToShow(
        const WindowOptions(
          size: Size(1280, 720),
          minimumSize: minimumSize,
          center: true,
          title: 'GoodDay',
        ),
        () async {
          await windowManager.show();
          await windowManager.focus();
        },
      );
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
      await _installTray();
      await setLaunchAtStartup(launchAtStartup);
      await _registerHotkey();
    } on Object catch (error, stack) {
      debugPrint('WindowsHost.install 失败：$error\n$stack');
    }
  }

  Future<void> _installTray() async {
    await trayManager.setIcon(_trayIconAsset);
    await trayManager.setToolTip('GoodDay 日程');
    await trayManager.setContextMenu(
      Menu(
        items: <MenuItem>[
          MenuItem(key: 'show', label: '显示主窗口'),
          MenuItem(key: 'today', label: '今天'),
          MenuItem.separator(),
          MenuItem(key: 'quickAdd', label: '快速新建 (Ctrl+Alt+N)'),
          MenuItem.separator(),
          MenuItem(key: 'quit', label: '退出 GoodDay'),
        ],
      ),
    );
    trayManager.addListener(this);
  }

  Future<void> _registerHotkey() async {
    final bool ok = await GlobalHotkey.instance.register(
      onPressed: () => unawaited(_quickAdd()),
    );
    if (!ok) {
      debugPrint('全局快捷键 Ctrl+Alt+N 注册失败（可能被其它程序占用）');
    }
  }

  /// 运行期切换「关闭按钮行为」（设置页调用，已持久化后同步到这里）。
  void applyCloseToTray(bool value) => _closeToTray = value;

  /// 运行期切换开机自启（设置页调用）。
  Future<bool> applyLaunchAtStartup(bool enabled) =>
      setLaunchAtStartup(enabled);

  @override
  void onWindowClose() {
    if (_quitting) return;
    if (_closeToTray) {
      unawaited(windowManager.hide());
    } else {
      unawaited(quit());
    }
  }

  /// 最小化 → 收进托盘（只在「关闭即托盘」模式下；否则交给系统正常最小化）。
  @override
  void onWindowMinimize() {
    if (_quitting || !_closeToTray) return;
    unawaited(windowManager.hide());
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(showWindow());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        unawaited(showWindow());
      case 'today':
        unawaited(showToday());
      case 'quickAdd':
        unawaited(_quickAdd());
      case 'quit':
        unawaited(quit());
    }
  }

  Future<void> showWindow() async {
    if (!Platform.isWindows) return;
    try {
      await windowManager.show();
      await windowManager.focus();
      onWindowShown?.call();
    } on Object catch (error) {
      debugPrint('显示窗口失败：$error');
    }
  }

  /// 托盘「今天」/ 桌面意图：先把窗口调出来，再让 UI 跳到今天。
  Future<void> showToday() async {
    await showWindow();
    onTodayRequested?.call();
  }

  /// 全局快捷键与托盘「快速新建」：窗口在前台后打开新建面板。
  Future<void> _quickAdd() async {
    await showWindow();
    onQuickAddRequested?.call();
  }

  /// 窗口内的编辑面板需要焦点时调用（例如快捷键唤起后）。
  Future<void> focusWindow() async {
    if (!Platform.isWindows) return;
    try {
      await windowManager.focus();
    } on Object catch (error) {
      debugPrint('聚焦窗口失败：$error');
    }
  }

  /// 真退出：注销热键、卸载托盘，再走正常销毁流程。
  Future<void> quit() async {
    if (!Platform.isWindows) return;
    _quitting = true;
    try {
      await GlobalHotkey.instance.dispose();
      trayManager.removeListener(this);
      windowManager.removeListener(this);
      await trayManager.destroy();
      await windowManager.destroy();
    } on Object catch (error) {
      debugPrint('退出失败：$error');
      exit(0);
    }
  }

  // ------------------------------------------------------------ 开机自启
  //
  // 没用 `launch_at_startup`：它依赖 `win32_registry ^2.0.0`（要求
  // `win32 ^5.8.0`），与本项目 `flutter_secure_storage` 需要的 `win32 ^6.0.x`
  // 无法共存；这里直接用 `win32_registry` 读写同一个 Run 键，行为等价。

  /// 写/删 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\GoodDay`。
  Future<bool> setLaunchAtStartup(bool enabled) async {
    if (!Platform.isWindows) return false;
    RegistryKey? key;
    try {
      key = CURRENT_USER.create(_runKeyPath);
      if (enabled) {
        key.setValue(_runValueName, StringValue(_startupCommand));
      } else {
        try {
          key.removeValue(_runValueName);
        } on WindowsException {
          // 值本来就不存在：目的已达成。
        }
      }
      return true;
    } on Object catch (error) {
      debugPrint('写入开机自启失败：$error');
      return false;
    } finally {
      key?.close();
    }
  }

  Future<bool> isLaunchAtStartup() async {
    if (!Platform.isWindows) return false;
    RegistryKey? key;
    try {
      key = CURRENT_USER.open(
        _runKeyPath,
        config: const RegistryOpenConfig(access: RegistryAccess.read),
      );
      return key.getString(_runValueName) != null;
    } on Object catch (error) {
      debugPrint('读取开机自启失败：$error');
      return false;
    } finally {
      key?.close();
    }
  }

  /// 启动项命令行：带引号的可执行文件路径（路径里通常有空格）。
  String get _startupCommand {
    final String exe = Platform.resolvedExecutable;
    return '"$exe"';
  }
}
