# GoodDay 打包与发布

两端构建、签名、安装与 Cloudflare 部署的完整步骤。契约（字段）只改 `openapi.yaml`，
本文只讲“怎么产出可安装的产物”。

- 客户端：`app/`（Flutter 3.50 / Dart 3.14）
- 后端：`backend/`（Cloudflare Worker + D1 + KV，wrangler 3.99）
- 每次改动后必须通过（见 §5 检查清单）：`flutter analyze`、`flutter test`、`wrangler types`

---

## 1. 版本号规则

| 位置 | 字段 | 规则 |
| --- | --- | --- |
| `app/pubspec.yaml` | `version: 0.1.0+1` | `X.Y.Z` = versionName，`+N` = versionCode |
| Android | `versionName` / `versionCode` | 直接取 `pubspec.yaml`；**versionCode 必须严格递增** |
| Windows 绿色版 | 无（文件名不带版本） | exe 资源里的版本由 `pubspec.yaml` 的 `version` 经 CMake 注入 `Runner.rc` 的 `FLUTTER_VERSION` |
| MSIX | `msix_config.msix_version` | 四段 `Major.Minor.Build.Revision`，如 `1.0.0.0`；**必须 ≥ 已安装版本**，否则安装被拒（`0x80073CFB`） |

发布时同步三处：

```yaml
# app/pubspec.yaml
version: 0.2.0+2        # versionCode 从 1 加到 2
```

```yaml
# app/pubspec.yaml -> msix_config
msix_version: 1.0.1.0   # 与上一条一起改；MSIX 只读这个字段
```

约定：MSIX 用 `1.<pubspec 的 minor>.<pubspec 的 patch>.<build>`，
`msix_version` 的第 1 段固定为 `1`（Windows 对 `0.x` 版本的兼容性差）。

---

## 2. Android

### 2.1 一次性：生成签名密钥（密钥不入库）

```powershell
# 在 app/android 下执行；goodday-release.jks 与 key.properties 都已被 .gitignore 忽略
keytool -genkeypair -v -keystore goodday-release.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias goodday `
  -dname "CN=GoodDay, OU=Mobile, O=GoodDay, L=Shanghai, ST=Shanghai, C=CN"
```

> 密钥文件、口令、`key.properties` **禁止提交**（`android/.gitignore` 已覆盖
> `key.properties`、`**/*.jks`、`**/*.keystore`）。丢了密钥就无法给已安装用户升级，
> 请离线备份。

### 2.2 配置签名：`key.properties` 或环境变量

复制模板：

```powershell
Copy-Item app\android\key.properties.example app\android\key.properties
```

`app/android/key.properties`：

```properties
storeFile=goodday-release.jks
storePassword=******
keyAlias=goodday
keyPassword=******
```

- `storeFile` 的相对路径以 `app/android/app` 为基准（也可写绝对路径）。
- CI 里可以不落文件，改用环境变量（同名项**优先于** `key.properties`）：

| 环境变量 | 对应字段 |
| --- | --- |
| `GOODDAY_KEYSTORE_PATH` | `storeFile` |
| `GOODDAY_STORE_PASSWORD` | `storePassword` |
| `GOODDAY_KEY_ALIAS` | `keyAlias` |
| `GOODDAY_KEY_PASSWORD` | `keyPassword` |

四项缺任意一项时自动回落到 **debug 签名**（`flutter run --release` 仍可用），
`flutter build appbundle --release` 也能成功，但产物**不能上架**。发布前请确认日志里
没有走 debug 签名。

### 2.3 产出 AAB 与 APK

```powershell
cd app
flutter pub get
flutter build appbundle --release
flutter build apk --release
# 可选：按 ABI 拆分，体积更小
flutter build apk --release --split-per-abi
```

产物：

```
app/build/app/outputs/bundle/release/app-release.aab     # 上架 Google Play
app/build/app/outputs/flutter-apk/app-release.apk        # 直接分发
app/build/app/outputs/flutter-apk/app-<abi>-release.apk  # --split-per-abi
```

校验签名：

```powershell
& "$env:JAVA_HOME\bin\keytool.exe" -printcert -jarfile app\build\app\outputs\flutter-apk\app-release.apk
```

校验 AAB（**注意**：`aapt2 dump xmltree/badging` 与 `apkanalyzer manifest print`
都只能读 APK，喂 AAB 会报 `could not identify format of APK` / `NoSuchFileException`；
AAB 要用 bundletool，或 `jarsigner` 验签）：

```powershell
$aab = "app\build\app\outputs\bundle\release\app-release.aab"

