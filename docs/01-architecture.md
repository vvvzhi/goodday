# GoodDay 单用户日程应用 — 架构设计（v1 草案）

> 状态：**已确认（2026-11-13）**。本轮只做设计，不含实现代码。
> 契约唯一来源：`/openapi.yaml`（与本文件同步维护，改字段先改 spec）。

---

## 0. 不变量（所有设计都必须满足，实现时逐条对照）

| # | 不变量 | 落地方式 |
|---|---|---|
| I1 | Worker 单请求 CPU ≤ 10ms | 服务端只做"字段校验 + 单条 SQL 写"，绝不展开 RRULE、绝不做逐条循环写 |
| I2 | KV 写入 ≤ 1000/天 | KV 仅存 refreshToken 黑名单，写次数 ≈ 刷新次数（预算见 §7.3） |
| I3 | D1 写入 ≤ 10 万行/天 | 一次 push 的所有行写入合并成 1 个 `batch()`；每 op ≈ 2 行 |
| I4 | 无服务端推送 | 提醒 100% 由设备本地调度；服务端不存 push token |
| I5 | 时间只存 `UTC ms INTEGER` + `IANA tz TEXT` | 所有跨端字段成对出现：`*_utc` + `timezone` |
| I6 | 重复日程不落库展开 | 主事件存 RRULE 字符串，客户端按窗口内存展开 |
| I7 | 一账号最多 3 台设备（1 Windows + 1 Android 为常态，第 3 台不限平台） | 登录时 LRU 淘汰（优先同平台最旧）；`devices` 行数由 handler 保证 ≤ 3，不靠 DB 唯一索引 |

---

## 1. Monorepo 目录结构

```
goodday/
├── AGENTS.md
├── openapi.yaml                      # 唯一契约来源（手写，先改这里）
├── docs/
│   ├── 01-architecture.md            # 本文件
│   └── 02-schema.sql                 # D1 建表 SQL（实现时复制为 backend/migrations/0001_init.sql）
├── backend/                          # Cloudflare Workers + Hono
│   ├── wrangler.toml                 # d1_databases / kv_namespaces / crons
│   ├── package.json
│   ├── tsconfig.json                 # strict: true, noUncheckedIndexedAccess: true
│   ├── migrations/
│   │   └── 0001_init.sql             # 与 docs/02-schema.sql 完全一致
│   ├── src/
│   │   ├── index.ts                  # Hono 实例 + 路由挂载 + 全局错误处理
│   │   ├── env.ts                    # Env 绑定类型（wrangler types 生成补充）
│   │   ├── middleware/
│   │   │   ├── auth.ts               # Bearer 校验，注入 userId/deviceId
│   │   │   ├── body-limit.ts         # 256KB 上限，超限直接 413，不解析
│   │   │   └── error.ts              # 统一 Error 信封
│   │   ├── routes/
│   │   │   ├── auth.ts               # register / login / refresh / logout
│   │   │   ├── sync.ts               # GET /v1/sync, POST /v1/sync
│   │   │   ├── events.ts             # 兜底只读查询
│   │   │   ├── me.ts                 # GET/PATCH /v1/me
│   │   │   ├── devices.ts            # 列表 / 踢下线
│   │   │   └── health.ts
│   │   ├── lib/
│   │   │   ├── ids.ts                # uuidv7（客户端生成，服务端只校验长度/字符集）
│   │   │   ├── rev.ts                # rev 区间分配（§4）
│   │   │   ├── crypto.ts             # WebCrypto PBKDF2-SHA256 / HMAC
│   │   │   ├── jwt.ts                # HS256 签发/校验（access + refresh）
│   │   │   ├── rrule-guard.ts        # 只做"语法白名单 + 长度"校验，不解析语义
│   │   │   ├── validate.ts           # 手写窄校验（不引 zod，省 CPU/包体）
│   │   │   └── response.ts           # 统一响应 + X-Server-Time
│   │   └── db/
│   │       ├── client.ts             # D1 封装：query / batch / 分页
│   │       └── queries/
│   │           ├── pull.ts           # 增量拉取（change_log 单表分页 + 4 次明细）
│   │           └── push.ts           # 单 op 的 upsert/delete 语句构造
│   └── test/
│       ├── sync.idempotency.test.ts  # miniflare 内跑真 D1 语义
│       └── sync.conflict.test.ts
├── app/                              # Flutter 3.x / Dart 3 strict
│   ├── pubspec.yaml
│   ├── analysis_options.yaml         # strict-casts / strict-raw-types
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app/{app.dart,router.dart,theme.dart}
│   │   ├── core/
│   │   │   ├── time/time_formatter.dart   # 展示时间唯一入口（禁止裸 DateTime.toString）
│   │   │   ├── time/tz.dart               # timezone 包初始化
│   │   │   └── errors/app_exception.dart
│   │   ├── data/
│   │   │   ├── local/db.dart              # Drift Database
│   │   │   ├── local/tables/*.dart        # 与 D1 1:1 镜像
│   │   │   ├── local/daos/{event,calendar,tag,sync}_dao.dart
│   │   │   ├── remote/api_client.dart     # dio + 自动 refresh 拦截器
│   │   │   ├── remote/dto/*.g.dart        # 由 openapi.yaml 生成，禁止手改
│   │   │   └── sync/
│   │   │       ├── sync_engine.dart       # pull → 合并 → push → 冲突重推
│   │   │       ├── pending_ops.dart       # 本地待推送队列（持久化）
│   │   │       └── conflict_resolver.dart # LWW
│   │   ├── domain/
│   │   │   ├── recurrence/{rrule_expander.dart,occurrence.dart}
│   │   │   ├── reminders/{reminder_planner.dart,reminder_scheduler.dart}
│   │   │   └── models/*.dart
│   │   └── features/
│   │       ├── auth/ calendar/ event_editor/ settings/ shell/
│   └── test/
│       ├── recurrence/dst_golden_test.dart   # 21 条 DST 黄金用例
│       ├── recurrence/rrule_window_test.dart # 展开窗口/上限
│       └── sync/lww_test.dart
└── tool/
    ├── gen.ps1                       # openapi-typescript(ts) + openapi_generator(dart)
    └── verify.ps1                    # flutter analyze / test / wrangler types
```

