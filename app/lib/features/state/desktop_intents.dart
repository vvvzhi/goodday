import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

/// 来自桌面外壳（托盘 / 全局快捷键）的一次性意图。
enum DesktopIntentKind {
  /// 托盘「今天」：视图跳到今天。
  today,

  /// 托盘「快速新建」/ `Ctrl+Alt+N`：在当前时刻打开新建面板。
  quickAdd,
}

/// [seq] 让同一个意图可以连续触发多次（[Notifier] 只在值变化时通知）。
@immutable
class DesktopIntent {
  const DesktopIntent({required this.kind, required this.seq});

  final DesktopIntentKind kind;
  final int seq;

  @override
  bool operator ==(Object other) =>
      other is DesktopIntent && other.kind == kind && other.seq == seq;

  @override
  int get hashCode => Object.hash(kind, seq);
}

/// 桌面外壳与 UI 之间的单向通道：外壳只负责 `send`，`CalendarShell` 负责执行。
///
/// 桌面层不依赖 Riverpod / Widget，所以由 `main.dart` 把托盘和热键回调接到
/// 这个 Notifier 上。
class DesktopIntentController extends Notifier<DesktopIntent?> {
  int _seq = 0;

  @override
  DesktopIntent? build() => null;

  void send(DesktopIntentKind kind) {
    state = DesktopIntent(kind: kind, seq: ++_seq);
  }
}

final NotifierProvider<DesktopIntentController, DesktopIntent?>
desktopIntentProvider =
    NotifierProvider<DesktopIntentController, DesktopIntent?>(
      DesktopIntentController.new,
    );