# 1) 清单：包名 / sdk / 权限 / 组件
#    bundletool 的可执行包没有 Main-Class，Maven 上也没有 bundletool-all 坐标，
#    只能从 GitHub Releases 取（本机走 ghfast.top 镜像）
$bt = "$env:TEMP\bundletool-all.jar"
Invoke-WebRequest "https://ghfast.top/https://github.com/google/bundletool/releases/download/1.18.3/bundletool-all-1.18.3.jar" -OutFile $bt
java -jar $bt dump manifest --bundle=$aab

# 2) 验签（自签名无时间戳时 jarsigner 仍应退出 0）
& "$env:JAVA_HOME\bin\jarsigner.exe" -verify -verbose $aab

# 3) 三 ABI 的 .so 都在
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path $aab))
$zip.Entries | Where-Object { $_.FullName -like 'base/lib/*' } | Select-Object FullName, Length
$zip.Dispose()
```

实测记录（同一台 Windows Server 2022，`flutter build appbundle --release`）：

| 检查项 | 结果 |
| --- | --- |
| 构建 | `bundleRelease` 成功，86.5 s，产物 **62.2 MB** |
| 清单（bundletool） | `package=com.goodday.goodday`、`versionCode=1`、`versionName=0.1.0`、`minSdkVersion=24`、`targetSdkVersion=35`、`compileSdkVersion=37` |
| 权限 | `POST_NOTIFICATIONS`、`SCHEDULE_EXACT_ALARM`、`RECEIVE_BOOT_COMPLETED`、`VIBRATE`、`WAKE_LOCK`、`ACCESS_NETWORK_STATE`、`FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_SHORT_SERVICE` |
| 签名 | `jarsigner -verify` 退出码 0，`META-INF/ANDROIDD.SF/.RSA/MANIFEST.MF` 齐全（无 `key.properties` 时回落 debug 证书，有效期至 2056-11-13） |
| ABI | `arm64-v8a`、`armeabi-v7a`、`x86_64`，各含 `libapp.so`（AOT）+ `libflutter.so` + `libsqlite3.so` + `libdartjni.so` |
| 结构 | `BundleConfig.pb`、`base/manifest/AndroidManifest.xml`、`base/resources.pb` |
| 通知图标 | `base/resources.pb` 里 `ic_stat_goodday` **存在**（release 收缩没删掉） |

安装到设备：

```powershell
adb install -r app\build\app\outputs\flutter-apk\app-release.apk
```

### 2.4 SDK 与系统行为

| 项 | 值 | 位置 |
| --- | --- | --- |
| `minSdk` | 24（Android 7.0；取 `flutter.minSdkVersion` 默认值，未写死） | `app/android/app/build.gradle.kts` |
| `targetSdk` | 35（Android 15） | 同上 |
| 返回键 | `PopScope` 逐级关闭（编辑面板 → 搜索 → 退出） | `lib/features/shell/calendar_shell.dart` |
| 预测性返回 | `android:enableOnBackInvokedCallback="true"` | `app/android/app/src/main/AndroidManifest.xml` |
| 状态栏 | 透明底 + 图标明暗随主题（`AnnotatedRegion`） | `lib/app.dart`、`lib/app_theme.dart` |
| 启动页 | `launch_background.xml`；Android 12+ 用 `windowSplashScreenBackground/AnimatedIcon` | `res/drawable*`、`res/values*/styles.xml` |
| 图标 | 自适应图标（Android 8+）用 `ic_launcher.xml` + 前景 PNG | `res/mipmap-anydpi-v26/`、`res/mipmap-*/` |

状态栏与启动页的颜色都读 `res/values/colors.xml` 与 `res/values-night/colors.xml`，
改动品牌色时两边一起改。

---

## 3. Windows

### 3.1 环境要求

- Windows 10 1809+ / Windows 11
- Visual Studio 2022（“使用 C++ 的桌面开发” + Windows 10/11 SDK）
- 首次构建前：`flutter doctor` 的 Windows 一项必须是 ✓

### 3.2 绿色版（免安装目录）

```powershell
cd app
flutter build windows --release
```

产物在 `app\build\windows\x64\runner\Release\`，整个目录可打包成 zip 分发。
运行 `goodday.exe` 即可，无需安装。

### 3.3 MSIX 安装包

配置在 `app/pubspec.yaml` 的 `msix_config`：

| 配置 | 值 | 说明 |
| --- | --- | --- |
| `identity_name` | `com.goodday.goodday` | 包标识；升级时必须保持不变 |
| `publisher` | `CN=GoodDay` | **必须与签名证书的 Subject 完全一致**；只在显式传了 `--certificate-path` 时生效（不给证书时会被测试证书的 Subject 覆盖，见下） |
| `publisher_display_name` | `GoodDay` | 控制面板里显示的名称 |
| `display_name` | `GoodDay` | 开始菜单里显示的名称 |
| `msix_version` | `1.1.0.1` | 见 §1 版本号规则（当前 `0.1.0+1` → `1.1.0.1`） |
| `logo_path` | `windows/runner/resources/app_icon.png` | 1024px PNG，由 msix 生成 44/50/150/310 等各尺寸；**别指向 .ico**（`image` 包只会取到最小帧） |
| `trim_logo` | `false` | 保留图标自带的留白，避免贴边 |
| `startup_task` | `task_id: GoodDay` / `enabled: false` | 开机自启默认关闭 |

应用图标（Windows 托盘、MSIX、Android 启动器）当前是随仓库提供的一套占位图标
（蓝底日历，品牌色 `#2F6FEB`）。要换成正式素材，替换这三处即可，无需改配置：