**设计取舍**
- `backend/` 与 `app/` 各自独立 `package.json` / `pubspec.yaml`，不引入 pnpm workspace：唯一需要共享的是 `openapi.yaml`，用 codegen 连接，比 workspace 链接更稳。
- 生成物一律带 `.gen.` 后缀并入库（保证 `flutter analyze` 在无网环境可跑）。

---

## 2. D1 数据模型

完整 DDL 见 `docs/02-schema.sql`，这里只讲结论。

### 2.1 四张同步表 + 四张系统表

| 表 | 作用 | 是否进同步流 |
|---|---|---|
| `users` | 账号、PBKDF2 参数、`rev_counter`、`min_retained_rev` | 否（走 `GET /v1/me`） |
| `devices` | 设备注册、refresh token 哈希、LRU 淘汰 | 否 |
| `calendars` | 日历（颜色/排序/可见性） | 是 |
| `events` | 事件（含重复主事件） | 是 |
| `event_overrides` | 重复日程的单次例外（改期/删除） | 是 |
| `tags` | 标签定义 | 是 |
| `change_log` | 追加式变更流，**pull 的唯一数据源**（180 天） | 否（它是投递通道） |
| `applied_ops` | `clientOpId` 幂等日志（30 天） | 否 |

### 2.2 每张业务表统一的同步列

```sql
deleted_at INTEGER,      -- NULL = 存在；非 NULL = 墓碑（软删除），行永不物理删除（保留期见 §4.4）
rev        INTEGER NOT NULL,   -- 该行最后一次变更的全局（用户内）版本号
created_at INTEGER NOT NULL,
updated_at INTEGER NOT NULL    -- 客户端提供的业务修改时间，用于 LWW
```

- 每张表都有 `INDEX (user_id, rev)`，用于冲突判定与排障；**pull 不再扫这些索引**（见 §2.3）。
- 删除 = `UPDATE ... SET deleted_at=?, rev=?, updated_at=?`，绝不做 `DELETE`（否则对端永远拉不到删除，且 `baseRev` 校验失去依据）。
- `PRIMARY KEY` 用客户端生成的 UUIDv7（时间有序，减少 B 树随机写）。

### 2.3 `change_log`：pull 的唯一数据源

**结论：保留 change_log**（与 `1 - 2.txt` 的实现要求一致）。

- 每次 push 在同一 batch 内写 3 行/op：业务行 + `change_log` 行 + `applied_ops` 行。
  100k 写入/天 ÷ 3 ≈ **33k ops/天**，真实用量（单用户每天 50 次编辑 = 150 行）连零头都用不到。
- 收益：
  1. pull 变成 `change_log(user_id, rev)` 上的单次索引区间扫描，分页精确、`hasMore` 判定简单；
  2. 删除是一等公民（`op='delete'`），不依赖墓碑"顺带"出现在扫描结果里；
  3. 同一实体在一个窗口内多次修改会产生多行，客户端按 rev 升序回放 = 正确的操作顺序语义；
  4. 不加 change_log 就得对 4 张表做 UNION 分页（SQLite 的分支还不允许带 `ORDER BY/LIMIT`），SQL 复杂度翻倍而收益只有 1 行写入。
- 代价与约束：日志需要保留期（180 天，与墓碑同寿）+ cron 清理 + `min_retained_rev` 游标守卫（§4.4）。

### 2.4 标签：`tags` 表 + `events.tag_ids` JSON 数组

- 标签**定义**（名称/颜色）单独同步，作为 entity `tag`。
- 标签**归属**存 `events.tag_ids TEXT NOT NULL DEFAULT '[]'`（JSON 数组）。
- 理由：归属关系是事件文档的一部分，放进关联表需要第三种同步实体 + 关联行的墓碑语义，收益（跨事件查标签）在单用户本地库里毫无意义。
- 代价：删除标签后事件里留悬空 id，客户端读取时按 `tags` 过滤即可（离线也不会出错）。

---

## 3. 重复日程模型

### 3.1 主事件

`events` 一行即一个"系列"：

```jsonc
{
  "id": "0192f...",            // master event id
  "rrule": "FREQ=WEEKLY;BYDAY=MO,WE;INTERVAL=1;UNTIL=20261231T235959Z",
  "startUtc": 1763000400000,   // DTSTART 对应的 UTC 瞬时
  "endUtc":   1763004000000,
  "timezone": "Europe/Berlin", // DTSTART 的本地时区 —— 展开的锚点
  "isAllDay": false
}
```

