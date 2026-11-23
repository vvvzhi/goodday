import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 应用主题：Material 3 + 日历色板。
///
/// 不覆盖文字尺寸，交给系统字体缩放；紧凑控件靠 `visualDensity` 控制。
ThemeData buildAppTheme(Brightness brightness) {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2F6FEB),
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: const InputDecorationTheme(isDense: true),
  );
}

/// 状态栏 / 导航栏样式：透明底色 + 与主题一致的图标明暗。
///
/// Android 15 起强制 edge-to-edge，这里只统一图标对比度，不改窗口尺寸；
/// 桌面端（Windows）该样式只影响标题栏以下的系统绘制，忽略即可。
SystemUiOverlayStyle buildSystemOverlayStyle(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    // iOS / macOS 用相反的语义（亮色底 = light）。
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
  );
}
