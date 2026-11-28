# GoodDay 客户端

单用户日程应用的 Flutter 客户端：本地优先（SQLite）+ 可选远端同步（`/v1/sync`），
包含月/周/日/列表四种视图、事件编辑器、三栏/单栏响应式布局与桌面快捷键。

打包、签名与部署（Android AAB/APK、Windows 绿色版与 MSIX、Cloudflare）见
仓库根目录的 [`../BUILD.md`](../BUILD.md)。

```
app/
├─ lib/
│  ├─ api/                生成客户端（openapi_generator 产出，禁止手改）
│  │  └─ generated/       Dart 包 goodday_api（dio + json_serializable）
│  ├─ domain/             手写领域模型（与 DTO 互转、无同步元数据）
│  ├─ core/
│  │  ├─ db/              Drift 表、索引、LocalStore（本地写 + outbox + pull 应用 + 冲突解决）
│  │  ├─ sync/            同步引擎：触发/退避/游标/冲突判定/连通性
│  │  ├─ calendar/        RRULE + override 的内存展开
│  │  ├─ repositories/    业务门面（日历/标签/事件）
│  │  ├─ time/            IANA 时区、展示格式化、可注入时钟、CivilDates
│  │  ├─ auth/            登录/注册/刷新/登出（AuthService）+ 本机登录态（flutter_secure_storage）
│  │  ├─ export/          ICS 导出（RFC 5545）
│  │  ├─ settings/        本地设置（app_settings.json + Controller）
│  │  ├─ reminders/       本地提醒：计划 / diff / 清单 / 通知网关 / 权限 / 调度器
│  │  ├─ desktop/         Windows 托盘 / 最小尺寸 / 开机自启 / 全局快捷键
│  │  ├─ bootstrap.dart   启动时保证默认日历
│  │  └─ providers.dart   Riverpod 装配
│  ├─ features/
│  │  ├─ state/           视图状态（模式/锚点/搜索/筛选）与事件流
│  │  ├─ common/          颜色、空状态、错误重试、骨架屏、事件行
│  │  ├─ month/           月视图（6×7 网格 + 跨天分栏）
│  │  ├─ timeline/        周/日视图（0–24 时间轴 + 重叠分栏）
│  │  ├─ agenda/          列表视图（按日分组 + 搜索）
│  │  ├─ editor/          新建/编辑面板、重复规则、提醒、删除确认
│  │  ├─ auth/            登录 / 注册页（服务器地址、邮箱密码、设备名）
│  │  ├─ settings/        设置页 + 提醒诊断面板
│  │  └─ shell/           外壳：工具栏、三栏、底部导航、同步状态条、迷你月历
│  ├─ app.dart            应用根组件（主题 + 中文 locale）
│  └─ main.dart           启动装配（时区、同步开关、默认日历）
├─ test/                  单元测试 + UI 冒烟测试
└─ tool/openapi_gen/      独立生成器包（避免 analyzer 版本冲突）
```

## 界面与交互

### 布局

| 宽度 | 结构 |
| --- | --- |
| `> 900`（桌面/平板横屏） | 三栏：侧边迷你月历 + 日历筛选 / 主视图 / 详情面板（编辑时切换成表单） |
| `<= 900`（手机） | 单栏：顶部工具栏 + 主视图 + 底部导航；编辑器为底部弹层（`showModalBottomSheet`） |

顶部固定一条**同步状态条**：`本地模式（未登录）/ 离线 / 同步中 / 已同步 HH:mm / 错误 + 立即重试`。

### 视图

* **月**：固定 6 行 × 7 列（周一起始）。跨天事件按周裁剪后横跨多格，同一天的事件按
  “开始列 → 跨度”贪心分栏，行高不够时折成 `+N`。
* **周**：7 天 × 0–24 小时时间轴，全天事件固定在顶部（最多 2 条 + `+N`）；
  重叠事件按 cluster 贪心分栏，每栏等宽。
* **日**：单日时间轴 + 当前时间红线（红点在当天列首）。
* **列表**：按开始日分组（全天在前），显示 `周X YYYY-MM-DD`、条数与地点；
  搜索匹配标题 / 备注 / 地点，同时受日历筛选影响。

空状态、骨架屏、错误重试在四种视图中统一由 `features/common` 提供。

### 新建 / 编辑

* 点月格或时间轴空白 → 以该日（时间轴按小时）新建；点事件 → 编辑。
* 字段：标题、备注、地点、开始/结束（日期 + 时间选择器）、全天、日历、颜色、重复、提醒。
* **重复**：可视化“每天/每周/每月/每年 + 永不结束/指定日期/指定次数”，生成/解析 RRULE；
  `UNTIL` 按当地 23:59:59 写成 UTC，`COUNT` 与 `UNTIL` 互斥。
* **颜色**：契约没有 per-event color，颜色跟随日历，编辑器里显示色点并注明。
* **提醒**：只在本机调度，不走服务端推送。
* **删除/保存重复系列**：二次确认；重复系列的某一次会询问「仅此次 / 全部」。
* 时间编辑一律按 `appTimeZoneProvider` 的**墙上时间**，保存时经 `CivilDates` 写回
  UTC 毫秒 + IANA 时区。

### 快捷键（桌面）

| 键 | 行为 |
| --- | --- |
| `N` | 在锚点日 9:00 新建事件 |
| `T` | 回到今天 |
| `←` / `→` | 上一个 / 下一个（月 / 周 / 日 / 30 天，随视图变化） |
| `Esc` | 关闭编辑器 → 收起搜索 → 取消焦点 |

光标在文本输入框内时快捷键不生效；弹窗/底部弹层打开时也不生效。

### 可用性

* 所有时间展示都经过 `TimeFormatter`，日期换算集中在 `CivilDates`。
* 月格行高、事件条高度、时间轴刻度按 `MediaQuery.textScalerOf` 计算，支持 Android 系统字体缩放；
  迷你月历限制最大缩放 1.2，避免挤爆侧边栏。
* `SafeArea` + `PopScope`：Android 返回键先关编辑器、再收搜索，最后才退出。
* 事件数据走 drift 的 `tableUpdates` 流，本地写入 / 同步落库后视图自动刷新。

## 依赖（版本固定）