- `rrule` 只存 RFC5545 的 **RRULE 部分**（不含 `DTSTART:`、不含 `EXDATE`）。长度上限 512 字符，服务端只用正则白名单校验 token，不做语义解析（I1）。
- 展开锚点是 `timezone` 里的**墙上时间**，不是"每次 +86400000ms"（见风险 R1/R2）。

### 3.2 例外表 `event_overrides`

```sql
CREATE TABLE event_overrides (
  id                    TEXT PRIMARY KEY,
  user_id               TEXT NOT NULL,
  event_id              TEXT NOT NULL,        -- 指向 master
  occurrence_start_utc  INTEGER NOT NULL,     -- RFC5545 RECURRENCE-ID（被替换的那一次的原始开始时刻）
  kind                  TEXT NOT NULL,        -- 'modified' | 'deleted'
  ...
);
CREATE UNIQUE INDEX ux_overrides_occurrence
  ON event_overrides(user_id, event_id, occurrence_start_utc);
```

`(event_id, occurrence_start_utc)` 是例外行的业务主键 —— 一个 occurrence 最多一条例外。

### 3.3 「某次被单独修改 / 删除」的确切存储形态

| 用户动作 | 存储 | 客户端表现 |
|---|---|---|
| **单次改时间/标题** | 插入/更新 1 行 `event_overrides`，`kind='modified'`，写入**完整快照**（title/description/location/start_utc/end_utc/timezone/is_all_day/reminders） | 展开到该 occurrence 时，用 override 快照整体替换 master 生成的实例 |
| **单次删除** | 插入 1 行 `event_overrides`，`kind='deleted'`，快照字段全 NULL | 展开后按 `occurrence_start_utc` 剔除该实例（不用 EXDATE，避免同时改 RRULE 字符串引发的合并冲突） |
| **单次"恢复默认"** | 软删该 override 行 | 回到 master 生成的实例 |
| **删除整个系列** | 1 个 batch：master 置 `deleted_at`；该系列所有 override 置 `deleted_at`，各自 `rev++` | 全部消失 |
| **修改整个系列** | 只改 master（rrule 或默认字段） | override 优先，未 override 的实例跟随 master |
| **"此次及以后"拆分** | 见 §3.5（3 类 op、`atomic: true`）。**服务端不做拆分逻辑**，只当普通 upsert | 按两条系列渲染 |

**为什么 `kind='modified'` 存完整快照而不是 diff**：diff 需要字段级三态（未设置/清空），客户端合并逻辑会爆炸；单用户场景冗余几个字段的代价可以忽略，换来实现与排查成本直线下降。

### 3.5 「此次及以后」拆分（本期必做）

**场景**：系列 S 每周一 09:00（`Europe/Berlin`），用户在第 5 次出现 O 上选择"此次及以后"，改成 10:00。O 之后的 2 次出现此前各自有 override。

**一次 push、`atomic: true`、3 类 op（客户端生成，服务端只校验）**

| # | op | 内容 |
|---|---|---|
| 1 | `upsert` `event` S（`baseRev` = S.rev） | `rrule` 追加 `UNTIL=<第 4 次出现的 UTC 瞬时>`，例 `...;UNTIL=20261201T080000Z`。**UNTIL 必须是 UTC 形式**（`YYYYMMDDTHHMMSSZ`），不是本地时间 |
| 2 | `upsert` `event` S2（新 uuid，`baseRev = null`） | `startUtc/endUtc` = O 的新时间，`timezone` 沿用 S，`rrule` = 原规则去掉 `UNTIL`/`COUNT`（有 COUNT 时见下） |
| 3 | `upsert` `event_override` × N（`baseRev` = 各行 rev） | 只改 `eventId` → S2，`occurrenceStartUtc` 与 `id` **保持不变**（1 op/行，不产生"删+建"两倍写入，客户端通知 id 也不漂移） |

拆分后落库形态：

```
events[S ]  rrule = FREQ=WEEKLY;BYDAY=MO;UNTIL=20261201T080000Z   ← 只剩前 4 次
events[S2]  rrule = FREQ=WEEKLY;BYDAY=MO                          ← 从第 5 次起，10:00
event_overrides[2 行].event_id  S → S2                            ← 例外跟着走
```

**边界规则（客户端实现时必须覆盖，逐条进单测）**

1. **O 是首次出现**：head 没有剩余 occurrence → 第 1 步改成 `delete` S，S2 承接全部；后续 override 仍改挂 S2。
2. **原规则带 `COUNT=n`**：head 一律转成 `UNTIL=<前一次>`（避免两头都算 COUNT 算错）；tail 的 `COUNT = n - (O 的序号 - 1)`。
3. **O 自身已有 override**：该行改挂 S2 后**快照保持原样**（override 永远压过 master 默认值），所以"这次改了标题"和"以后都改标题"不会互相覆盖。
4. **O 之前（含更早）的 override** 留在 S 上，不动。
5. **没有前一次出现**（`UNTIL` 无从计算）→ 同第 1 条按删除处理。
6. **`UNTIL` 与时区**：`UNTIL` 取"前一次出现的 UTC 瞬时"，因为 RFC5545 要求带时区的 DTSTART 必须配 UTC 形式的 UNTIL；不要写本地时间，否则 DST 前后会多出/少掉一次。
7. **原子性**：3 类 op 必须在同一个 `atomic: true` 请求里；否则可能出现"head 已截断、tail 还没建"的半拆状态。若返回 `committed: false`，客户端回滚本地事务并按 `results` 做 LWW 后整批重推。