| 平台 | 文件 |
| --- | --- |
| Windows exe / 托盘 | `app/windows/runner/resources/app_icon.ico`（16–256 多尺寸）与 `app/assets/tray_icon.ico`（同图） |
| MSIX | `app/windows/runner/resources/app_icon.png`（1024px；由它生成 MSIX 各尺寸图标） |
| Android | `app/android/app/src/main/res/mipmap-*/ic_launcher.png`、`mipmap-*/ic_launcher_foreground.png`、`mipmap-anydpi-v26/ic_launcher.xml` |
| Android 启动页 | `app/android/app/src/main/res/mipmap-*/splash_icon.png`（必须是 PNG，启动窗口用 `<bitmap>` 引用） |

`ic_launcher_foreground.png` 是自适应图标的前景层：内容要留在画布中央 72/108 的
安全区内，底色由 `values/colors.xml` 的 `goodday_icon_background` 提供。

创建自签名证书（内部分发用；上架 Microsoft Store 请换正式证书）：

```powershell
$cert = New-SelfSignedCertificate -Type Custom -Subject "CN=GoodDay" `
  -KeyUsage DigitalSignature -FriendlyName "GoodDay Self-Signed" `
  -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3")

$pwd = ConvertTo-SecureString -String "<证书口令>" -Force -AsPlainText
Export-PfxCertificate -Cert $cert -FilePath goodday-signing.pfx -Password $pwd
Export-Certificate -Cert $cert -FilePath goodday-signing.cer
```

打包（会把 `flutter build windows --release` 一起跑掉）：

```powershell
cd app
dart run msix:create `
  --certificate-path ..\goodday-signing.pfx `
  --certificate-password <证书口令>

# 只重新打包（不重跑 flutter build windows，改配置后复验用，约 8 秒）
dart run msix:create --build-windows false `
  --certificate-path ..\goodday-signing.pfx `
  --certificate-password <证书口令>
```

产物：`app\build\windows\x64\runner\Release\goodday.msix`

> **不给 `--certificate-path` 会发生什么**：msix 会回落到它自带的测试证书
> （`test_certificate.pfx`），并把清单里的 `Publisher` **直接改写成那张证书的
> Subject**（`CN=Msix Testing, O=Msix Testing Corporation, S=Some-State, C=US`），
> `msix_config.publisher` 被忽略。这样打出来的包只能本机试装：Publisher 与
> `CN=GoodDay` 不同，日后换成正式证书签名会被系统当成**另一个应用**，无法覆盖升级。
> 判断方法：解包看 `AppxManifest.xml` 的 `<Identity Publisher=...>`。