| 依赖 | 版本 | 用途 |
| --- | --- | --- |
| flutter | 3.50.0（Dart 3.14.0） | SDK |
| flutter_localizations | SDK | 中文日期/时间选择器 |
| drift | ^2.35.4 | 本地 SQLite ORM |
| drift_dev | ^2.35.3 | Drift 代码生成（dev） |
| sqlite3 | ^3.9.1 | Drift 原生实现 |
| dio | ^5.11.1 | HTTP（生成客户端使用） |
| flutter_riverpod | ^3.5.0 | 状态/依赖注入 |
| rrule | ^0.2.18 | RRULE 解析/展开 |
| timezone | ^0.11.2 | IANA 时区换算 |
| connectivity_plus | ^7.3.2 | 在线/离线判定 |
| flutter_secure_storage | ^11.2.0 | refresh token 存储 |
| uuid | ^4.6.0 | `clientOpId` / 实体 id（uuidv7） |
| path_provider | ^2.1.6 | DB 文件位置 |
| path | ^1.9.1 | 路径拼接 |
| collection | ^1.19.1 | 列表相等 |
| meta | ^1.16.0 | `@immutable` |
| flutter_local_notifications | ^23.0.2 | 本地通知 + `zonedSchedule`（Android / Windows） |
| flutter_timezone | ^5.1.1 | 读取设备 IANA 时区名 |
| workmanager | ^0.10.10 | Android 每 6 小时后台重算提醒窗口 |
| tray_manager | ^0.5.3 | Windows 托盘常驻 |
| window_manager | ^0.5.2 | Windows 关闭隐藏 / 显示窗口 |
| goodday_api（path: `lib/api/generated`） | 1.0.0 | 生成客户端 |
| build_runner | ^2.17.1 | 代码生成（dev） |
| flutter_lints | ^6.0.0 | lint（dev） |
| test | ^1.26.3 | 纯 Dart 测试（dev） |

Flutter 3.50 把 `package:flutter/material.dart` 标记为 deprecated（迁移目标
`package:material_ui` 尚未随 SDK 发布），`analysis_options.yaml` 因此全局忽略
`deprecated_member_use`，等 SDK 提供新包后再统一迁移。

`sqlite3 3.9` 的 native assets 默认从 GitHub Releases 下载预编译的 `sqlite3.dll`，
本机没有 GitHub 直连，会导致 `flutter test` / 构建直接失败。`app/pubspec.yaml` 因此声明了
`hooks.user_defines.sqlite3`：Windows 走系统自带的 `winsqlite3.dll`（Windows 10 1709+ 都有），
其他平台继续用官方预编译包。

## 代码生成

### 1) API 客户端（契约唯一来源 = 仓库根 `openapi.yaml`）

```powershell
# app/tool/openapi_gen 下
pwsh ./scripts/generate.ps1        # 复制 spec + dart run build_runner build
```

产出 `app/lib/api/generated`（Dart 包 `goodday_api`）。**禁止手改**，改契约必须先改
`openapi.yaml` 再重新生成。

脚本先复制 spec 到 `tool/openapi_gen/openapi.yaml`，因为 openapi-generator 的 swagger-parser
不认带 `..` 的 Windows 相对路径（会退化成 classpath 查找）；注解参数必须是编译期常量，
无法在运行时拼绝对路径。仓库根的 `openapi.yaml` 仍是唯一来源。

脚本随后还会做两件事：

1. 把生成包 `pubspec.yaml` 的 sdk 下限从 `3.5.0` 抬到 `3.8.0`：dart-dio 会输出 `?value`
   这类 null-aware 元素（Dart 3.8+），否则 json_serializable 的格式化阶段按 3.5 解析失败；
2. 在 `app/lib/api/generated` 里跑一遍 `dart pub get` + `dart run build_runner build`，
   生成 31 个 `.g.dart`（json_serializable + copy_with_extension）。

### 2) Drift

```powershell
# app 下
dart run build_runner build       # 生成 lib/core/db/database.g.dart
```

`app/build.yaml` 把 `lib/api/generated/**` 与 `tool/**` 从 app 的 build_runner 输入集合里排除：
前者是独立 Dart 包，后者是独立生成器包，让 drift_dev 去解析它们会撞上
`@CopyWith()` 无法解析 / `BuildStep` 已结束一类的噪声错误。`sources.include` 里必须保留
`$package$`，否则 build_runner 会警告“package does not include required sources”。

### 3) 生成代码的使用边界

`SyncTransport` 的实现（`lib/api/dio_sync_transport.dart`）直接用 dio 收发 JSON，**没有**走
生成的 `SyncApi`：`SyncOp.data` / `Change.data` 是按 `entity` 判别的 oneOf，dart-dio 的
json_serializable 模式会把它摊平成所有分支字段都 `required` 的 `SyncOpData`，
反序列化 calendar/tag 变更时必然缺字段抛异常。同步层本来只交换纯 JSON，
手写领域模型（`lib/domain`）负责与 JSON 互转；生成客户端仍是契约的可执行文档。

## 同步模型（与服务端契约对齐）

* **唯一通道是 `POST/GET /v1/sync`**；本地写先落 outbox 再写业务行（同一事务），UI 立刻可见。
* **幂等**：每条 op 带 `clientOpId`（uuidv7），重推必须换新 id（服务端 30 天内同 id 返回 `duplicate`）。
* **并发**：op 带 `baseRev`；服务端返回 `conflict` 时按 `updatedAt` 做 LWW：
  * 本地 `updatedAt` **严格大于**服务端 → 本地赢，用 `currentRev` 作新 `baseRev` + 新 `clientOpId` 重推，
    payload 用**本地行最新值**；
  * 相等或更小 → 服务端赢，用服务端文档覆盖本地；
  * 服务端是墓碑 → 本地删除直接结束，本地 upsert 则重推（resurrect）。
* **拉取**：`GET /v1/sync?since=cursor`，整页变更 + 新 cursor 在**同一事务**提交；
  本地 `pending` 行不被 pull 覆盖（冲突交给 push 解决）。
* **游标过期**（`409 cursor_too_old`）：删除所有非 pending 行、保留 pending 与 outbox，`cursor = 0` 全量重拉。
* **退避**：失败 1s → 2s → 4s … 上限 60s；**离线不重试**，等 `connectivity` 恢复再触发。
* **触发**：启动、前台切回（`syncNow`）、手动下拉（`syncNow`）、本地写入后 2s 防抖。
* **状态**：`offline / syncing / synced(at) / error(message, retryAt)`。

`syncEnabledProvider` 只有在「已登录 + 配置了服务器地址」时才为 `true`；登录/退出会
立即启停 `SyncEngine`（不需要重启应用），未登录时 `syncStatusProvider` 固定给
`offline`（UI 显示“本地模式”）。

## 时间与时区

* DB 只存 **UTC 毫秒 INTEGER** + IANA 时区名 TEXT 两列，不存本地时间字符串。
* 展示必须经 `TimeFormatter`（禁止裸 `DateTime.toString`）；
  `TimeZoneService` 是唯一时区入口，未知时区回退 UTC。
* 全天事件以 `allDayStartDate` / `allDayEndDate`（右开）为准，`startUtc` / `endUtc` 只是派生范围。
* 视图网格的日期运算集中在 `CivilDates`（`startOfWeek` / `monthGridStart` / `clipToDay` 等），
  只处理 `year/month/day`，UTC 边界统一经 `TimeZoneService`。
* 已覆盖的边界测试：美国春季 DST（墙上时间不变、偏移变化）、欧洲秋季回拨（02:30 出现两次）、
  跨年（UTC 01-01 04:30 → 纽约 12-31 23:30）、UTC+14 跨月、跨日区间格式化。

## RRULE 展开

