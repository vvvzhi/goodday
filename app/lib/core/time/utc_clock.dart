/// 可注入的时钟：测试里替换成固定值，避免依赖真实时间。
typedef UtcNow = int Function();

/// 当前时刻的 UTC 毫秒。
int systemUtcNow() => DateTime.now().toUtc().millisecondsSinceEpoch;

/// 用于测试的固定时钟。
UtcNow fixedUtcNow(int millis) =>
    () => millis;