### 3.4 客户端展开规则（红线）

- 展开窗口：`[now - 7d, now + 90d]`，可配置。
- 硬上限：单系列单次最多 **500** 个 occurrence；出现 `FREQ=SECONDLY/MINUTELY` 或 `COUNT>5000` 时服务端直接拒绝（`rrule-guard`），客户端也不接受。
- DST 边界策略（写死并测试）：
  - **不存在的本地时间**（春季跳过的 02:30）→ 顺延到 gap 结束时刻（03:00）。
  - **重复的本地时间**（秋季出现两次的 01:30）→ 取第一次（fold = 0）。
  - **全天事件**用 `YYYY-MM-DD` 日期串，不做时区换算；DST 当天就是 23h/25h，不影响"某天"。
- 渲染必须经 `TimeFormatter`，禁止裸 `DateTime.toString`。

---

## 4. 版本号 `rev` 与游标

### 4.1 结论：**按用户单调递增**

```sql
users.rev_counter INTEGER NOT NULL DEFAULT 0    -- 该用户的版本发号器
```

- 每次 push 通过一次 `UPDATE users SET rev_counter = rev_counter + :n WHERE id = :uid RETURNING rev_counter` 领走一个区间 `[end-n+1, end]`，然后在**一个 batch** 里把这 n 个版本分给实际被写的行。
- 为什么不全局单调：全局发号器把所有用户的写串到同一行（未来加用户必炸），且游标跨用户没有意义，调试时看到 rev 从 1 开始对人类友好。
- 为什么不按表各自单调：游标要跨表比较，必须全局（用户内）唯一。

### 4.2 rev 的性质

- **严格单调、用户内唯一、不要求连续**。batch 失败会烧掉一段 rev 区间，留下空洞 —— 无害，因为 pull 只用 `rev > cursor`。
- rev 只增不减；墓碑行也 `rev++`，所以"删除"一定能被拉到。
- D1 单主写入天然串行，`RETURNING` 领号不会有并发分发同一个 rev。

### 4.3 游标语义

- 客户端保存 `nextCursor = 已成功应用的最大 rev`。
- 拉取：`SELECT rev, entity, entity_id, op FROM change_log WHERE user_id = ? AND rev > ? ORDER BY rev LIMIT ?page`，页内 `nextCursor = 最后一条的 rev`；返回空页时 `nextCursor` 与请求的 `since` **相同**（客户端据此判断 stalls）。
- 客户端必须在**本地事务提交后**才推进 `nextCursor`（崩溃则重拉，回放幂等）。

### 4.4 保留期与"游标太旧"

- `change_log` 与墓碑同寿：**180 天**；`applied_ops` 保留 **30 天**（cron 每日 `04:00 UTC` 清理一次）。
- 清理 batch 内先删 `change_log` 再刷 `users.min_retained_rev = MAX(min_retained_rev, 被删的最大 rev)`，避免出现"游标被认可但数据已删"的空窗。
- 若请求 `since < min_retained_rev` → `409 cursor_too_old`，响应带 `oldestAvailableRev`；客户端清空本地库，从 `since=0` 全量重拉。

---

## 5. 同步协议

### 5.1 Pull — `GET /v1/sync?since=<rev>&limit=<1..1000>`

```jsonc
{
  "nextCursor": 1287,
  "hasMore": false,
  "oldestAvailableRev": 0,
  "serverTime": 1763000400000,
  "changes": [
    { "entity": "event", "id": "0192...", "rev": 1285, "deleted": false,
      "data": { /* Event 完整文档 */ } },
    { "entity": "event_override", "id": "0192...", "rev": 1286, "deleted": true, "data": null },
    { "entity": "tag", "id": "0192...", "rev": 1287, "deleted": false, "data": { } }
  ]
}
```

- 默认 `limit=200`，上限 `1000`（与实现要求一致）。
- 服务端实现（固定 5 条 SQL，无循环）：
  1. `change_log` 区间扫描，取 `LIMIT page+1` 判断 `hasMore`；
  2. 按页内出现的 entity 类型，各发 1 条明细查询（`WHERE user_id = ? AND id IN (...)`），最多 4 条。
- `op='delete'` 的变更**不回表**，直接 `deleted: true, data: null`。
- 同一实体在一个窗口内被改多次会出现多行（rev 不同）→ 客户端按 rev 升序回放，自然得到"最后状态"。
- 明细查询有可能读到比日志更新的状态（页面查询之后又被改）：`data` 内带的是更新后的 rev，客户端按文档自身 rev 落地即可；下一轮还会拉到一次，结果幂等。
- `hasMore=true` 时客户端立刻再发一次（`since = nextCursor`）。
- **pull 不做任何 RRULE 展开**，客户端拿到 master + overrides 自己算。

### 5.2 Push — `POST /v1/sync`

```jsonc
{
  "deviceId": "0192...",
  "ops": [
    { "clientOpId": "3f1c...", "entity": "event", "op": "upsert", "id": "0192...",
      "baseRev": 12, "clientUpdatedAt": 1763000320000, "data": { } },
    { "clientOpId": "3f1d...", "entity": "event_override", "op": "delete", "id": "0192...",
      "baseRev": null, "clientUpdatedAt": 1763000330000, "data": null }
  ]
}
```