* 服务端只存 `rrule` 字符串，**不展开、不落库**；展开只在内存（`CalendarExpander`）。
* 展开时把事件时区的**墙上时间当作 UTC** 喂给 `rrule`，再用 `timezone` 映射回真实 UTC，
  保证“每天 09:00”在 DST 切换后仍是 09:00。
* `UNTIL` 从规则串剥离，按**真实 UTC**过滤（避免偏移差误判）。
* override 以 `(eventId, occurrenceStartUtc)` 覆盖主规则：`modified` 整体替换该次（`fromOverride = true`），
  `deleted` 等价 EXDATE；软删除 override 即恢复主规则。

## 本地提醒（不做服务端推送）

提醒 100% 由设备本地调度：服务端只存事件的 `reminders`（`minutesBefore` /
`enabled`），不参与、也不会发起任何推送。`flutter_local_notifications` 的
`zonedSchedule` 在 Android 落到 AlarmManager，在 Windows 落到系统的计划通知
（`ToastNotifier.AddToSchedule`）。

### 组成

| 文件 | 职责 |
| --- | --- |
| `core/reminders/notification_id.dart` | 稳定通知 id（FNV-1a，避开 1–99 调试区间） |
| `core/reminders/reminder_plan.dart` | 纯函数：实例 + 提醒 → 窗口内的触发计划 |
| `core/reminders/reminder_diff.dart` | 纯函数：计划 vs 已调度清单 → 新增 / 覆盖 / 取消 |
| `core/reminders/reminder_manifest.dart` | `scheduled_reminders.json` 读写（含时区）+ 内存实现 |
| `core/reminders/notification_gateway.dart` | 通知平台抽象（测试注入 fake） |
| `core/reminders/local_notification_gateway.dart` | 真实网关（Android / Windows） |
| `core/reminders/android_permissions.dart` | 通知 / 精确闹钟权限状态与申请 + 电池优化引导文案 |
| `core/reminders/reminder_scheduler.dart` | 重算窗口、diff、落清单、测试提醒 |
| `core/reminders/android_background.dart` | WorkManager 入口 + 6 小时周期任务注册 |
| `core/desktop/windows_host.dart` | 托盘常驻、关闭隐藏、最小尺寸、注册表开机自启、全局快捷键接线 |
| `features/settings/reminder_diagnostics_sheet.dart` | 工具栏 🔔 打开的自测/诊断面板 |

### 平台选择

* **Windows 用 `flutter_local_notifications`，没有引入 `local_notifier`**：
  `local_notifier` 的通知只在进程存活期间显示，进程退出后无法提醒；而
  `flutter_local_notifications_windows` 的 `zonedSchedule` 调的是
  `ToastNotifier.AddToSchedule`，属于**系统级计划通知**，应用退出后仍会触发。
* 未打包（非 MSIX）的 exe 也能取消**已调度**的通知：`src/ffi_api.cpp` 的
  `cancelNotification` 只在 `hasIdentity` 时清 `history`，但无论有没有
  package identity 都会遍历 `GetScheduledToastNotifications()` 并
  `RemoveFromSchedule`。插件 README 说“cancel does nothing”指的是
  **历史记录**那部分，比实际实现保守。
* **Android 用 `workmanager` 而不是 `android_alarm_manager_plus`**：
  精确到点由 `zonedSchedule`（AlarmManager）负责，后台只需要“每 6 小时重算
  一次窗口”这种可延迟任务，WorkManager 的约束/重试/重启恢复更稳妥。
* `tray_manager` / `window_manager` 固定在 `0.5.x`：`0.6+` 迁到 `nativeapi`，
  其 native build hook 会在 `flutter test` 阶段就要求本机有 C 编译器；
  0.5.x 是普通插件，只有构建 Windows 应用时才需要 C++ 工具链。
* 开机自启直接用 `win32_registry` 读写 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`：
  `launch_at_startup` 依赖 `win32_registry ^2.0.0`（要求 `win32 ^5.8.0`），
  与 `flutter_secure_storage` 需要的 `win32 ^6.0.1` 互斥，版本无法求解。

### 调度规则

* **窗口**：`[now, now + 14d]`；每次重算都重新读 `LocalStore.instancesInRange`，
  重复日程只处理**展开后**落在窗口内的实例（RRULE 展开始终在内存里，绝不落库）。
* **触发点**：
  1. 启动（`main()` → `ReminderScheduler.start()`）；
  2. 数据变化：订阅 `watchInstancesInRange`，250ms 防抖后重算；
  3. 前台每 6 小时（定时器）；
  4. Android 后台每 6 小时（WorkManager → 同一个 `syncNow`）；
  5. 应用回到前台（`AppLifecycleListener.onResume`）；
  6. 托盘 / 全局快捷键把窗口调回前台（`WindowsHost.onWindowShown` → `syncNow`）。
  重算进行中又有变更时，结束后会**补跑一轮**（`_rerunRequested`），避免这次变更
  被并发去重吞掉、直到 6 小时后才生效。
* **一个事件多个提醒**：每个启用的 `Reminder` 单独调度；`cancelled` 实例跳过，
  `enabled == false` 跳过，触发时间早于现在或超出窗口的跳过。
* **稳定 id**：`FNV-1a(eventId | occurrenceStartUtc | reminderIndex)` 压到
  `[100, 2^31)`。同一实例的多个提醒用**原始下标**区分（开关提醒不会串位），
  改标题/改时间不会换 id，重新调度直接覆盖旧条目。
* **diff**：`scheduled_reminders.json` 记录 id + 内容指纹。
  * 计划里有、清单里没有 → 新增；
  * id 相同但指纹不同（标题/时间变了）→ 重新调度同一 id；
  * 清单里有、计划里没有 → 取消（删除、关闭提醒、滑出窗口）。
  * 用文件清单而不是 `pendingNotificationRequests()`：Windows 未打包时读不到，
    后台 isolate 也要读；JSON 还能直接做单测。
* **失败处理**：单条调度失败不写进清单，下一轮自动重试；取消失败则保留条目、
  下一轮再取消，避免系统里留下孤儿通知。
* **文档/正文**：标题 = 事件标题，正文 = `TimeFormatter.formatRange(...)` 或
  `全天 · YYYY-MM-DD`；全部经过 `TimeFormatter`。

### Android 权限清单

`android/app/src/main/AndroidManifest.xml` 已声明：

| 权限 | 用途 |
| --- | --- |
| `POST_NOTIFICATIONS` | Android 13+ 显示通知（运行时弹框申请） |
| `SCHEDULE_EXACT_ALARM` | Android 12/12L+ 精确闹钟（跳“闹钟与提醒”授权页） |
| `RECEIVE_BOOT_COMPLETED` | 重启后恢复已调度的提醒（AlarmManager 不跨重启） |
| `VIBRATE` / `WAKE_LOCK` | 通知震动、精确闹钟唤醒 |

另外注册了两个 receiver（插件不自带）：

* `ScheduledNotificationReceiver` —— 到点显示通知；
* `ScheduledNotificationBootReceiver` —— `BOOT_COMPLETED` /
  `MY_PACKAGE_REPLACED` / `QUICKBOOT_POWERON` 后重新挂上已调度的提醒。

运行时申请在 `_prepareAndroidReminders`（首帧之后，避免对话框盖住白屏）：
通知权限未开 → `requestNotificationsPermission()`；精确闹钟未开 →
`requestExactAlarmsPermission()`；授权后再重算一次。`android/app/build.gradle.kts`
已开 `isCoreLibraryDesugaringEnabled = true`（插件用 `java.time`）。

**厂商省电策略**：国产 ROM 会清理后台、限制精确闹钟，导致通知延迟或丢失。
`flutter_local_notifications` 没有申请“忽略电池优化”的 API，纯 Dart 也调不到
`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`，所以诊断面板给的是可照做的系统路径
（小米/华为/OPPO/vivo/三星/原生），而不是假装一键关闭。WorkManager 的 6 小时任务
同样可能被 ROM 延迟，但它只负责“窗口往后推”，到点触发仍靠 AlarmManager。

### Windows 桌面外壳

* 最小窗口 **1000×700**（`windowManager.setMinimumSize`），三栏布局不被挤压。
* 关闭窗口默认收进托盘（`setPreventClose(true)` + `onWindowClose` → `hide()`），
  进程继续运行、前台调度器继续工作；设置页可改成“关闭即退出”。
  “收进托盘”模式下最小化同样隐藏窗口。
* 托盘菜单：显示主窗口 / 今天 / 快速新建 / 退出。窗口被调回前台时顺带跑一次
  `syncNow`（进程可能已休眠很久）。
* **开机自启**默认关闭，设置页可打开：
  - 绿色版写 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\GoodDay`。
    直接用了 `win32_registry` 而没有用 `launch_at_startup`：后者锁
    `win32_registry ^2`（要求 `win32 ^5.8.0`），与 `flutter_secure_storage`
    需要的 `win32 ^6.0.x` 无法共存。
  - MSIX 安装版对 `HKCU\Software` 的写入会被注册表虚拟化，改走包清单里的
    `startupTask`（`pubspec.yaml` 的 `msix_config.startup_task`，默认
    `Enabled=false`），用户可在「Windows 设置 → 应用 → 启动」里打开；设置页在
    这种安装形态下会禁用开关并给出提示。
