import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_theme.dart';
import 'features/shell/calendar_shell.dart';

/// 应用根组件。
///
/// 依赖由外层 `ProviderScope` 注入（见 `main.dart`）；测试里可以用内存数据库
/// 直接覆盖 provider 后构建。
class GoodDayApp extends StatelessWidget {
  const GoodDayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoodDay',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // 状态栏/导航栏跟随主题明暗，避免深色主题下图标看不清。
      builder: (BuildContext context, Widget? child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: buildSystemOverlayStyle(Theme.of(context).brightness),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const CalendarShell(),
    );
  }
}
