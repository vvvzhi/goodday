import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:meta/meta.dart';

/// Android 侧提醒相关权限的快照。
@immutable
class AndroidPermissionState {
  const AndroidPermissionState({
    required this.isAndroid,
    this.notificationsEnabled,
    this.exactAlarmsAllowed,
  });

  static const AndroidPermissionState notAndroid = AndroidPermissionState(
    isAndroid: false,
  );

  final bool isAndroid;

  /// Android 13+ 的 `POST_NOTIFICATIONS`；低版本恒为 true。
  final bool? notificationsEnabled;

  /// Android 12+ 的 `SCHEDULE_EXACT_ALARM`；低版本恒为 true。
  final bool? exactAlarmsAllowed;

  bool get notificationsOk => notificationsEnabled ?? false;
  bool get exactAlarmsOk => exactAlarmsAllowed ?? false;

  /// 是否所有必需权限都已就绪（非 Android 平台视为就绪）。
  bool get allGranted => !isAndroid || (notificationsOk && exactAlarmsOk);

  String get notificationsLabel =>
      !isAndroid ? '不适用' : (notificationsOk ? '已开启' : '未授权');

  String get exactAlarmsLabel =>
      !isAndroid ? '不适用' : (exactAlarmsOk ? '已允许' : '未允许');
}

/// 权限申请与状态查询。
///
/// 只在 UI / 前台 isolate 使用；后台 isolate 不做权限申请。
class AndroidReminderPermissions {
  AndroidReminderPermissions({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => Platform.isAndroid
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;

  Future<AndroidPermissionState> read() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return AndroidPermissionState.notAndroid;
    bool? notifications;
    bool? exact;
    try {
      notifications = await android.areNotificationsEnabled();
    } on Object {
      notifications = null;
    }
    try {
      exact = await android.canScheduleExactNotifications();
    } on Object {
      exact = null;
    }
    return AndroidPermissionState(
      isAndroid: true,
      notificationsEnabled: notifications,
      exactAlarmsAllowed: exact,
    );
  }

  /// Android 13+ 弹系统授权框；低版本直接返回 true。
  Future<bool> requestNotifications() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return false;
    try {
      return await android.requestNotificationsPermission() ?? false;
    } on Object {
      return false;
    }
  }

  /// Android 12+ 跳转“闹钟与提醒”授权页；低版本直接返回 true。
  Future<bool> requestExactAlarms() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return false;
    try {
      return await android.requestExactAlarmsPermission() ?? false;
    } on Object {
      return false;
    }
  }

  /// 打开本应用的通知设置页（用户手动关掉通知后用）。
  Future<bool> openNotificationSettings() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return false;
    try {
      return await android.openAppNotificationSettings() ?? false;
    } on Object {
      return false;
    }
  }
}

/// 厂商省电策略的说明（无法用纯 Dart 打开“电池优化”页，只能引导）。
///
/// 见 `app/README.md` 的“厂商省电策略”一节：Android 原生没有第三方插件
/// 就无法 `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`，因此这里给出可
/// 直接照做的路径，而不是假装能一键关闭。
const List<String> androidBatteryGuide = <String>[
  '系统设置 → 应用 → GoodDay → 电池 → 选择“无限制 / 不优化”',
  '小米：设置 → 应用设置 → 应用管理 → GoodDay → 省电策略 → 无限制，并允许“自启动”',
  '华为 / 荣耀：设置 → 电池 → 应用启动管理 → GoodDay → 关闭“自动管理”，勾选“允许自启动 / 允许关联启动 / 允许后台活动”',
  'OPPO / 一加 / realme：设置 → 电池 → 应用耗电管理 → GoodDay → 允许“后台运行 / 自启动”',
  'vivo：设置 → 电池 → 后台高耗电 → 允许 GoodDay',
  '三星：设置 → 电池 → 后台使用限制 → 从“休眠应用”列表移除 GoodDay',
];