* **全局快捷键 `Ctrl + Alt + N`**：在独立 isolate 里 `RegisterHotKey` + 消息泵，
  按到后用 `SendPort` 通知主 isolate → 窗口调回前台 → 打开「快速新建」
  （以当前时刻为起点）。热键被别的程序占用时只记日志，不影响启动。
* 托盘图标用 `assets/tray_icon.ico`：`tray_manager` 会把它拼成
  `<exe 目录>/data/flutter_assets/assets/tray_icon.ico`，正好是 Flutter 打包后
  asset 的真实落盘位置（`LoadImage(..., LR_LOADFROMFILE)` 读绝对路径）。
* **已知限制**：应用被完全退出后，已排定的通知仍会响（系统计划通知），但退出期间
  **不会重算 14 天窗口**，也不会响应用户改动；缓解手段是开机自启 + 托盘常驻。
  退出时不会主动取消已排定的通知，避免“关掉应用就再也不会提醒”。

### 如何验证提醒真的会响

**1）纯逻辑（无需设备，CI 可跑）**

```powershell
flutter test test\notification_id_test.dart test\reminder_plan_test.dart `
             test\reminder_diff_test.dart test\reminder_scheduler_test.dart `
             test\reminder_diagnostics_sheet_test.dart
```

**2）Android 真机（需要 Android SDK + 设备）**

1. `flutter run`，打开右上角 🔔「提醒调度」，确认「通知权限」「精确闹钟」为已开启；
   未开启就点对应按钮走系统授权页。
2. 点「10 秒后」→ 立刻锁屏 / 切到桌面 → 约 10 秒后应收到通知。
3. 点「1 分钟后」→ 从最近任务里**划掉应用**（进程被杀）→ 仍应收到通知
   （AlarmManager 不受进程影响）。
4. 点「5 分钟后」→ 重启手机 → 到点仍应收到（`ScheduledNotificationBootReceiver` 恢复）。
5. 新建一个 20 分钟后的日程并加两条提醒（提前 15 分钟 + 提前 0 分钟），
   面板里应看到两条 id 不同的条目；改标题后条目数量不变、内容更新。
6. 故意关掉通知权限再点「10 秒后」：面板应显示失败原因，恢复权限后点「立即重算」
   能补上。

**3）Windows 打包后（需要 Visual Studio + "Desktop development with C++"）**

```powershell
flutter build windows --release
# 产物在 build\windows\x64\runner\Release\
```

> 中文（GBK/936）系统上的构建注意：MSVC 默认按系统代码页解析源码，而
> `connectivity_plus` 等插件的 `.cpp` 是 **UTF-8 无 BOM** 且注释里有非 ASCII 字符，
> 会触发 `C4819`；由于 Flutter 模板给插件开了 `/WX`（警告即错误），构建会直接失败。
> `windows/CMakeLists.txt` 的 `APPLY_STANDARD_SETTINGS` 里已统一加 `/utf-8` 修掉。

1. 直接运行 `goodday.exe`（不要用 `flutter run`）；首次运行插件会写
   `HKCU\Software\Classes\AppUserModelId\com.goodday.goodday`，这是未打包应用
   显示 Toast 的前提。
2. 系统托盘应出现 GoodDay 图标；点图标可唤回窗口，右键出菜单
   （显示主窗口 / 今天 / 快速新建 / 退出）。
3. 面板点「10 秒后」→ 最小化窗口（应收进托盘）/ 关掉窗口（同样收进托盘）→
   通知仍应弹出。
4. 托盘菜单「今天」→ 主窗口弹出并跳到今天，面板里「最近重算」时间应刷新为刚刚
   （窗口回前台会顺带 `syncNow`）。
5. 在任意前台程序里按 `Ctrl + Alt + N` → GoodDay 窗口到前台并打开「快速新建」。
6. 点「1 小时后」→ 托盘菜单「退出 GoodDay」完全退出 → 到点仍应弹通知
   （系统计划通知），用来验证“退出后仍会响”。
7. 设置页打开「开机自启」后检查：
   `reg query HKCU\Software\Microsoft\Windows\CurrentVersion\Run /v GoodDay`。
8. 关掉通知（系统设置 → 通知 → GoodDay）后点「10 秒后」：面板应显示失败，
   打开通知后「立即重算」能补上。

> 本机（Windows Server 2022，1 核 / 8 GB）已装 Android SDK 并**实际构建通过**
> `app-debug.apk`、`app-release.apk` 与 Play 上架用的 `app-release.aab`，
> 见下面「5）Android 构建产物校验」。
> 但**没有可运行的 Android 设备/模拟器**，所以上面的真机步骤仍需在有设备的环境执行。

