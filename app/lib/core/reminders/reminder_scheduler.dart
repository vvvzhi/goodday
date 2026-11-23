import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/domain.dart';
import '../db/local_store.dart';
import '../time/time_formatter.dart';
import '../time/time_zone_service.dart';
import 'notification_gateway.dart';
import 'notification_id.dart';
import 'reminder_diff.dart';
import 'reminder_manifest.dart';
import 'reminder_plan.dart';

/// 返回当前 UTC 毫秒（测试可注入）。
typedef UtcNow = int Function();

int systemUtcNow() => DateTime.now().toUtc().millisecondsSinceEpoch;

/// 一次重算的结果，供诊断面板展示。
@immutable
class ReminderSyncResult {
  const ReminderSyncResult({
    required this.planned,
    required this.scheduled,
    required this.cancelled,
    required this.failures,
    required this.finishedAtUtc,
  });

  /// 窗口内的提醒总数。
  final int planned;

  /// 本轮真正写进系统的条数（新增 + 覆盖）。
  final int scheduled;

  /// 本轮取消的条数。
  final int cancelled;

  /// 单条失败原因（权限被拒、插件异常……），不影响其它条。
  final List<String> failures;

  final int finishedAtUtc;

  bool get ok => failures.isEmpty;
}

/// 测试提醒的调度结果。
@immutable
class ReminderProbe {
  const ReminderProbe({required this.notificationId, required this.triggerUtc});

  final int notificationId;
  final int triggerUtc;
}

/// 提醒调度器：把「展开后的实例 + 提醒配置」变成「系统里恰好该存在的通知」。
///
/// 触发时机（全部走 [syncNow]）：
/// * 应用启动（`main()` 调 [start]）；
/// * 数据变化（订阅 `LocalStore.watchInstancesInRange`，250ms 防抖）；
/// * 每 6 小时（前台定时器；Android 后台由 WorkManager 调同一个入口）。
///
/// 只处理 `[now, now+14d]` 窗口；重复日程的展开由 `LocalStore` 完成，
/// 这里绝不碰 RRULE，保证 Worker 单请求不会出现长循环。
class ReminderScheduler {
  ReminderScheduler({
    required LocalStore store,
    required NotificationGateway gateway,
    required ReminderManifest manifest,
    required String Function() timeZone,
    UtcNow now = systemUtcNow,
    this.refreshInterval = const Duration(hours: 6),
    this.window = reminderWindow,
    TimeZoneService timeZoneService = const TimeZoneService(),
  }) : _store = store,
       _gateway = gateway,
       _manifest = manifest,
       _timeZone = timeZone,
       _now = now,
       _timeZoneService = timeZoneService;

  final LocalStore _store;
  final NotificationGateway _gateway;
  final ReminderManifest _manifest;
  final String Function() _timeZone;
  final UtcNow _now;
  final TimeZoneService _timeZoneService;

  /// 前台重算间隔（后台由 WorkManager 独立注册 6 小时周期任务）。
  final Duration refreshInterval;

  /// 提醒窗口长度（需求固定 14 天）。
  final Duration window;

  StreamSubscription<List<EventInstance>>? _subscription;
  Timer? _timer;
  Timer? _debounce;
  Future<ReminderSyncResult>? _pending;
  bool _started = false;
  bool _rerunRequested = false;
  int _probeSlot = 0;
  ReminderSyncResult? _lastResult;

  /// 最近一次重算结果（诊断面板读取）。
  ReminderSyncResult? get lastResult => _lastResult;

  String get timeZone => _timeZone();