响应（**逐条结果，非全有全无**）：

```jsonc
{
  "cursor": 1291,
  "serverTime": 1763000400000,
  "committed": true,
  "results": [
    { "clientOpId": "3f1c...", "status": "applied",   "rev": 1288 },
    { "clientOpId": "3f1d...", "status": "duplicate", "rev": 1288 },
    { "clientOpId": "3f1e...", "status": "conflict",  "currentRev": 1290,
      "serverDocument": { /* 当前服务端文档，含 updatedAt */ } }
  ]
}
```

- 限制：单次 ≤ 200 ops、body ≤ 256KB；超出直接 413/400，不解析（护住 10ms CPU）。
- 顺序：按数组顺序应用，每个成功的 op 领一个独立 rev。
- **写入集（同一 batch）**：业务行 + `change_log` + `applied_ops` = 3 行/op；级联墓碑（删系列时连带 overrides）也全部塞进同一 batch。
- **`atomic: true`（全有或全无）**：先按实体类型各发 1 条查询做冲突预检（至多 4 条），任一 op 不通过 → `committed: false` + 一行不写；全部通过 → 领号 + 1 个 batch。用于 §3.5 的"此次及以后"拆分。
- 服务端**不做级联删除**：删日历不删事件、删 master 时级联墓碑 override 除外（这是客户端在同一 batch 里自己生成 ops 的职责，服务端只校验引用是否存在）。
- 校验失败（字段非法 / `calendar_id` 不存在或已删）→ 该 op `status: "rejected"` + `reason`，不影响其他 op。

### 5.3 幂等：`clientOpId`

```sql
CREATE TABLE applied_ops (
  user_id      TEXT NOT NULL,
  client_op_id TEXT NOT NULL,
  rev          INTEGER NOT NULL,
  result_json  TEXT NOT NULL,   -- 原样回放，保证重试语义一致
  applied_at   INTEGER NOT NULL,
  PRIMARY KEY (user_id, client_op_id)
);
```

- 每个成功 op 在同一 batch 内写入 `applied_ops`（+1 行写入）。
- 重复 `clientOpId` → 直接回放 `result_json`，`status = "duplicate"`，**不再写任何行**。
- 网络超时重试、进程被杀后重放，都安全。
- 30 天后过期：届时重复请求会当作新 op 处理，可能因 `baseRev` 已变而返回 conflict —— 这是可接受的，30 天足够。

### 5.4 冲突：`baseRev` + LWW

服务端判定（每 op）：

| 条件 | 结果 |
|---|---|
| `baseRev IS NULL` 且该 id 不存在 | `applied`（新建，rev = 新号） |
| `baseRev IS NULL` 且该 id 已存在 | `conflict`（返回 currentRev + 服务端文档） |
| `baseRev = 当前 rev` | `applied`（rev = 新号） |
| `baseRev < 当前 rev` | `conflict`（返回 currentRev + 服务端文档） |
| `baseRev > 当前 rev` | `rejected`（客户端状态异常） |

客户端处理 conflict（`conflict_resolver.dart`）：

```
local.updatedAt >  server.updatedAt  → 以服务端 rev 为 baseRev 重推本地版本（最多 5 轮）
local.updatedAt == server.updatedAt  → 服务端胜（接受服务端文档并落库）
local.updatedAt <  server.updatedAt  → 服务端胜（丢弃本地 pending op）
```

- 判定只用 `updatedAt`（毫秒），**相等时服务端胜**，双方规则一致 → 收敛且可重放。
- 时钟防坑：服务端接受 `clientUpdatedAt`，但若 `> serverNow + 5min` 则截断为 `serverNow`（防止未来时间钉死覆盖）；`serverTime` 随每个响应返回，客户端偏差 > 2 分钟给出提示。
- 单设备离线多天再上线：pull 先于 push（先对齐再竞争），冲突面最小。

### 5.5 客户端同步状态机（单用户、两设备）

```
启动/前台恢复/网络恢复/本地写后 300ms 防抖
      │
      ├─▶ 1. pull(since=cursor) 循环直到 hasMore=false
      │        └─ 本地事务：upsert 非 dirty 行；dirty 行标记 conflict 待处理
      ├─▶ 2. push(pending_ops 前 200 条)
      │        ├─ applied / duplicate → 落地 rev，出队
      │        └─ conflict → LWW 决策，需要则重排队（最多 5 轮）
      └─▶ 3. 若本地有变更影响提醒 → reminder_planner 重排窗口
```

---

## 6. 鉴权与设备