### 4）Windows 端到端（真实进程 + 本地 Worker）

`integration_test/login_sync_test.dart` 跑的是真实的 Windows 桌面进程：真实的
`flutter_secure_storage`（DPAPI）、真实的 sqlite、真实的 `DioSyncTransport`，打到一个
本机 `wrangler dev` 的 Worker。

```powershell
# 1) 终端 A：backend 下起本地 Worker（D1/KV 都是 Miniflare 模拟）
npx wrangler dev --port 8787 --ip 127.0.0.1

# 2) 终端 B：app 下
flutter test integration_test\login_sync_test.dart -d windows
```

覆盖的链路（每步都有断言，跑完会在 Worker 日志里看到对应请求）：

| 步骤 | 断言 |
| --- | --- |
| 未登录启动 | 顶部状态条是「本地模式」，设置页显示「未登录 · 纯本地模式」 |
| 注册 | 登录页注册 → 会话写入 DPAPI → `syncEnabledProvider` 变 true → 状态条不再本地 |
| 同步上行 | 本地建事件 → `syncNow()` → 直接查 `GET /v1/sync` 能看到同一个标题 |
| 退出登录 | 服务端 `POST /v1/auth/logout` → 本地令牌清空 → 旧 refreshToken 请求返回 401 `token_revoked` |
| 重新登录 | 返回同一个 `userId` 与同一个 `deviceId`；`GET /v1/devices` 只有 1 台设备 |
| 恢复同步 | 重新登录后再跑一轮同步仍到 `Synced` |

> 注意：跑之前别留着上一轮启动的 `goodday.exe`，Windows 会锁定 `goodday.exe`
> 导致 install 步骤报 `MSB3073`。

> 实测记录（Windows Server 2022 + Flutter 3.50.0 + wrangler 3.114 local）：
> 一次完整跑通，Worker 侧请求序列为
> `register 201 → GET/POST /v1/sync → logout 204 → refresh 401 → login 200 → GET /v1/sync → /v1/devices`。
> 客户端测试脚本的工具限制：Flutter 的 Windows embedder **默认不建 UIAutomation
> 语义树**（UIA 只能看到 `FLUTTERVIEW` 一个 Pane），所以「点按钮」类的黑盒脚本只能
> 靠截图 OCR 间接判断，不如上面的进程内集成测试可靠。

### 5）Android 构建产物校验（本机已实测）

本机（Windows Server 2022，**1 核 / 8 GB** 虚拟机）没有可运行的 Android 设备：
`adb devices` 为空，`flutter devices` 只有 Windows 与两个浏览器；CPU 未暴露 VT-x
（`VMMonitorModeExtensions=False`、`VirtualizationFirmwareEnabled=False`），
`HypervisorPlatform` 也未启用，所以 **x86_64 模拟器无法加速、不可用**。
因此真机步骤（`flutter run`、`integration_test -d android`、通知弹出）仍需在有设备的
机器上执行；本机能自动验证的是「构建成功 + 产物结构正确」。

```powershell
$env:Path = "D:\tools\flutter\bin;D:\tools\jdk21\jdk\bin;C:\Android\Sdk\platform-tools;" + $env:Path
$env:ANDROID_HOME = "C:\Android\Sdk"; $env:JAVA_HOME = "D:\tools\jdk21\jdk"
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"

flutter build apk --debug      # → build\app\outputs\flutter-apk\app-debug.apk
flutter build apk --release    # → build\app\outputs\flutter-apk\app-release.apk

# 产物校验
aapt2 dump badging    build\app\outputs\flutter-apk\app-release.apk
aapt2 dump resources  build\app\outputs\flutter-apk\app-release.apk | Select-String ic_stat_goodday
apksigner verify --verbose build\app\outputs\flutter-apk\app-release.apk
```

实测结果：

| 检查项 | debug | release |
| --- | --- | --- |
| 构建 | 成功（173 MB） | 成功（63.7 MB） |
| 包名 / 版本 | `com.goodday.goodday` / `0.1.0` | 同左 |
| `compileSdk` / `minSdk` / `targetSdk` | 37 / 24 / 35 | 同左 |
| 签名 | v2（Android Debug 证书） | v2（无 `key.properties` 时**回落到 debug 签名**，符合预期） |
| ABI | arm64-v8a、armeabi-v7a、x86_64 | 同左 |
| `libsqlite3.so`（三个 ABI 都在） | ✅ | ✅ |
| `libapp.so`（AOT 产物） | —（debug 用 JIT） | ✅ 三个 ABI |
| `NativeAssetsManifest` 绑定 sqlite3 | ✅ | ✅ |
| 两个通知 receiver / WorkManager 组件 | ✅ | ✅ |

同一轮还打了 Play 上架用的 AAB：

```powershell
flutter build appbundle --release    # → build\app\outputs\bundle\release\app-release.aab

# AAB 不能用 aapt2 / apkanalyzer 读（只会报 could not identify format of APK），要用 bundletool
java -jar $env:TEMP\bundletool-all.jar dump manifest --bundle=build\app\outputs\bundle\release\app-release.aab
& "$env:JAVA_HOME\bin\jarsigner.exe" -verify build\app\outputs\bundle\release\app-release.aab
```

实测结果（`app-release.aab`，**62.2 MB**，`bundleRelease` 86.5 s）：

| 检查项 | 结果 |
| --- | --- |
| 清单 | `package=com.goodday.goodday`、`versionCode=1`、`versionName=0.1.0`、`compileSdk=37`、`minSdk=24`、`targetSdk=35` |
| 权限 / 组件 | 8 条权限（含 `POST_NOTIFICATIONS`、`SCHEDULE_EXACT_ALARM`、`RECEIVE_BOOT_COMPLETED`）、`MainActivity`、两个通知 receiver |
| 签名 | `jarsigner -verify` 退出码 **0**，`META-INF/ANDROIDD.SF`/`.RSA`/`MANIFEST.MF` 齐全（未配 `key.properties` 时回落 debug 证书） |
| ABI | `arm64-v8a` / `armeabi-v7a` / `x86_64`，每个都含 `libapp.so`（AOT）、`libflutter.so`、`libsqlite3.so`、`libdartjni.so` |
| 结构 | `BundleConfig.pb`、`base/manifest/AndroidManifest.xml`（12,308 B）、`base/resources.pb`（57,731 B） |
| 通知图标 | `base/resources.pb` 里能搜到 `ic_stat_goodday`（`keep.xml` 生效） |

> `aapt2 dump xmltree --file base/manifest/AndroidManifest.xml <aab>` 返回空、
> `apkanalyzer manifest print <aab>` 报 `NoSuchFileException: /AndroidManifest.xml`，
> 都是工具只支持 APK 导致的，不是产物问题 —— 换 bundletool 就都正常。

**构建期发现并修掉的三个真实问题**（都是「以前没真正构建过」才藏住的）：

