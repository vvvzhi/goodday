import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:win32/win32.dart';

/// Windows 全局快捷键 `Ctrl + Alt + N` → 唤起「快速新建」。
///
/// 为什么不直接用 Flutter 的 `Shortcuts`：那是**应用内**快捷键，窗口在托盘里
/// 就收不到键了。这里用系统级 `RegisterHotKey`，任何前台程序下都能触发。
///
/// 为什么放到独立 isolate：`RegisterHotKey(hWnd: null)` 把热键挂到**调用它的
/// 线程**上，`WM_HOTKEY` 也会投递到该线程的消息队列；主 isolate 被 Flutter
/// 引擎占用，不能自己跑 `GetMessage` 阻塞循环。子 isolate 有自己的线程，注册
/// + 消息泵都留在里面，按到热键时用 `SendPort` 通知主 isolate。
///
/// 生命周期：`Isolate.kill` 会结束线程，Windows 自动释放该线程注册的热键，
/// 所以 [dispose] 不需要（也无法）跨线程调用 `UnregisterHotKey`。
class GlobalHotkey {
  GlobalHotkey._();

  static final GlobalHotkey instance = GlobalHotkey._();

  /// 热键 ID，只需在本进程内唯一。
  static const int _hotkeyId = 0x4744;

  /// `MOD_CONTROL | MOD_ALT | MOD_NOREPEAT`。
  ///
  /// `MOD_NOREPEAT` 很关键：按住不放时系统只发一次 `WM_HOTKEY`，否则会出现
  /// 连按几十次弹窗的情况。
  static const int _modifiers = 0x0002 | 0x0001 | 0x4000;

  /// `VK_N`。
  static const int _virtualKey = 0x4E;

  /// 子 isolate → 主 isolate 的「按下了」信号。
  static const int _pressedSignal = 1;

  Isolate? _isolate;
  ReceivePort? _messages;
  StreamSubscription<Object?>? _subscription;
  Completer<bool>? _completer;
  Future<bool>? _pending;

  bool _registered = false;

  /// 是否已成功注册（注册失败通常是被别的程序占用了同一个组合键）。
  bool get isRegistered => _registered;

  /// 注册热键；重复调用返回同一个 Future。
  ///
  /// [onPressed] 在**主 isolate** 里回调，可直接操作 UI。
  Future<bool> register({void Function()? onPressed}) {
    _onPressed = onPressed;
    if (!Platform.isWindows) return Future<bool>.value(false);

    final Future<bool>? pending = _pending;
    if (pending != null) return pending;

    final Completer<bool> completer = Completer<bool>();
    _completer = completer;
    final Future<bool> result = completer.future;
    _pending = result;

    final ReceivePort messages = ReceivePort();
    _messages = messages;
    _subscription = messages.listen(_handleMessage);

    Isolate.spawn<List<Object?>>(
          _runHotkeyLoop,
          <Object?>[messages.sendPort, _hotkeyId, _modifiers, _virtualKey],
          debugName: 'goodday-global-hotkey',
          onError: messages.sendPort,
          onExit: messages.sendPort,
          errorsAreFatal: true,
        )
        .then((Isolate isolate) {
          _isolate = isolate;
        })
        .catchError((Object error) {
          debugPrint('启动全局快捷键失败：$error');
          _completeRegistration(false);
        });

    return result;
  }

  /// 注销热键（退出应用前调用）。
  Future<void> dispose() async {
    _onPressed = null;
    _registered = false;
    final Isolate? isolate = _isolate;
    _isolate = null;
    _completeRegistration(false);
    await _subscription?.cancel();
    _subscription = null;
    _messages?.close();
    _messages = null;
    isolate?.kill(priority: Isolate.immediate);
  }

  void Function()? _onPressed;

  void _handleMessage(Object? message) {
    if (message == null) return; // onExit
    if (message is List<Object?>) {
      // onError：[error.toSting(), stackTrace]
      debugPrint('全局快捷键 isolate 出错：${message.isEmpty ? '' : message.first}');
      _completeRegistration(false);
      return;
    }
    if (message is bool) {
      _registered = message;
      if (!message) {
        debugPrint('注册 Ctrl+Alt+N 失败：可能已被其它程序占用');
      }
      _completeRegistration(message);
      return;
    }
    if (message is int && message == _pressedSignal) {
      _onPressed?.call();
    }
  }

  void _completeRegistration(bool value) {
    final Completer<bool>? completer = _completer;
    _completer = null;
    _pending = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }
}

/// 子 isolate 入口：注册热键 + 阻塞式消息泵。
void _runHotkeyLoop(List<Object?> args) {
  final SendPort port = args[0]! as SendPort;
  final int id = args[1]! as int;
  final int modifiers = args[2]! as int;
  final int virtualKey = args[3]! as int;

  bool registered = false;
  try {
    registered = RegisterHotKey(
      null,
      id,
      HOT_KEY_MODIFIERS(modifiers),
      virtualKey,
    ).value;
  } on Object catch (error) {
    debugPrint('注册全局快捷键异常：$error');
  }
  port.send(registered);
  if (!registered) return;

  try {
    _pumpMessages(port, id);
  } on Object catch (error) {
    debugPrint('全局快捷键消息泵异常：$error');
  }
}

void _pumpMessages(SendPort port, int id) {
  final Pointer<MSG> message = calloc<MSG>();
  try {
    while (true) {
      // GetMessage 在没有消息时阻塞；WM_QUIT（线程结束）时返回 false。
      if (!GetMessage(message, null, 0, 0).value) return;
      if (message.ref.message == WM_HOTKEY && message.ref.wParam == id) {
        port.send(GlobalHotkey._pressedSignal);
      }
    }
  } finally {
    calloc.free(message);
  }
}
