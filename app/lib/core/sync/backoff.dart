import 'dart:math' as math;

/// 指数退避：1s → 2s → 4s → 8s → … 上限 [maxDelay]。
///
/// 离线时**不重试**（由 [SyncEngine] 判断），退避只用于“在线但失败”。
class ExponentialBackoff {
  const ExponentialBackoff({
    this.initialDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 60),
    this.multiplier = 2,
  }) : assert(multiplier >= 2);

  final Duration initialDelay;
  final Duration maxDelay;
  final int multiplier;

  /// `attempt` 从 0 开始：0 → [initialDelay]，1 → ×[multiplier]，到 [maxDelay] 封顶。
  Duration delayForAttempt(int attempt) {
    final int safeAttempt = math.max(0, attempt);
    final double factor = math.pow(multiplier, safeAttempt).toDouble();
    final int millis = (initialDelay.inMilliseconds * factor)
        .clamp(0, maxDelay.inMilliseconds)
        .toInt();
    return Duration(milliseconds: millis);
  }
}