1. **`AndroidManifest.xml` 的 XML 注释里有一长串 `-----`**。XML 规范禁止注释内出现
   `--`，AGP 的 `processDebugMainManifest` 直接报 `Error parsing ...AndroidManifest.xml`。
   改成不带连字符的分隔线即可。
2. **中文系统 / 小内存机器上 Kotlin 增量编译报
   `Could not close incremental caches ... .tab`**。原 `gradle.properties` 是
   `-Xmx8G -XX:MaxMetaspaceSize=4G`，而整机只有 8 GB；JVM 把内存预支满后收尾写盘失败。
   已下调为 `-Xmx3G` 并设置 `org.gradle.workers.max=2`、`kotlin.incremental=false`、
   `kotlin.daemon.jvmargs=-Xmx1536m`。机器内存 ≥16 GB 时可以调回去。
3. **release 包缺通知图标 `drawable/ic_stat_goodday`**（debug 包有、release 包没有）。
   原因：该图标只在 Dart 里以字符串引用（`LocalNotificationGateway.androidIcon`），
   资源收缩器看不到这条引用，把它删了 —— 后果是**发行版发通知时找不到图标而
   静默失败**。已用 AGP 官方机制 `android/app/src/main/res/raw/keep.xml` 的
   `tools:keep="@drawable/ic_stat_goodday"` 钉住，并复验 release APK 里确实存在
   （drawable 条目数 4 → 5）。

   注意收缩不是本项目显式开的：`android/app/build.gradle.kts` 里**没有**
   `isMinifyEnabled` / `isShrinkResources`，是 **Flutter 的 Gradle 插件**在 release
   构建里默认打开的（`flutter_tools/gradle/src/main/kotlin/FlutterPlugin.kt`：

   ```kotlin
   if (FlutterPluginUtils.shouldShrinkResources(project)) {
       releaseBuildType.isMinifyEnabled = true
       releaseBuildType.isShrinkResources = FlutterPluginUtils.isBuiltAsApp(project)
       ...
   }
   ```

   `shouldShrinkResources` 只在 Gradle 属性 `shrink` 显式设为 false 时返回 false，
   否则默认 `true`。也就是说，只要不传 `-Pshrink=false`，release 就一定会收缩，
   把「代码里只用字符串引用」的资源删掉。`flutter_local_notifications` 的 README
   也专门警告过这一点（"notification icons aren't discarded by the R8 compiler ...
   they will never show, instead silently failing"）。

   如果以后确实需要临时关掉收缩来排查：`flutter build apk` **不支持**把关掉收缩的
   `-Pshrink=false` 透传给 Gradle（CLI 没有这个参数），实际做法是在
   `android/gradle.properties` 里加一行 `shrink=false`
   （`shouldShrinkResources` 读的就是 `project.hasProperty("shrink")`，`gradle.properties`
   同样算数，已用 `gradlew :app:properties` 确认能读到 `shrink: false`），排查完记得删掉。
   默认仍建议保持收缩，用 `keep.xml` 精确保留资源。

> 这个缺陷只有**真实 release 构建 + 检查产物**才能发现；`flutter analyze` 与
> `flutter test` 都不会报。以后改通知图标名、或加「只按字符串引用」的资源（自定义
> 提示音等）时，务必同步改 `keep.xml`，并重新跑一次上面的
> `aapt2 dump resources | Select-String ic_stat_goodday`。

**依赖下载的网络处理**：`package:sqlite3` 的 native hook 默认从 GitHub Releases
拉预编译 `.so`，本机访问 github.com 超时，导致
`Building native assets for package:sqlite3 failed`。该包会用 `asset_hashes.dart`
里声明的 sha256 校验下载结果，所以通过 `ghfast.top` 镜像取到三个 ABI 的文件、逐个
核对哈希一致后，放进 hook 的缓存目录
`.dart_tool/hooks_runner/shared/sqlite3/build/download-<哈希前 8 位>/libsqlite3.so`
即可（哈希匹配就会直接复用，不再联网）。**没有改 `pubspec.yaml` 的 `url_pattern`**，
避免把镜像地址固化进仓库。Gradle 发行包同理走
`mirrors.cloud.tencent.com/gradle/`（见 `gradle-wrapper.properties` 注释）。

### 6）Windows MSIX 安装包（本机已实测装-跑-卸）

```powershell
# 1) 造一张自签名代码签名证书（Subject 必须与 msix_config.publisher 一致）
$cert = New-SelfSignedCertificate -Type Custom -Subject "CN=GoodDay" `
  -KeyUsage DigitalSignature -FriendlyName "GoodDay Self-Signed" `
  -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3")
$pwd = ConvertTo-SecureString -String "goodday-local-verify" -Force -AsPlainText
Export-PfxCertificate -Cert $cert -FilePath $env:TEMP\goodday-verify.pfx -Password $pwd | Out-Null
Export-Certificate -Cert $cert -FilePath $env:TEMP\goodday-verify.cer | Out-Null

# 2) 打包（--build-windows false = 复用已有的 Release 产物，只重打包，约 8 秒）
dart run msix:create --build-windows false `
  --certificate-path $env:TEMP\goodday-verify.pfx --certificate-password goodday-local-verify
# → build\windows\x64\runner\Release\goodday.msix（14.72 MB）