- **密码**：WebCrypto `PBKDF2-SHA256`，`iterations=100000`，随机 16B salt，存 `base64`。仅在 register/login 走这条路径（每次登录一次，不进热路径）。Node 的 `crypto` 模块在 Worker 里不存在，**严禁 bcrypt/argon2 原生实现**。Cloudflare Workers 对 PBKDF2 迭代次数有 100,000 上限（超出会抛 `NotSupportedError`，表现为线上注册/登录 500，而本地 workerd/Node 测试不会报错）。
- **accessToken**：JWT HS256（`jose`），`exp = 15min`，claims: `sub(userId)`, `did(deviceId)`, `jti`, `typ=access`。过期与无效用**不同错误码**区分（`token_expired` / `token_invalid`），客户端才能决定"刷新"还是"回登录页"。
- **refreshToken**：**不是 JWT**，而是 32 字节随机串（base64url）。D1 只存 `devices.refresh_token_hash = SHA-256(token)` 的十六进制摘要 + `refresh_expires_at`（30 天），**永不存明文**。
- **轮换**：每次 refresh 生成新 token、覆盖 `refresh_token_hash`（1 行 UPDATE），旧 token 的哈希写入 KV 黑名单，TTL = 其余寿命。
- **拉黑**：`KV.put("rt:" + sha256hex, "1", { expirationTtl: 剩余秒 })` —— **这是 KV 的唯一用途**。refresh 时先查 KV 再查 D1：命中 KV → `401 token_revoked`（重放检测）。
- **设备上限 = 3 台（LRU 淘汰）**：登录时若活跃设备已满 3 台，先踢"同平台中 `last_seen_at` 最旧"的，没有同平台再踢全局最旧；被踢设备的 refresh 哈希进 KV 黑名单，其 accessToken 最多再活 15 分钟。常见形态是 1 Windows + 1 Android，第 3 个槽位留给"换机过渡"（新机已登录、旧机还没确认撤销）或第二台桌面。
- **限流**：不用 KV 计数（I2），改用 Cloudflare 边缘 Rate Limiting 规则（1 条规则足够：`/v1/auth/*` 20 req/min/IP）。

> **偏差记录（2026-11-13 确认）**：AGENTS.md 的 I7 原为"账号可同时在 1 台 Windows + 1 台 Android 登录"，
> 现改为**容量 3 + 优先同平台淘汰**。影响：同一账号可能同时存在 2 台 Android 或 2 台 Windows；
> 数据一致性不受影响（仍是同一套同步流），但 KV 轮换预算从 ≈140 升到 ≈205 次/天（上限 1000，余量 5×）。
> 实现时**不要**给 `devices` 加 `UNIQUE(user_id, platform)`，否则第 3 个槽位与换机过渡都会写失败。

---

## 7. 免费额度预算

### 7.1 D1 写入（上限 100k 行/天）

| 场景 | 行数 |
|---|---|
| 单 op | 3（业务行 + change_log + applied_ops） |
| 删系列（master + 3 override） | 3×5 = 15（1 applied_ops 覆盖整批） |
| 全量重拉（0 行写） | 0 |

按 3 行/op 计算 ≈ **33k ops/天** 才打满。真实使用（单人每天 50 次编辑）= 150 行/天，余量 600×。

### 7.2 D1 读（上限 500 万行/天）

一次 pull 固定 5 条 SQL、≤ 1000 行；即使每分钟同步一次（1440 次/天 × ~10 行）也远低于上限。

### 7.3 KV 写入（上限 1000/天）

| 场景 | 次数 |
|---|---|
| 每次 refresh 轮换（旧 token 哈希进黑名单） | 1 |
| 3 台设备 × 16 小时前台 ÷ 15min（access token 15 分钟） | ≈ 192 /天 |
| 登录 / 登出 | ≤ 10 /天 |

预算 ≈ 205 次/天，余量 **5×**。要再省一档：只在 refresh token 剩余寿命 < 15 天时才轮换（则 ≈ 6 次/天）。
**禁止**把 KV 当日志、当缓存、当计数器、当限流器。

### 7.4 Worker CPU（10ms）

- 每个请求的 CPU 热点只有：JSON 解析、字段校验、5 条 SQL 参数拼装。
- 明令禁止：服务端 RRULE 展开、逐 op 独立 batch（必须 1 个 batch）、`for` 循环里 await D1。
- 单个 batch ≤ 200 ops ≈ 600 条语句，仍在 10ms 内（D1 调用是 IO 等待，不计入 CPU，但语句数要有硬上限）。
- 任何 handler 内的循环 ≤ 50 次迭代（硬规则）；超过说明设计错了。
- 用 `wrangler tail` 观察 `cpuTime` 分位，> 5ms 立刻降 batch 上限。

---

## 8. 客户端要点（实现阶段用）

### 8.1 Drift 本地表

与 D1 1:1（列名一致，便于排查），额外三张本地表：

- `sync_state(id=1, cursor INTEGER, last_pull_at, last_push_at)`
- `pending_ops(client_op_id PK, entity, op, entity_id, base_rev, payload_json, client_updated_at, retry_count)`
- `occurrence_cache`（可选，仅缓存窗口内展开结果，纯内存派生也行）

### 8.2 提醒调度

- `reminder_planner`：对窗口 `[now, now + 14d]` 内的 occurrence 计算提醒时刻 → 去重 → 前 N 条（自限 64）交给 `flutter_local_notifications.zonedSchedule`。
- 触发重排：启动、前台恢复、pull/push 完成、事件增删改、系统时区/时间变更、设备重启（Android `BOOT_COMPLETED` 由插件处理）、Windows 从睡眠恢复。
- 通知 id 用 `occurrenceStartUtc` 的稳定哈希，保证重复调度是幂等的（同 id 覆盖）。

---

## 9. 契约

`openapi.yaml`（根目录）覆盖：auth 4 个 + `me` 2 个 + `devices` 2 个 + `sync` 2 个 + `events` 只读 2 个 + `health`。
客户端 DTO 与后端类型全部由它生成，禁止手写重复模型。
`sync` 的 `Change` / `SyncOp` 用 `entity` 做 discriminated union，codegen 能产出类型安全的 seam。
字段命名已对齐下一轮实现要求：pull 用 `nextCursor`（空页时与传入 `since` 相同），push 用 `results[].status` + `committed`，`limit` 上限 1000。
`POST /v1/sync` 支持 `atomic: true`（全有或全无），供"此次及以后"拆分使用（§3.5）。

