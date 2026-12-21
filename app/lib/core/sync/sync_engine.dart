import 'dart:async';

import '../../domain/entity_types.dart';
import '../db/local_store.dart';
import '../time/utc_clock.dart';
import 'backoff.dart';
import 'sync_status.dart';
import 'sync_transport.dart';

/// 网络可达性抽象：生产环境用 `connectivity_plus`，测试用假实现。
abstract interface class ConnectivityMonitor {
  Future<bool> isOnline();

  /// 网络状态变化（true = 有网）。
  Stream<bool> get onStatusChange;
}

/// 同步引擎。
///
/// 触发时机：
/// * 应用启动（[start]）；
/// * 前台切回（[syncNow]）；
/// * 手动下拉刷新（[syncNow]）；
/// * 本地写入后 2s 防抖（[scheduleLocalWrite]）。
///
/// 失败退避 1s/2s/4s… 上限 60s；离线时**不重试**，等网络恢复再触发。
class SyncEngine {
  SyncEngine({
    required SyncTransport transport,
    required LocalStore store,
    required ConnectivityMonitor connectivity,
    required String deviceId,
    UtcNow now = systemUtcNow,
    ExponentialBackoff backoff = const ExponentialBackoff(),
    this.batchSize = 50,
    this.maxPullPagesPerRun = 100,
    this.maxPushRounds = 20,
    this.debounce = const Duration(seconds: 2),
  }) : _transport = transport,
       _store = store,
       _connectivity = connectivity,
       _deviceId = deviceId,
       _now = now,
       _backoff = backoff {
    _store.onMutated = scheduleLocalWrite;
  }

  final SyncTransport _transport;
  final LocalStore _store;
  final ConnectivityMonitor _connectivity;
  final String _deviceId;
  final UtcNow _now;
  final ExponentialBackoff _backoff;

  /// push 批大小（服务端上限 200，这里固定 50）。
  final int batchSize;
  final int maxPullPagesPerRun;
  final int maxPushRounds;
  final Duration debounce;

  final StreamController<SyncStatus> _statusController =
      StreamController<SyncStatus>.broadcast();

  SyncStatus _status = const SyncStatusOffline();
  Timer? _retryTimer;
  Timer? _debounceTimer;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _running = false;
  bool _rerunQueued = false;
  int _attempt = 0;

  /// 最近一次被服务端 `rejected` 的原因（如 `calendar_not_found`）。
  String? lastRejectReason;

  /// 状态流：先回放当前状态，再推送后续变化。
  ///
  /// 不能直接暴露裸 `broadcast`：冷启动时 `main()` 在首帧之前就启动了同步
  /// 引擎，登录成功后状态条也可能在首次 pull 完成后才订阅。没有回放时，
  /// 订阅者会永远收不到 `syncing/synced`，UI 只能一直显示初始的“离线”。
  Stream<SyncStatus> get statusStream {
    return Stream<SyncStatus>.multi((
      MultiStreamController<SyncStatus> controller,
    ) {
      controller.add(_status);
      final StreamSubscription<SyncStatus> subscription = _statusController
          .stream
          .listen(
            controller.add,
            onError: controller.addError,
            onDone: controller.close,
          );
      controller.onCancel = subscription.cancel;
    });
  }

  SyncStatus get status => _status;

  /// 应用启动：立即同步一次，并监听网络恢复。
  Future<void> start() async {
    _connectivitySubscription ??= _connectivity.onStatusChange.listen((
      bool online,
    ) async {
      if (!online) {
        _cancelRetry();
        _emit(const SyncStatusOffline());
        return;
      }
      _attempt = 0;
      await syncNow();
    });
    await syncNow();
  }