# 3) 信任 + 安装 + 启动 + 卸载（自签名必须先进 Root，否则 0x800B0109）
Import-Certificate -FilePath $env:TEMP\goodday-verify.cer -CertStoreLocation Cert:\LocalMachine\Root
Import-Certificate -FilePath $env:TEMP\goodday-verify.cer -CertStoreLocation Cert:\LocalMachine\TrustedPeople
Add-AppxPackage -Path build\windows\x64\runner\Release\goodday.msix
Start-Process "shell:AppsFolder\$((Get-AppxPackage com.goodday.goodday).PackageFamilyName)!goodday"
Get-AppxPackage com.goodday.goodday | Format-List Name,Version,Status,InstallLocation
```

实测结果（Windows Server 2022 + msix 3.18.0）：

| 检查项 | 结果 |
| --- | --- |
| 打包 | `goodday.msix` **14.72 MB**，124 个条目（解压 34.31 MB），`dart run msix:create` 退出码 0 |
| identity | `Name=com.goodday.goodday`、`Version=1.1.0.1`、`Publisher=CN=GoodDay`、`x64` |
| 清单 | `startupTask TaskId=GoodDay Enabled=false`、`internetClient` + `runFullTrust`、`Windows.Desktop MinVersion=10.0.17763.0` |
| 资源 | 82 张 `Images/*.png`（含 14 张 `altform-unplated_*`）、5 个 `resources*.pri`、`AppxBlockMap.xml`、`AppxSignature.p7x` |
| 签名 | `CN=GoodDay` 自签名 + DigiCert 时间戳；信任后 `signtool verify /pa` 退出码 **0** |
| 安装 | `Add-AppxPackage` 成功，`Status=Ok`，`C:\Program Files\WindowsApps\com.goodday.goodday_1.1.0.1_x64__<hash>` 共 123 个文件 |
| 启动 | 开始菜单入口拉起成功，进程常驻（工作集 ≈ 214 MB） |
| 卸载 | `Remove-AppxPackage` 干净移除；临时证书与 `%LOCALAPPDATA%\Packages\com.goodday.goodday_*` 已清空 |

两个必须知道的坑：

1. **不给 `--certificate-path` 时，`msix_config.publisher` 会被忽略。** msix 会回落到
   自带测试证书，并把清单里的 `Publisher` 改写成那张证书的 Subject
   （`CN=Msix Testing, O=Msix Testing Corporation, S=Some-State, C=US`）。包能装能跑，
   但 Publisher 与 `CN=GoodDay` 不同，**以后换正式证书签名会被系统当成另一个应用，
   无法覆盖升级**。第一次打包时就踩到了，所以现在固定显式传证书。
2. **`CurrentUser\Root` 在非交互环境装不进**（`Import-Certificate` 报“该操作中不允许
   使用 UI”，`TrustedPeople` 单独也不够），必须用管理员写 `LocalMachine\Root`。
   这是 `0x800B0109` 的唯一成因，`0x80073CF3` 则是 Publisher 与证书 Subject 不一致。

## 设置与数据导出

设置页（工具栏右上角 ⚙）的项都存在应用支持目录的 `app_settings.json`（与
`scheduled_reminders.json` 同目录）。**只放非敏感数据**：令牌一律走
`flutter_secure_storage`（Windows → DPAPI，Android → Keystore），任何时候都不会写进
明文配置。

| 项 | 生效方式 |
| --- | --- |
| 服务器地址 | 保存后需重启（重新创建 `Dio` 与同步引擎）；编译期 `GOODDAY_API_BASE_URL` 优先。登录页登录成功也会写入这里 |
| 账号 | 未登录时显示「登录 / 注册」入口；登录页上报设备名与持久化的 uuidv7 设备 id，令牌只写 `flutter_secure_storage`。「退出登录」会尽力通知服务端拉黑 refreshToken，并立即停止同步 |
| 时区 | 立即生效：同时写 `appSettingsProvider` 与 `appTimeZoneProvider`，选择器按 IANA 名搜索 |
| 每周起始日 | 立即生效：注入 `CivilDates.weekStart`，月/周视图重新排版（不重置当前视图） |
| 默认提醒 | 新建事件时自动带入（可多选，按分钟升序去重） |
| 数据导出 | 全部事件导出为 `.ics` |
| Windows 开关 | 关闭按钮行为、开机自启 |

导出实现见 `lib/core/export/ics_exporter.dart`：

* 时间一律用 UTC（`DTSTART:...Z`），全天事件用 `VALUE=DATE`，不输出 VTIMEZONE；
* `rrule` 原样输出，导出时不展开（展开是日历客户端的职责）；
* override：`kind == deleted` 汇总成 master 上的 `EXDATE`；`kind == modified`
  输出带 `RECURRENCE-ID` 的独立 `VEVENT`；
* 行按 75 个八位组折行（RFC 5545 §3.1），多字节字符不会被从中间切开；
* 落盘位置：Windows 写系统「下载」目录；Android 写应用外部存储
  （`Android/data/<包名>/files`，USB / 文件管理器可见）；都拿不到时回落到应用文档
  目录。完成后提示完整路径并可复制。

## 验证

```powershell
# 一次性环境（当前机器已装）：Flutter 3.50.0 + JDK 21
$env:Path = "D:\tools\flutter\bin;D:\tools\jdk21\jdk\bin;" + $env:Path
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"   # 国内镜像

# app 下
flutter pub get
dart run build_runner build       # Drift 代码生成（生成 lib/core/db/database.g.dart）
flutter analyze                   # 必须 0 issue
flutter test                      # 175 个用例
flutter test integration_test\login_sync_test.dart -d windows   # 需先起 backend 的 wrangler dev

# Android 构建（需 Android SDK；本机已实测通过）
flutter build apk --debug
flutter build apk --release
flutter build appbundle --release      # → app-release.aab（62.2 MB，Play 上架用）

# Windows MSIX（复用已有 Release 产物；证书参数见「6）Windows MSIX 安装包」）
dart run msix:create --build-windows false `
  --certificate-path <pfx 路径> --certificate-password <口令>

# backend 下（与客户端一起跑才算完整验收）
cd ..\backend
npm run typecheck                 # src 与 test 两份 tsconfig
npm test                          # 6 文件 / 100 用例，含真实 D1/KV 的请求级测试
npm run types                     # wrangler types，不应产生 diff
```

首次 `flutter test` / `flutter build` 会触发 `sqlite3` 的 native assets hook：Windows 用
`winsqlite3.dll`（见上），Android 会从 GitHub Releases 下载预编译 `.so`（需能访问
GitHub；否则按「5）Android 构建产物校验」里的哈希校验 + 缓存预置办法处理）。

测试覆盖的重点：

| 文件 | 覆盖点 |
| --- | --- |
| `test/time_formatter_test.dart` | DST 前进/回拨、跨年、跨月、UTC+14、区间/全天格式化 |
| `test/civil_dates_test.dart` | 6×7 网格起点、周一起始、addMonths 夹取、startOfDayUtc/DST、跨天裁剪 |
| `test/month_layout_test.dart` | 跨周裁剪、同日分栏、`+N` 溢出、排序优先级 |
| `test/timeline_layout_test.dart` | 重叠分栏、cluster 栏数、跨天裁剪、minHeight、全天排除 |
| `test/recurrence_spec_test.dart` | RRULE 解析/生成、UNTIL↔UTC、COUNT 互斥、DST 往返 |
| `test/editor_draft_factory_test.dart` | 新建/编辑草稿、全天切换、时间换算、非法区间 |
| `test/calendar_ui_test.dart` | 桌面三栏新建→删除、手机单栏/弹层、流式刷新、搜索与筛选 |
| `test/calendar_expander_test.dart` | RRULE + DST、UNTIL、半开窗口、maxInstances、override 改/删/移入窗口 |
| `test/conflict_resolver_test.dart` | LWW 判定（本地新/旧/相等、墓碑） |
| `test/sync_engine_test.dart` | 冲突重推、服务端胜、增量游标、pending 不被覆盖、离线、指数退避、cursor_too_old |
| `test/local_store_test.dart` | 本地写 + outbox、墓碑删除、override 落库、pull 幂等重放 |
| `test/dio_sync_transport_test.dart` | 变更页解析、`409 cursor_too_old`、网络错误、401 刷新重试、push 请求体与逐条结果 |
| `test/notification_id_test.dart` | id 稳定性、区间、同一实例多提醒不撞、调试区间隔离 |
| `test/reminder_plan_test.dart` | 14 天窗口、过期丢弃、多提醒排序、cancelled/disabled、全天正文、多实例 |
| `test/reminder_diff_test.dart` | 新增 / 指纹变化覆盖 / 消失取消 / 无变化空 diff |
| `test/reminder_scheduler_test.dart` | 首次调度、幂等重算、改标题覆盖、删除取消、滑出窗口、单条失败重试、测试提醒 |
| `test/reminder_diagnostics_sheet_test.dart` | 诊断面板：未装配调度器的降级渲染、状态区、点「立即重算」回显 |
| `test/app_settings_test.dart` | 设置 JSON 往返、坏字段回落、提醒去重排序、落盘与写失败降级 |
| `test/ics_exporter_test.dart` | UTC/全天/`VALUE=DATE`、RRULE 原样、EXDATE、RECURRENCE-ID、转义与 75 字节折行 |
| `test/settings_page_test.dart` | 设置页分组、服务器地址保存、周起始日、默认提醒、时区搜索、退出登录、登录入口、Windows 开关 |
| `test/devices_section_test.dart` | 设备列表、本机标记与不可自我移除、踢设备（确认/取消/失败）、改显示名称、access token 过期自动刷新重试 |
| `test/sync_status_bar_test.dart` | 本地模式、普通错误的重试入口、401 且刷新失败的「重新登录」引导 |
| `test/account_isolation_test.dart` | 换账号判定三态、清库清 outbox 与游标、清库后重建默认日历 |
| `test/auth_service_test.dart` | 登录/注册、设备信息上报、刷新令牌轮换与并发去重、登出兜底、认证错误码翻译 |
| `test/login_page_test.dart` | 登录成功落设置与会话、默认时区、密码错误、注册校验、服务器地址校验 |
| `integration_test/login_sync_test.dart` | **Windows 实跑**：注册 → DPAPI 落令牌 → 事件 push 到真实 Worker → 登出拉黑 refreshToken → 重新登录复用同一设备名额 |

> 后端自己的请求级测试（真实 D1/KV，覆盖认证/sync/设备淘汰/CORS/错误信封）在
> `backend/test/`，用 `cd backend; npm test` 跑，共 6 文件 100 用例。
> 设计取舍与两个已知陷阱见 `BUILD.md` §7。

## 持续集成

`.github/workflows/ci.yml` 在每次 push 到 `main` 与每个 PR 上跑三个 job：契约副本
一致性、后端（types + typecheck + test）、客户端（format + analyze + test）。
客户端的 job 固定在 `windows-latest`——`settings_page.dart` 的托盘/自启分组由
`Platform.isWindows` 控制，Linux runner 上相应用例必挂。CI 不产出安装包，
那属于 `BUILD.md` §2/§3 的人工发布步骤。详见 `BUILD.md` §6。

## 已知限制

* **登录页已接入**：账号 = 邮箱 + 密码 + 自建服务器地址，登录/注册成功后立即启动同步；
  401 会用 refreshToken 轮换并重试一次。应用按**单账号**设计：本地库与同步游标不区分
  `userId`，因此换账号登录会先弹确认框并清空本机数据（`lastUserId` 记录上次登录的账号；
  同一账号重新登录、以及从未登录过的纯本地首登都不清库）。清库范围是业务表 + outbox +
  同步游标，不动设置与令牌。
* 未设置时区时，登录会采用账号的 `defaultTimezone`；之后以本机设置为准。
  未登录时设备时区按整小时偏移映射成 `Etc/GMT±N`（半小时/45 分钟偏移回退 UTC）。
* 桌面端编辑面板固定 320px 宽；窄窗口（900–1000px）下主视图会偏窄，属于可接受取舍。
* 列表视图的窗口是「锚点前一天起 120 天」，搜索只在这段窗口内过滤。
* 生成客户端的 `SyncApi` 未用于同步（oneOf 摊平问题，见“生成代码的使用边界”），
  登录/刷新/登出直接用 `AuthApi`（见 `core/auth/auth_gateway.dart`）；
  账号与设备管理（`GET/PATCH /v1/me`、`GET/DELETE /v1/devices`）走
  `core/auth/account_gateway.dart` + `core/auth/devices_controller.dart`，
  UI 在设置页「设备」区（`features/settings/devices_section.dart`）。
* Windows 上数据库文件在 `%APPDATA%` 的 app support 目录；测试用 `NativeDatabase.memory()`。
* **已在本机实跑**（Windows Server 2022 + Visual Studio 2026 + Flutter 3.50.0）：
  `flutter build windows --debug/--release` 均成功，`goodday.exe` 启动正常（写设置与
  sqlite、单实例托盘宿主）；`integration_test` 端到端跑通注册/同步/登出/重登。
  仍需真机确认的是**通知类**行为（托盘点击、Toast 弹出、`Ctrl+Alt+N`、开机自启），
  这些依赖真实交互与系统通知中心，自动化脚本无法覆盖。
* **Android 已实跑构建**（同一台机器）：`flutter build apk --debug` / `--release` /
  `--release`（AAB）均成功（173 MB / 63.7 MB / 62.2 MB），产物结构、签名、ABI、
  `libsqlite3.so`、AOT `libapp.so`、合并清单里的通知 receiver 与 WorkManager 组件
  都已用 `aapt2` / `apksigner` / bundletool 校验通过，
  详见上面「5）Android 构建产物校验」。但**没有任何 Android 设备或模拟器可跑**，
  所以 Android 上的实际行为（通知弹出、权限弹框、重启后恢复、WorkManager 触发）
  仍属未验证；同时构建期修掉了三个真实缺陷（清单注释非法、小内存机器 Kotlin 缓存失败、
  release 包丢通知图标）。
* **Windows MSIX 已实跑装-跑-卸**（同一台机器）：`dart run msix:create` 产出 14.72 MB
  的 `goodday.msix`，identity 与版本、`startupTask`、capabilities、签名与时间戳都用
  `AppxManifest.xml` + `signtool` 核过；信任自签名证书后 `Add-AppxPackage` 装成功、
  从开始菜单能拉起进程、`Remove-AppxPackage` 干净卸载（详见「6）Windows MSIX 安装包」）。
  MSIX 版的开机自启走清单 `startupTask`（默认关闭），与绿色版的 `HKCU\...\Run`
  是两套机制，这一条仍需真人到「设置 → 应用 → 启动」里点一次确认。
* 服务端单请求 CPU ≤ 10ms，客户端因此承担全部 RRULE 展开成本，窗口过大时由 `maxInstances` 截断。
* 提醒只在**本机**调度：卸载应用、清除数据会丢掉已调度的通知；多设备登录时每台设备
  各自展开、各自调度，不会互相去重。
* Windows 完全退出后不会重算 14 天窗口（已排定的通知仍会响）；靠开机自启 + 托盘常驻缓解。
* Android 的厂商省电策略无法用纯 Dart 关闭，只能引导用户手动设置；极端情况下
  AlarmManager 仍可能被 ROM 延迟。
* 通知 id 是 31 位哈希，理论上有碰撞可能（约 10⁹ 空间）；碰撞时两条件只会互相覆盖，
  诊断面板里能看到实际条目数，便于发现异常。
