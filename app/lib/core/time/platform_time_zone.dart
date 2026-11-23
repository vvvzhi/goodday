/// 设备当前时区。
///
/// Flutter 没有内置 IANA 时区查询，账号的 `defaultTimezone` 又要等登录流程。
/// 这里把设备的 UTC 偏移（整小时）映射成 IANA 的 `Etc/GMT±N`：
/// * `Etc/GMT-8` = UTC+8（IANA 的符号与直觉相反）；
/// * 半小时/45 分钟偏移（如印度 +05:30）无法用 Etc/GMT 表达，回退 UTC；
/// * 登录后由账号设置覆盖，见 `appTimeZoneProvider`。
String platformDefaultTimeZone() {
  final Duration offset = DateTime.now().timeZoneOffset;
  if (offset == Duration.zero) return 'UTC';
  if (offset.inMinutes % 60 != 0) return 'UTC';
  final int hours = offset.inMinutes ~/ 60;
  final String sign = hours > 0 ? '-' : '+';
  return 'Etc/GMT$sign${hours.abs()}';
}