校验产物（不用装）：

```powershell
$msix = "app\build\windows\x64\runner\Release\goodday.msix"
$st = "C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\signtool.exe"

# 签名/时间戳（证书未受信任时会报 0x800B0109，那是预期；信任后再验应为退 0）
& $st verify /pa /v $msix

# 清单 identity / 版本 / startupTask / capabilities
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path $msix))
$e = $zip.Entries | Where-Object { $_.FullName -eq 'AppxManifest.xml' }
(New-Object System.IO.StreamReader($e.Open())).ReadToEnd() -split '><' |
  Select-String 'Identity|StartupTask|Capability Name|TargetDeviceFamily'
$zip.Dispose()
```

实测记录（Windows Server 2022 + Flutter 3.50.0 + msix 3.18.0）：

| 检查项 | 结果 |
| --- | --- |
| 打包 | `dart run msix:create` 成功，`goodday.msix` **14.72 MB**（124 个条目，解压后 34.31 MB） |
| identity | `Name=com.goodday.goodday` / `Version=1.1.0.1` / `Publisher=CN=GoodDay` / `x64` |
| 签名 | `CN=GoodDay` 自签名 + DigiCert 时间戳；证书受信任后 `signtool verify /pa` **退出码 0** |
| 清单 | `startupTask TaskId=GoodDay Enabled=false`、`internetClient` + `runFullTrust`、`Windows.Desktop MinVersion=10.0.17763.0` |
| 资源 | `Images/` 下 82 张各尺寸图标（含 14 张 `Square44x44Logo.altform-unplated_*`）、5 个 `resources*.pri`、`[Content_Types].xml`、`AppxBlockMap.xml`、`AppxSignature.p7x` 齐全 |
| 安装 | `Add-AppxPackage` 成功，`Get-AppxPackage` 显示 `1.1.0.1 / X64 / Status=Ok`，`C:\Program Files\WindowsApps\com.goodday.goodday_1.1.0.1_x64__<hash>` 共 123 个文件 |
| 启动 | 从开始菜单入口 `shell:AppsFolder\<FamilyName>!goodday` 拉起，进程常驻（工作集 ≈ 214 MB） |
| 卸载 | `Remove-AppxPackage` 干净移除（`stillInstalled=False`） |

> 验证时用的自签名证书临时装进了 `LocalMachine\Root` / `TrustedPeople` 和
> `CurrentUser\TrustedPeople`，验证完已全部删除（`CN=GoodDay` 残留 0 张），
> 安装产生的 `%LOCALAPPDATA%\Packages\com.goodday.goodday_*` 也一并清掉了。

安装：

```powershell
# 1) 先信任证书（需要管理员；CurrentUser\TrustedPeople 也够用）
Import-Certificate -FilePath goodday-signing.cer -CertStoreLocation Cert:\LocalMachine\Root
Import-Certificate -FilePath goodday-signing.cer -CertStoreLocation Cert:\LocalMachine\TrustedPeople

# 2) 安装 / 升级（同 identity_name + 更高版本 = 覆盖升级，用户数据保留在 %LOCALAPPDATA%）
Add-AppxPackage -Path app\build\windows\x64\runner\Release\goodday.msix
```

> 自签名根证书进 `LocalMachine\Root` 需要管理员，`CurrentUser\Root` 在非交互会话里
> 会被拒（`Import-Certificate` 报“该操作中不允许使用 UI”），所以要么用管理员，
> 要么只装到 `TrustedPeople` 再配开发者模式。

常见错误：

| 错误码 | 原因 |
| --- | --- |
| `0x800B0109` | 证书没被信任：缺 Trusted Root / TrustedPeople |
| `0x80073CF3` | Publisher 与证书 Subject 不一致（或没签名） |
| `0x80073CFB` | 同一版本已经装过：先卸载或把 `msix_version` 调高 |
| `0x80073D06` | 要安装的版本低于已安装版本：`msix_version` 必须递增 |
| `0x80073D02` | 应用正在运行，先退出托盘里的 GoodDay |