  /// 启动后的周期重算。重复调用无副作用。
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await syncNow();
    _listenWindow();
    _timer = Timer.periodic(refreshInterval, (Timer _) {
      _listenWindow();
      unawaited(syncNow());
    });
  }

  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    _started = false;
    _rerunRequested = false;
  }

  /// 重算窗口并 diff。并发调用会复用同一个 Future，避免两轮互相覆盖清单；
  /// 如果重算过程中又来了数据变更（`syncNow` 被再次调用），结束后再补跑一轮，
  /// 否则这次变更会被丢掉，直到下一次 6 小时触发才生效。
  Future<ReminderSyncResult> syncNow() {
    final Future<ReminderSyncResult>? pending = _pending;
    if (pending != null) {
      _rerunRequested = true;
      return pending;
    }
    final Future<ReminderSyncResult> run = _runSync();
    _pending = run;
    unawaited(
      run.whenComplete(() {
        if (!identical(_pending, run)) return;
        _pending = null;
        if (!_rerunRequested) return;
        _rerunRequested = false;
        unawaited(syncNow());
      }),
    );
    return run;
  }

  /// 诊断用：调度一条 [delay] 之后触发的测试提醒（id 在 1..99 区间）。
  Future<ReminderProbe> scheduleProbe(Duration delay) async {
    final int id = probeNotificationId(_probeSlot);
    _probeSlot = (_probeSlot + 1) % probeNotificationIdCount;
    final String zone = _timeZone();
    final int triggerUtc = _now() + delay.inMilliseconds;
    final TimeFormatter formatter = TimeFormatter(timeZone: zone);
    await _gateway.schedule(
      ReminderNotification(
        notificationId: id,
        triggerUtc: triggerUtc,
        timeZone: zone,
        title: 'GoodDay 测试提醒',
        body: '计划 ${formatter.formatTimeWithSeconds(triggerUtc)} 触发',
        payload: 'probe:$id',
      ),
    );
    return ReminderProbe(notificationId: id, triggerUtc: triggerUtc);
  }

  /// 立刻弹一条测试通知（不经过系统计划任务）。
  Future<void> showTestNotification() async {
    final String zone = _timeZone();
    final int now = _now();
    final TimeFormatter formatter = TimeFormatter(timeZone: zone);
    await _gateway.show(
      notificationId: probeNotificationId(0),
      title: 'GoodDay 测试提醒',
      body: '立即触发于 ${formatter.formatTimeWithSeconds(now)}',
      payload: 'probe:now',
    );
  }

  Future<void> cancelProbes() async {
    for (int slot = 0; slot < probeNotificationIdCount; slot++) {
      try {
        await _gateway.cancel(probeNotificationId(slot));
      } on Object {
        // 测试提醒取消失败不影响业务提醒。
      }
    }
  }

  /// 当前清单（诊断面板读取；不代表系统里的真实状态，只代表最后一次写入成功的结果）。
  Future<ReminderManifestData> snapshot() => _manifest.read();

  // ---------------------------------------------------------------- 内部实现

  void _listenWindow() {
    unawaited(_subscription?.cancel());
    final int now = _now();
    _subscription = _store
        .watchInstancesInRange(now, now + window.inMilliseconds)
        .listen((List<EventInstance> _) => _requestSync());
  }

  void _requestSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(syncNow());
    });
  }

  Future<ReminderSyncResult> _runSync() async {
    final int now = _now();
    try {
      final String zone = _timeZone();
      final TimeFormatter formatter = TimeFormatter(
        timeZone: zone,
        service: _timeZoneService,
      );
      final List<EventInstance> instances = await _store.instancesInRange(
        now,
        now + window.inMilliseconds,
      );
      final List<PlannedReminder> plan = buildReminderPlan(
        instances: instances,
        nowUtc: now,
        formatter: formatter,
        window: window,
      );
      final ReminderManifestData previous = await _manifest.read();
      final ReminderDiff diff = diffReminderPlan(
        desired: plan,
        scheduled: previous.entries,
      );

      final List<String> failures = <String>[];
      final Set<int> failedSchedule = <int>{};

      for (final PlannedReminder reminder in diff.toSchedule) {
        try {
          await _gateway.schedule(
            ReminderNotification(
              notificationId: reminder.notificationId,
              triggerUtc: reminder.triggerUtc,
              timeZone: zone,
              title: reminder.title,
              body: reminder.body,
              payload: reminder.payload,
            ),
          );
        } on Object catch (error) {
          failedSchedule.add(reminder.notificationId);
          failures.add('调度 ${reminder.title} 失败：$error');
        }
      }

      final List<ScheduledReminderRecord> next = <ScheduledReminderRecord>[
        for (final PlannedReminder reminder in plan)
          if (!failedSchedule.contains(reminder.notificationId))
            ScheduledReminderRecord(
              notificationId: reminder.notificationId,
              eventId: reminder.eventId,
              occurrenceStartUtc: reminder.occurrenceStartUtc,
              triggerUtc: reminder.triggerUtc,
              fingerprint: reminder.fingerprint,
              title: reminder.title,
            ),
      ];

      for (final ScheduledReminderRecord record in diff.toCancel) {
        try {
          await _gateway.cancel(record.notificationId);
        } on Object catch (error) {
          // 取消失败：留在清单里，下一轮继续尝试，避免系统里留下孤儿通知。
          next.add(record);
          failures.add('取消「${record.title}」失败：$error');
        }
      }

      next.sort(
        (ScheduledReminderRecord a, ScheduledReminderRecord b) =>
            a.triggerUtc.compareTo(b.triggerUtc),
      );
      await _manifest.write(
        ReminderManifestData(timeZone: zone, entries: next, savedAtUtc: _now()),
      );

      final ReminderSyncResult result = ReminderSyncResult(
        planned: plan.length,
        scheduled: diff.toSchedule.length - failedSchedule.length,
        cancelled: diff.toCancel.length,
        failures: failures,
        finishedAtUtc: _now(),
      );
      _lastResult = result;
      return result;
    } on Object catch (error, stack) {
      debugPrint('ReminderScheduler.syncNow 失败：$error\n$stack');
      final ReminderSyncResult result = ReminderSyncResult(
        planned: 0,
        scheduled: 0,
        cancelled: 0,
        failures: <String>['$error'],
        finishedAtUtc: _now(),
      );
      _lastResult = result;
      return result;
    }
  }
}