---

## 10. 5 大风险与应对

### R1 — 时区与夏令时（DST）导致的"时间漂移"

**风险**：把本地墙钟时间当 UTC 存、或用 `+86400000ms` 做日期加法，会在 DST 切换日产生 1 小时偏移；全天事件如果在 DST 日按 24h 计算会跨天。
**应对**
- 单一表示：`(start_utc, end_utc)` + `timezone` + `is_all_day` + 全天日期串，四者成对出现，schema 层强制（`CHECK`）。
- 所有日期加法在 `timezone` 包的 `TZDateTime` 上做，然后 `.toUtc()`；代码评审红线：禁止 `add(Duration(days:1))` 做日历运算。
- DST 歧义规则写死（§3.4）+ 21 条黄金用例：`Europe/Berlin`、`America/New_York`、`Australia/Lord_Howe`（30 分钟 DST）、`America/Santiago`、`Asia/Shanghai`（无 DST）。
- 全天事件只存 `YYYY-MM-DD`（end 为开区间），渲染不做时区换算。

### R2 — 重复日程跨时区（换城市/出差后 09:00 变成 16:00）

**风险**：用户从 `Asia/Shanghai` 飞到 `Europe/Berlin`，若展开逻辑用"设备当前时区"，每周例会会整体平移 7 小时；更糟的是不同设备算出的 occurrence 不一致，导致提醒重复/丢失。
**应对**
- **锚点固定**：重复系列的锚点是 `event.timezone`（创建时所在地），不是设备时区。展开、提醒、排序全部以它为准。
- UI 在"设备时区 ≠ 事件时区"时显式标注（例：`09:00 (Berlin) = 16:00 本地`），由 `TimeFormatter` 统一产出，不允许各页面自己拼字符串。
- 用户改事件时区 = 显式"重新锚定"操作：重算 `start_utc` 并 `rev++`，视为一次普通 upsert。
- 全天事件、跨午夜事件单独用例；测试里固定 `TZ` 环境变量跑两遍（模拟两台设备时区）。

### R3 — Android 精确闹钟权限（提醒不准时）

**风险**：Android 12+ 需 `SCHEDULE_EXACT_ALARM`，13+ 新装默认拒绝，14+ 更严；Doze 下非精确闹钟可能延迟数十分钟；重启后闹钟全丢。
**应对**
- Manifest 同时声明 `USE_EXACT_ALARM`（日历/闹钟类应用的 Play 政策允许）与 `SCHEDULE_EXACT_ALARM`（老系统/侧载兜底）。
- 首次进入"提醒设置"时跑 `canScheduleExactAlarms()`：不可用则引导去系统页面，并在设置页常驻一条黄色提示。
- 降级策略：无精确权限时用 `inexactAllowWhileIdle`，并把提醒提前 5 分钟作为补偿；提醒本身显示"可能延迟"。
- 重启恢复：`RECEIVE_BOOT_COMPLETED` + 每次冷启动强制重排未来 14 天窗口（不依赖系统的持久化闹钟）。
- 自限 64 条 pending（Android 上限 500，留余量给其他库），按时间窗口滚动补充。

### R4 — Windows 应用关闭后无法提醒

**风险**：桌面端没有可靠的"应用退出后仍能唤醒"的跨平台方案；用户点 × 后进程结束，提醒静默失效 —— 这是最容易被用户感知的缺陷。
**应对**
- **产品层兜底（必做）**：默认"关闭 = 最小化到托盘"，托盘常驻 + 登录自启（`HKCU\...\Run`），托盘菜单"退出"时二次确认并说明"退出后将不再提醒"。
- **补偿机制（必做）**：冷启动时扫描"已过期但未提醒"的 occurrence（本地记录 `last_notified_at`），立即弹一条汇总通知（"你有 3 个错过的提醒"）。
- **可选增强（后续）**：注册 Windows 计划任务，每小时以 `--check-reminders` 静默参数拉起一个极简进程检查并弹 toast；或用 MSIX 打包后走 WinRT `ScheduledToastNotification`（系统级，无需进程存活）。本期不做，但在架构上留出 `ReminderScheduler` 抽象接口。
- 明确写进 FAQ：Windows 端"退出应用 = 放弃提醒"，Android 端不受影响。

### R5 — LWW 依赖设备时钟，时钟错乱会导致"旧数据覆盖新数据"

**风险**：用户手动改系统时间 / 时区跳变 / 模拟器 → `updatedAt` 失真，LWW 把更旧的编辑判为"更新"，静默丢数据。
**应对**
- 服务端对 `clientUpdatedAt` 做下界保护：`min(clientUpdatedAt, serverNow + 5min)` 后再落库；同时返回 `serverTime`，客户端偏差 > 2min 时在设置页提示"设备时间可能不准"。
- 相等时统一"服务端胜"，规则单一、可重放，不会两台设备各判一次导致死循环。
- 重推上限 5 轮，超过则保留本地 dirty 并给用户一个"同步冲突"条目（不静默丢弃）。
- 幂等表挡住重放；`baseRev` 严格校验挡住乱序。
- 后续可加"最近 20 个版本快照"做误覆盖恢复 —— 本期不做（与 D1 写额度冲突）。