### 3.4 Windows 运行时行为

- **最小窗口 1000×700**（`window_manager.setMinimumSize`），三栏布局不被挤压。
- **托盘菜单**：显示主窗口 / 今天 / 快速新建 / 退出。
- **关闭按钮**：默认收进托盘（进程继续跑，提醒照常触发）；设置页可改为直接退出。
  最小化在“收进托盘”模式下同样隐藏窗口。
- **开机自启**：默认关闭，设置页可打开。
  - 绿色版：写 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\GoodDay`
    （`win32_registry` 直接操作注册表，未用 `launch_at_startup`，原因见
    `lib/core/desktop/windows_host.dart` 注释）。
  - MSIX 版：打包应用对该键的写入会被注册表虚拟化，因此改用清单里的
    `startupTask`（默认 `Enabled=false`）。请在「Windows 设置 → 应用 → 启动」
    里打开；设置页在这种安装形态下会禁用该开关并给出提示。
- **全局快捷键 `Ctrl + Alt + N`**：独立 isolate 跑 `RegisterHotKey` + 消息泵，
  窗口在托盘里也能唤起快速新建。注册失败（被别的程序占用）只记日志，不影响启动。

---

## 4. Cloudflare 后端部署

前提：`npm i -g wrangler`（或直接用 `backend/node_modules/.bin/wrangler`），并
`wrangler login`。

### 4.1 创建资源（只需一次）

```powershell
cd backend
npx wrangler d1 create goodday-prod      # 把 database_id 填进 wrangler.toml [env.production]
npx wrangler kv namespace create KV      # 把 id 填进 wrangler.toml [env.production]
npx wrangler secret put JWT_SECRET --env production
```

`JWT_SECRET` 必须是 ≥32 字节的随机串（`openssl rand -base64 48`）。
生产环境的 `CORS_ORIGINS` 要列全客户端来源。

### 4.2 应用数据库迁移

```powershell
cd backend
# 本地
npm run db:migrate:local

# 生产
npm run db:migrate:prod
# 等价于：npx wrangler d1 migrations apply goodday-prod --remote --env production
```

迁移按文件名顺序执行，已在 `_cf_METADATA` 里登记过的不会重跑；发布前务必先跑迁移，
再部署 Worker（代码依赖最新表结构）。

### 4.3 部署

```powershell
cd backend
npm run typecheck      # tsc --noEmit
npm test               # vitest
npm run types          # wrangler types（会更新 worker-configuration.d.ts）
npm run deploy         # wrangler deploy --env production
```

部署后用生产域名自检：

```powershell
Invoke-RestMethod https://<worker 域名>/v1/health
```

### 4.4 客户端指向自建服务器

两种方式（前者优先）：

```powershell
# 编译期
flutter build apk --release --dart-define=GOODDAY_API_BASE_URL=https://<worker 域名>
```

或在应用「设置 → 服务器 → 服务器地址」里填写，保存后重启应用生效。

---

## 5. 发布检查清单

```powershell
# 客户端
cd app
flutter pub get
flutter analyze                 # 必须 0 issue
flutter test                    # 必须全绿
flutter build appbundle --release
flutter build apk --release
dart run msix:create --certificate-path ..\goodday-signing.pfx --certificate-password <口令>

# 后端
cd ..\backend
npm run typecheck
npm test
npm run types                   # 不应产生 diff
npm run db:migrate:prod
npm run deploy
```

- [ ] `pubspec.yaml` 的 `version` 与 `msix_version` 都已递增
- [ ] 签名用的是 release keystore（不是 debug 回落）
- [ ] MSIX 清单里的 `Publisher` 与 `msix_config.publisher` 一致（不一致说明漏了 `--certificate-path`，回落到了测试证书）
- [ ] `key.properties`、`*.jks`、`*.pfx`、`*.cer` 没有出现在提交里
- [ ] `JWT_SECRET` 只在 `wrangler secret` 里，不在 `wrangler.toml`
- [ ] 生产 `CORS_ORIGINS` 与实际域名一致
- [ ] 安装包在干净机器上能装（证书已信任 / versionCode 高于上一版）