  /// 退出登录：停止监听网络与重试，状态回到 offline。
  ///
  /// 已经在跑的一轮同步不会被强杀；它结束后不会再排队重试。
  Future<void> stop() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _cancelRetry();
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _attempt = 0;
    _emit(const SyncStatusOffline());
  }

  /// 本地写入之后调用：2 秒防抖，避免连续编辑触发多次 push。
  void scheduleLocalWrite() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      unawaited(syncNow());
    });
  }

  /// 手动下拉 / 前台切回也可以直接调用。
  Future<void> syncNow() async {
    if (_running) {
      _rerunQueued = true;
      return;
    }
    if (!await _connectivity.isOnline()) {
      _emit(const SyncStatusOffline());
      return;
    }
    _running = true;
    _emit(const SyncStatusSyncing());
    try {
      await _pullUntilCaughtUp();
      await _pushPending();
      _attempt = 0;
      _cancelRetry();
      final int at = _now();
      await _store.db.writeMeta('lastSyncAt', '$at');
      _emit(SyncStatusSynced(at));
    } on SyncHttpException catch (error) {
      if (error.isUnauthorized) {
        // 401 交给认证层处理，避免无意义地无限重试。
        // 传到这里的 401 已经过一次自动刷新（见 `DioSyncTransport`），
        // 说明本机令牌确实失效了（被移除或 refreshToken 过期），要引导重新登录。
        _cancelRetry();
        _emit(SyncStatusError(_describe(error), requiresReauth: true));
      } else if (error.isCursorTooOld) {
        await _recoverFromCursorTooOld();
      } else {
        _scheduleRetry(_describe(error));
      }
    } on SyncNetworkException catch (error) {
      if (!await _connectivity.isOnline()) {
        _cancelRetry();
        _emit(const SyncStatusOffline());
      } else {
        _scheduleRetry(error.message);
      }
    } catch (error) {
      _scheduleRetry('同步失败：$error');
    } finally {
      _running = false;
      if (_rerunQueued) {
        _rerunQueued = false;
        unawaited(syncNow());
      }
    }
  }

  Future<void> dispose() async {
    _debounceTimer?.cancel();
    _cancelRetry();
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    await _statusController.close();
  }

  // --------------------------------------------------------------- internals

  Future<void> _pullUntilCaughtUp() async {
    for (int pageIndex = 0; pageIndex < maxPullPagesPerRun; pageIndex++) {
      final int since = await _store.readCursor();
      final RemotePullPage page = await _transport.pull(
        since: since,
        limit: 200,
      );
      // 事务内应用所有变更并推进 cursor；中途失败则整页回滚。
      await _store.applyPullPage(page);
      if (page.nextCursor <= since && page.changes.isEmpty) return;
      if (!page.hasMore) return;
    }
  }

  Future<void> _pushPending() async {
    await _store.normalizeDefaultCalendars();
    for (int round = 0; round < maxPushRounds; round++) {
      final List<PendingChange> ops = await _store.pendingChanges(
        limit: batchSize,
      );
      if (ops.isEmpty) return;

      final RemotePushResult result = await _transport.push(
        deviceId: _deviceId,
        ops: ops
            .map(
              (PendingChange op) => RemoteOp(
                clientOpId: op.clientOpId,
                entity: op.entity,
                kind: op.kind,
                id: op.entityId,
                baseRev: op.baseRev,
                clientUpdatedAt: op.clientUpdatedAt,
                data: op.payload,
              ),
            )
            .toList(growable: false),
        atomic: false,
      );

      final Map<String, RemoteOpResult> byOpId = <String, RemoteOpResult>{
        for (final RemoteOpResult opResult in result.results)
          opResult.clientOpId: opResult,
      };

      bool anyLocalWins = false;
      for (final PendingChange op in ops) {
        final RemoteOpResult? opResult = byOpId[op.clientOpId];
        if (opResult == null) continue;
        switch (opResult.status) {
          case RemoteOpStatus.applied:
          case RemoteOpStatus.duplicate:
            await _store.completeApplied(
              op,
              opResult.rev ?? opResult.currentRev ?? op.baseRev ?? 0,
            );
            break;
          case RemoteOpStatus.conflict:
            final ConflictOutcome outcome = await _store.resolveConflict(
              local: op,
              currentRev: opResult.currentRev,
              serverDocument: opResult.serverDocument,
            );
            if (outcome == ConflictOutcome.localWins) anyLocalWins = true;
            break;
          case RemoteOpStatus.rejected:
            lastRejectReason = opResult.reason;
            await _store.dropRejected(op);
            break;
        }
      }

      if (anyLocalWins) continue;
      if (ops.length < batchSize) return;
      if (result.results.isEmpty) return;
    }
  }

  Future<void> _recoverFromCursorTooOld() async {
    // 服务端 change_log 过了保留期：清掉已同步的行，from cursor=0 全量重拉。
    // 本地 pending 行与 outbox 保留，重拉后再 push（pull 不会覆盖 pending）。
    await _store.resetForFullResync();
    try {
      await _pullUntilCaughtUp();
      await _pushPending();
      final int at = _now();
      await _store.db.writeMeta('lastSyncAt', '$at');
      _emit(SyncStatusSynced(at));
    } on SyncHttpException catch (error) {
      _scheduleRetry(_describe(error));
    }
  }

  void _scheduleRetry(String message) {
    final Duration delay = _backoff.delayForAttempt(_attempt);
    _attempt = (_attempt + 1).clamp(0, 16);
    final int retryAt = _now() + delay.inMilliseconds;
    _emit(SyncStatusError(message, retryAt: retryAt));
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      unawaited(syncNow());
    });
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _emit(SyncStatus status) {
    _status = status;
    if (!_statusController.isClosed) _statusController.add(status);
  }

  String _describe(SyncHttpException error) {
    switch (error.code) {
      case 'unauthorized':
      case 'token_expired':
      case 'token_invalid':
      case 'token_revoked':
        return '登录已过期，请重新登录';
      case 'payload_too_large':
        return '请求体过大，已跳过一次同步';
      case 'rrule_rejected':
        return '重复规则被服务端拒绝';
      default:
        return '同步失败（${error.statusCode} ${error.code}）：${error.message}';
    }
  }
}