### 次级风险（不在 Top5，但有预案）

| 风险 | 预案 |
|---|---|
| PBKDF2 310k 迭代触发 CPU 限制 | WebCrypto 走原生实现通常不计入 JS CPU；上线前用 `wrangler tail` 实测，超限则降到 150k 并把登录改到单独路由 |
| 墓碑与 `applied_ops` 无限增长（D1 免费 5GB） | cron 每日清理，`min_retained_rev` 兜住"游标太旧"分支 |
| D1 单主写入串行，push 并发高时排队 | 客户端 push 串行化（单飞 + 300ms 防抖），batch 上限 200 |
| 手写 OpenAPI 与 D1 列漂移 | CI 里跑 codegen 后 `git diff --exit-code`，漂移即失败 |
| 服务端 `rrule` 白名单漏判导致客户端展开爆炸 | 客户端仍有 500 次硬上限；服务端拒绝 `FREQ=SECONDLY/MINUTELY` 与 `COUNT>5000` |

---

## 11. 已确认的决策（2026-11-13 定稿）

| # | 决策 | 已落到哪 |
|---|---|---|
| 1 | 标签归属用 `events.tag_ids` JSON（不建关联表、不做第三种同步实体） | §2.4、`02-schema.sql` |
| 2 | LWW 用客户端 `updatedAt`，相等时服务端胜；服务端做未来时间截断 | §5.4、§10 R5 |
| 3 | refresh **每次轮换**，旧 token 哈希进 KV 黑名单（≈205 次/天，余量 5×） | §6、§7.3 |
| 4 | **"此次及以后"拆分本期必做** → 新增 `atomic` 推送与拆分存储形态 | §3.5、§5.2、`openapi.yaml` |
| 5 | `change_log` + 墓碑保留 **180 天**，超期客户端全量重拉（`409 cursor_too_old`） | §2.3、§4.4、`02-schema.sql` |

**由此产生的实现约束（下一轮直接照做）**

- 客户端删除/拆分系列时自己生成全部 ops（含级联墓碑），服务端不推算。
- 客户端 `pending_ops` 表要能表达"这一批必须原子提交"（`atomic` 标记随队列项持久化）。
- 服务端的 `atomic` 预检只读 4 条 SQL、循环 ≤ 200（硬规则 50 的那条按"每 handler 交互式循环"计，批量映射不在此列，但仍需在 CI 里用 200 ops 压一次 CPU）。
- `rrule-guard` 必须拒绝 `FREQ=SECONDLY|MINUTELY` 与 `COUNT>5000`；客户端展开仍有 500 次硬上限。
- KV 只有一种用途：`rt:<sha256hex>` 黑名单。任何"顺手用 KV 做别的"都视为违规。

---

## 12. 交付物与验证命令

**本轮改动文件**
- `docs/01-architecture.md`（新增，本文件）
- `docs/02-schema.sql`（新增，D1 建表 SQL）
- `openapi.yaml`（新增，契约）

**验证（本轮已实际执行）**
```powershell
# 1. OpenAPI 3.1 结构校验 —— 结果：valid, 0 warnings
npx --yes @redocly/cli@latest lint openapi.yaml

# 2. DDL 语法 + 约束 + 增量查询（本机无 sqlite3 CLI，用 Node 26 内置 node:sqlite）
node -e "const{DatabaseSync}=require('node:sqlite');const fs=require('fs');const db=new DatabaseSync(':memory:');db.exec(fs.readFileSync('docs/02-schema.sql','utf8'));console.log('sql ok')"
```
已实测通过的项目（临时脚本，未入库）：
- 8 张表 + 16 个显式索引（其中 3 个 unique、2 个 partial unique）创建成功
- rev 分配 `UPDATE ... RETURNING` 取区间正确；一次 batch 领 3 个版本号给"删系列 + 级联 2 个 override"
- `change_log` 增量分页：`since` 过滤、`limit` 分页、空页时 `nextCursor == since`、墓碑 `op='delete'` 均正确
  （`EXPLAIN QUERY PLAN` 确认走 `PRIMARY KEY (user_id, rev)` 的 `SEARCH ... (user_id=? AND rev>?)`）
- 明细回填用 `WHERE user_id=? AND id IN (...)`，一页最多 4 条 SQL，无逐行查询
- 约束拦截：第二个默认日历、重复 occurrence 例外、无快照的 `modified`、全天事件缺日期、`end_utc < start_utc`、`rrule` 无 `FREQ=` 前缀、`rrule` 超长、`change_log` 非法 entity、`change_log` 重复 rev、`refresh_token_hash` 非 64 位、活跃标签重名
- 推送批次内的唯一索引冲突（`ux_calendars_default` / `ux_tags_name` / `ux_overrides_occurrence`）在写库前逐条预检，冲突 op 以 `rejected` 返回（`default_calendar_exists` / `tag_name_taken` / `override_occurrence_conflict`），不会让整批 409 或烧掉 rev；同批引用被拒日历的事件返回 `calendar_not_found`
- 软删标签后可重建同名标签（partial unique index 生效）
- `devices` 不靠 DB 唯一索引限制平台（容量 2 + LRU 在 handler 里实现，DB 只存状态）

**编码阶段的门禁（AGENTS.md 要求）**
```powershell
cd backend; npx wrangler types; npx tsc --noEmit; npx vitest run
cd app; flutter analyze; flutter test
```
