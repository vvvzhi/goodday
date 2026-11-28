import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/account_isolation.dart';
import '../../core/auth/auth_service.dart';
import '../../core/bootstrap.dart';
import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';

/// 登录 / 注册页。
///
/// 成功后会：
/// 1. 把服务器地址与设备名写回本机设置；
/// 2. 首次登录时采用账号的默认时区；
/// 3. 更新 `authSessionProvider`，由 `main()` 的监听器启动同步引擎。
///
/// 页面自身不直接创建 `Dio`，网络细节都在 [AuthService] 里。
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  /// 打开登录页；返回是否登录成功。
  static Future<bool> show(BuildContext context) async {
    final bool? result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const LoginPage(),
      ),
    );
    return result ?? false;
  }

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

enum _AuthMode { login, register }

class _LoginPageState extends ConsumerState<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _server;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _deviceName;

  _AuthMode _mode = _AuthMode.login;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _serverLocked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final AppSettings settings = ref.read(appSettingsProvider);
    final String envUrl = normalizeBaseUrl(envApiBaseUrl);
    _serverLocked = envUrl.isNotEmpty;
    final String configured = normalizeBaseUrl(
      ref.read(serverConfigProvider).baseUrl,
    );
    _server = TextEditingController(
      text: _serverLocked
          ? envUrl
          : configured.isNotEmpty
          ? configured
          : normalizeBaseUrl(settings.serverBaseUrl),
    );
    _email = TextEditingController();
    _password = TextEditingController();
    _deviceName = TextEditingController(
      text: settings.deviceName.isNotEmpty
          ? settings.deviceName
          : defaultDeviceName(),
    );
  }

  @override
  void dispose() {
    _server.dispose();
    _email.dispose();
    _password.dispose();
    _deviceName.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- submit

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final String baseUrl = _serverLocked
        ? normalizeBaseUrl(envApiBaseUrl)
        : normalizeBaseUrl(_server.text);
    final String email = _email.text.trim();
    final String password = _password.text;
    final String deviceName = _deviceName.text.trim();
    final AuthService auth = ref.read(authServiceProvider);

    try {
      final AuthResult result = _mode == _AuthMode.register
          ? await auth.register(
              baseUrl: baseUrl,
              email: email,
              password: password,
              deviceName: deviceName,
              defaultTimezone: ref.read(appTimeZoneProvider),
            )
          : await auth.login(
              baseUrl: baseUrl,
              email: email,
              password: password,
              deviceName: deviceName,
            );

      // 换账号：本地库与同步游标是单账号的，必须先把上一个账号的数据清干净，
      // 否则旧 outbox 会被推到新账号，旧日程也会混进新账号的视图。
      final AppSettings before = ref.read(appSettingsProvider);
      if (AccountIsolation.needsWipe(
        lastUserId: before.lastUserId,
        userId: result.user.id,
      )) {
        final bool ok = await _confirmWipe(
          previousUserId: before.lastUserId,
          email: result.user.email,
        );
        if (!ok) {
          // 用户放弃换账号：把刚拿到的令牌清掉，回到原来的登录态。
          await ref.read(tokenStoreProvider).clear();
          if (mounted) setState(() => _busy = false);
          return;
        }
        try {
          await AccountIsolation(ref.read(appDatabaseProvider)).wipe();
        } on Object catch (error) {
          await ref.read(tokenStoreProvider).clear();
          throw AuthFailure('清理本机旧账号数据失败，已取消登录：$error');
        }
        await ensureDefaultCalendar(ref.read);
      }

      ref.read(serverConfigProvider).baseUrl = baseUrl;
      final AppSettingsController settings = ref.read(
        appSettingsProvider.notifier,
      );
      await settings.setServerBaseUrl(baseUrl);
      if (ref.read(appSettingsProvider).deviceName != deviceName) {
        await settings.setDeviceName(deviceName);
      }
      await settings.setLastUserId(result.user.id);
      final String accountTimeZone = result.user.defaultTimezone;
      if (ref.read(appSettingsProvider).timeZone.isEmpty &&
          accountTimeZone.isNotEmpty) {
        await settings.setTimeZone(accountTimeZone);
        ref.read(appTimeZoneProvider.notifier).update(accountTimeZone);
      }
      // 最后再置登录态：`main()` 的监听器会在这时启动同步引擎。
      ref.read(authSessionProvider.notifier).setSession(result.session);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object catch (error) {
      if (mounted) setState(() => _error = '登录失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 换账号确认：必须用户明确点「清空并登录」，默认不删。
  Future<bool> _confirmWipe({
    required String previousUserId,
    required String email,
  }) async {
    if (!mounted) return false;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('切换到另一个账号'),
        content: Text(
          '这台设备上还留着另一个账号的数据（$previousUserId）。\n\n'
          '本地库只保存一个账号的日程，登录 $email 之前必须先清空本机数据；'
          '还没同步上去的改动会一起丢弃。原账号的数据在服务器上不受影响，'
          '以后重新登录该账号会重新同步回来。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空并登录'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool registering = _mode == _AuthMode.register;

    return Scaffold(
      appBar: AppBar(title: const Text('登录')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: <Widget>[
                Icon(
                  Icons.calendar_month,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  registering ? '创建账号并绑定这台设备' : '登录已有账号',
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '登录后日程会在本机的 Windows / Android 设备之间同步；不登录则保持纯本地模式。',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SegmentedButton<_AuthMode>(
                  segments: const <ButtonSegment<_AuthMode>>[
                    ButtonSegment<_AuthMode>(
                      value: _AuthMode.login,
                      label: Text('登录'),
                      icon: Icon(Icons.login),
                    ),
                    ButtonSegment<_AuthMode>(
                      value: _AuthMode.register,
                      label: Text('注册'),
                      icon: Icon(Icons.person_add_alt_1),
                    ),
                  ],
                  selected: <_AuthMode>{_mode},
                  onSelectionChanged: _busy
                      ? null
                      : (Set<_AuthMode> selection) {
                          setState(() {
                            _mode = selection.first;
                            _error = null;
                          });
                        },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _server,
                  enabled: !_busy && !_serverLocked,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: '服务器地址',
                    hintText: 'https://goodday.example.com',
                    helperText: _serverLocked
                        ? '由编译期 GOODDAY_API_BASE_URL 指定'
                        : null,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.dns_outlined),
                  ),
                  validator: _validateServer,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '邮箱',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                  validator: _validateEmail,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: '密码',
                    helperText: registering ? '至少 8 位字符' : null,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                      onPressed: _busy
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _deviceName,
                  enabled: !_busy,
                  maxLength: 64,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: '设备名称',
                    helperText: '用于在其他设备上识别这台机器',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.computer_outlined),
                  ),
                  validator: _validateDeviceName,
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(registering ? '注册并登录' : '登录'),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '同一账号最多同时登录 3 台设备，超出时会优先替换同平台最久未使用的设备。',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- validation

  String? _validateServer(String? value) {
    final String url = normalizeBaseUrl(value ?? '');
    if (url.isEmpty) return '请填写服务器地址';
    final Uri? uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return '地址需以 http:// 或 https:// 开头';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final String email = (value ?? '').trim();
    if (email.isEmpty) return '请填写邮箱';
    final int at = email.indexOf('@');
    if (at <= 0 || at == email.length - 1 || email.contains(' ')) {
      return '邮箱格式不正确';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final String password = value ?? '';
    if (password.isEmpty) return '请填写密码';
    if (_mode == _AuthMode.register && password.length < 8) {
      return '密码至少 8 位';
    }
    if (password.length > 128) return '密码最多 128 位';
    return null;
  }

  String? _validateDeviceName(String? value) {
    final String name = (value ?? '').trim();
    if (name.isEmpty) return '请填写设备名称';
    if (name.length > 64) return '设备名称最多 64 个字符';
    return null;
  }
}

/// 设备默认名称：Windows 取主机名，Android 用「我的手机」。
String defaultDeviceName() {
  if (Platform.isWindows) {
    final String host = Platform.localHostname.trim();
    if (host.isNotEmpty && host.toLowerCase() != 'localhost') {
      return host.length <= 64 ? host : host.substring(0, 64);
    }
    return '我的电脑';
  }
  if (Platform.isAndroid) return '我的手机';
  return 'GoodDay';
}
