# Aurea — 前端详细设计（Flutter）

**日期**：2026-12-08
**版本**：v1.5（v1.4 → v1.5：§16 StoreKit 2 自写通道落地——验签、落库顺序、权威对账、撤销处理、超时分档；§9 S9/S10 购买与恢复回调接通）
**依据**：《Aurea-PRD.md》v0.6、《Aurea-M0启动包-工程师交接单.md》、《Aurea-文案体系-v0.1.md》
**配套**：《Aurea-设计系统与动效规范.md》（视觉与动效 token，本文件引用其数值）
**适用范围**：P0（首发提审版本）全量前端；P1 预留接口，不实现
**读者**：Flutter 工程师（1 名全职）+ AI 写码 + 产品

---

## 0. 本文件要解决的问题与不做的事

**要解决**：把 PRD 的产品语言翻译成可以直接写代码的工程规格——分层、状态机、数据表、页面规格、平台能力、测试与验收标准。

**不做**：
- 不重新论证 3D 引擎（M0 双轨验证尚未定案，本设计通过 `stage/` 契约隔离这件事）
- 不写 shader、不写 3D 几何（属 M0 轨 1）
- 不做 P1 功能实现（能量画像、7 天时间轴、反思树、深度报告），但**数据结构与路由为其留位**

**本设计相对 M0 交接单的三处修订**（详见附录 B）：
1. 蓄力进度由 UI 层直接驱动 → 改为由 `RitualController` 驱动，舞台只跟随
2. `ObjectStageController` 补充生命周期与画质接口（暂停/恢复/画质档位）
3. 新增平台通道层（触觉渐强、设备分级、快照），M0 的 `HapticFeedback` 不足以做渐强

---

## 1. 总体架构

### 1.1 分层

```
┌──────────────────────────────────────────────────────────┐
│ 表现层 features/*/ui  ·  Widget + 页面级 Notifier           │
│  只关心"用户看到什么、点了什么"，不写业务规则                    │
└───────────────┬──────────────────────────┬───────────────┘
                │                          │ 仅通过契约
┌───────────────▼──────────┐   ┌───────────▼───────────────┐
│ 领域层 domain/            │   │ 舞台层 stage/               │
│  纯 Dart，零 Flutter 依赖   │   │  3D 或视频，M0 双轨实现      │
│  仪式状态机 / 抽牌 / 时钟   │   │  ObjectStageController     │
└───────────────┬──────────┘   └───────────────────────────┘
                │
┌───────────────▼──────────┐   ┌───────────────────────────┐
│ 数据层 data/              │   │ 平台层 platform/            │
│  sqlite3 / 内容资产 / 仓储   │   │  触觉 / 设备分级 / 快照 / IAP │
└──────────────────────────┘   └───────────────────────────┘
```

### 1.2 依赖规则（Code Review 时按此检查）

| 规则 | 说明 |
|---|---|
| `domain/pure/**` **禁止 import `package:flutter/**`** | 抽牌、时钟、寄存器分配等核心算法必须是纯 Dart，可用 `dart test` 直接跑，不需要 Flutter 环境 |
| `features/**` 不得直接 import `data/db/**` | 只能通过 Repository / Provider 访问数据 |
| `features/**` 不得 import `stage/filament/**` 或 `stage/video/**` | 只能 import `stage/` 根目录的契约文件。**这条是 M0 换引擎不返工的保证** |
| `stage/**` 不得 import `features/**` | 舞台不知道业务存在 |
| `platform/**` 只被 `data/` 或 `core/` 调用 | 页面不直接调平台通道 |

### 1.3 状态管理选型

**Riverpod 3.x（`flutter_riverpod ^3.3.2`，不依赖 codegen）+ `go_router ^17.5.0`。**

理由：
- 依赖注入与生命周期天然适合"页面级状态 + 全局单例（舞台、IAP、通知）"混合的场景
- 纯 Dart 的 `Notifier` 让领域层可单测，不依赖 widget 树
- AI 写码友好：Provider 声明式，样板代码少；**不用 codegen** 是为了彻底不引入 build_runner（数据层已改手写 SQL，见 §7.4，工具链里不再有代码生成这一步）

> ⚠️ 若团队更熟 Provider/Bloc，可替换。但**不要引入 Bloc + 事件溯源那套**——这个产品状态很少，过度抽象会让 AI 生成的代码更难审查。

---

## 2. 目录结构

```
lib/
  main.dart                      # 入口：初始化 → runApp
  app/
    app.dart                     # MaterialApp.router 装配
    router.dart                  # go_router 路由表
    lifecycle.dart               # AppLifecycle 监听（跨日、时区、权益刷新）
    theme.dart                   # 主题装配（引用 design tokens）
  core/
    tokens/                      # 设计 token（颜色/字体/间距/动效）——与设计系统文档一一对应
    result.dart                  # Result<T, E>，禁止跨层抛异常
    clock.dart                   # Clock 抽象（测试可注入时间）
    logger.dart
  domain/
    pure/                        # 零 Flutter 依赖的纯算法
      daily_gate.dart            # 每日一次判定（含时钟回拨策略）
      draw_engine.dart           # 确定性抽牌
      register_picker.dart       # 语气寄存器分配
      seed.dart                  # 生日哈希 / 设备种子
    ritual/
      ritual_state.dart          # RitualPhase / RitualState
      ritual_event.dart          # sealed 事件
      ritual_controller.dart     # 状态机（Notifier）
    models/                      # Card / CardCopy / ObjectSpec / Profile / Draw
    services/                    # 仓储接口（抽象）
  data/
    db/
      schema.dart                # DDL + 迁移表（kSchemaVersion / migrationsFrom）
      app_database.dart          # sqlite3 连接、PRAGMA user_version 迁移、close
      database_factory.dart      # 打开 Documents/aurea.sqlite
    content/
      content_parser.dart        # 纯 Dart 解析（不依赖 rootBundle，可单测）
      content_repository.dart    # rootBundle 加载 assets/content/*.json
    repositories/                # 接口实现（sqlite_ritual_repository.dart）
    iap/
    notifications/
    analytics/
  platform/
    haptics.dart                 # AureaHaptics 抽象 + ChannelHaptics（MethodChannel `aurea/haptics`，
                                 #   Swift 侧未实现时自动降级到 Flutter 离散档位）
    device.dart                  # DeviceInfo / DeviceProbe / ChannelDeviceProbe / DeviceMonitor（迟滞）
    snapshot_channel.dart        # 原生视图快照（3D 轨用，待实现）
    storekit_channel.dart        # StoreKit 2（若插件不满足，见 §16，待实现）
  stage/                         # 沿用 M0 契约
    object_state.dart
    object_stage_controller.dart
    object_stage.dart
    filament/                    # 轨 1（W4 后可能删除）
    video/                       # 轨 2（W4 后可能删除）
  features/
    launch/
    onboarding/                  # hook / birthday / reveal / notify
    ritual/                      # 主场景 + 蓄力交互
    reading/                     # 今日指引
    share/                       # 分享卡片合成与导出
    collection/                  # 灵物收藏架
    paywall/
    settings/
    legal/
  ui/                            # 通用组件（按钮、Sheet、进度环、Toast…）
assets/
  content/
    deck.json                    # 48 张牌元数据
    copy_en.json                 # 288 主文案 + 288 行动建议
    objects.json                 # 8 款灵物元数据
    notifications_en.json        # 通知文案
  fonts/                         # Cormorant Garamond + Inter + OFL 许可
  video/                         # 轨 2 素材
  card_art/                      # 48 张牌面（WebP，≤120KB/张）
tools/
  check_content.dart             # 内容校验器，23 条规则（见 §8.4）
  check_banned_words.dart        # 禁用词扫描（含 UI 字符串，规则 R21）
  sku_manifest.json              # App Store Connect 已配置 SKU 清单
  schemas/                       # copy / deck / objects 的 JSON Schema（见 §8.3）
  wordlists/                     # 禁用词表与 allowlist（见 §8.4.3）
test/
  tools/check_content_test.dart  # 校验器自测：每条规则至少一个反例
```

---

## 3. 状态清单（Provider 全景）

| Provider | 类型 | 职责 | 持久化 |
|---|---|---|---|
| `clockProvider` | 注入 | 时间源，测试可替换 | — |
| `profileProvider` | AsyncNotifier | 生日、seed、灵物命名、当前灵物 | sqlite3 |
| `settingsProvider` | Notifier | 通知时间、动效/触觉/声音开关、onboarding 完成标记 | sqlite3 |
| `deckProvider` | FutureProvider | 牌组 + 文案内容（启动时加载并缓存） | assets |
| `objectCatalogProvider` | FutureProvider | 8 款灵物元数据 | assets |
| `ritualProvider` | Notifier | **仪式状态机（本设计核心）** | 间接 |
| `stageProvider` | Provider | `ObjectStageController` 单例 | — |
| `entitlementProvider` | AsyncNotifier | 已解锁 SKU 集合 | sqlite3 + StoreKit |
| `iapProvider` | Notifier | 商品加载、购买中/失败状态 | — |
| `notificationProvider` | Notifier | 授权状态、下次提醒时间 | sqlite3 |
| `deviceProvider` | Notifier | 画质档位、低电量、热状态 | — |
| `analyticsProvider` | Provider | 埋点上报（TelemetryDeck） | — |
| `shareProvider` | Notifier | 分享卡片合成状态与导出 | — |

**单例与生命周期**：`stageProvider`、`iapProvider`、`notificationProvider` 是全局单例（app 级）；`ritualProvider` 也应是 app 级（跨页面保持仪式状态，避免从阅读页返回时灵物状态丢失）。

---

## 4. 核心：仪式状态机

这是整个前端最关键的一段设计。**仪式状态是唯一真源（single source of truth），舞台是它的视图。**

### 4.1 状态定义

```dart
enum RitualPhase {
  /// 今日尚未进行仪式：灵物休眠
  dormant,

  /// 用户正在长按，charge 0→1
  charging,

  /// 蓄力完成，光从核心扩散（约 400ms）
  igniting,

  /// 抽牌：卡牌从灵物中浮出并翻转
  drawing,

  /// 牌已揭晓，悬浮，等待用户开始阅读
  revealed,

  /// 用户正在阅读指引（文案逐行浮现）
  reading,

  /// 已收下：牌飞入收藏，灵物保持已点亮
  kept,
}

@immutable
class RitualState {
  final RitualPhase phase;
  final double charge;            // 0..1
  final Draw? todayDraw;          // 今日抽牌结果（kept/revealed 时非空）
  final String objectId;          // 当前灵物
  final int seed;                 // 灵物变体种子
  final bool reduceMotion;
  final String? error;            // 面向用户的错误提示（不抛异常）

  const RitualState({/* ... */});
  RitualState copyWith({/* ... */});
}
```

### 4.2 事件

```dart
sealed class RitualEvent {}

class PressStarted extends RitualEvent {}
class PressCancelled extends RitualEvent {}     // 中途松手
class ChargeCompleted extends RitualEvent {}    // charge 达到 1.0
class CardRevealed extends RitualEvent {}       // 舞台回调：牌已翻转完成
class ReadingStarted extends RitualEvent {}
class ReadingCompleted extends RitualEvent {}
class CardKept extends RitualEvent {}
class DayRolledOver extends RitualEvent {}      // 跨日重置
class ObjectSwitched extends RitualEvent { final String objectId; }
```

### 4.3 状态迁移与舞台映射

| 当前 | 事件 | 下一状态 | 舞台 `ObjectPhase` | 舞台调用 |
|---|---|---|---|---|
| dormant | PressStarted | charging | charging | `beginCharge()` |
| charging | 每 tick | charging | charging | `updateCharge(v)` |
| charging | PressCancelled | dormant | dormant | `cancelCharge()` |
| charging | ChargeCompleted | igniting | charging→lit | `completeCharge()` |
| igniting | （400ms 后自动） | drawing | lit→blooming | `playBloom()` |
| drawing | CardRevealed | revealed | revealed | — |
| revealed | ReadingStarted | reading | revealed | — |
| reading | ReadingCompleted | revealed | revealed | — |
| revealed/reading | CardKept | kept | lit | — |
| kept | DayRolledOver | dormant | dormant | `reset()` |
| 任意 | ObjectSwitched | 保持 phase（kept 时保持 lit） | 切换灵物 | `setObject(id, seed)` |

**非法迁移一律丢弃并记日志**，不崩溃。例如 `kept` 状态下收到 `PressStarted`（今日已完成）→ 忽略，并给一个轻微提示"今天已经点亮过了"。

### 4.4 控制器骨架

```dart
class RitualController extends Notifier<RitualState> {
  static const chargeDuration = Duration(seconds: 3);

  Timer? _ticker;
  late final ObjectStageController _stage;

  @override
  RitualState build() {
    _stage = ref.watch(stageProvider);
    ref.onDispose(() => _ticker?.cancel());
    return _restoreInitialState();   // 读今日 draw → kept/revealed；否则 dormant
  }

  void onPressStart() {
    if (state.phase != RitualPhase.dormant) return;
    _stage.beginCharge();
    state = state.copyWith(phase: RitualPhase.charging, charge: 0);
    _ticker = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final next = (state.charge + 0.016 / 3.0).clamp(0.0, 1.0);
      state = state.copyWith(charge: next);
      _stage.updateCharge(next);
      ref.read(hapticsProvider).rampTo(next);        // 触觉随 charge 渐强
      if (next >= 1.0) _complete();
    });
  }

  void onPressCancel() {
    if (state.phase != RitualPhase.charging) return;
    _ticker?.cancel();
    ref.read(hapticsProvider).stop();
    _stage.cancelCharge();
    state = state.copyWith(phase: RitualPhase.dormant, charge: 0);
  }

  Future<void> _complete() async {
    _ticker?.cancel();
    state = state.copyWith(phase: RitualPhase.igniting, charge: 1);
    await _stage.completeCharge();
    await Future.delayed(const Duration(milliseconds: 400));
    final draw = await ref.read(drawServiceProvider).drawForToday();
    state = state.copyWith(phase: RitualPhase.drawing, todayDraw: draw);
    await _stage.playBloom();
    // 舞台翻转完成后回调 → onCardRevealed()
  }
}
```

**为什么把蓄力从 UI 层挪到控制器**（对 M0 示例的修订）：
- 蓄力中途用户可以切后台、切灵物、收到通知——这些都需要状态可恢复、可取消，UI 层 `State` 做不到
- 触觉、音频、舞台三方需要同一份 `charge`，放在控制器里只有一份
- 便于写单测：给定事件序列，断言最终状态与舞台调用顺序（用 fake stage）

**但 `charge` 的高频更新不要重建整棵 widget 树**：`RitualState` 变化频率 60Hz，页面应只在需要的局部用 `ValueListenableBuilder`/select 订阅 `charge`，避免整页 rebuild。

---

## 5. 每日一次：时钟策略（容易出错，必须写清）

**规则**：以**用户设备本地日期**（`YYYY-MM-DD`）为闸门，每天最多一次。

```dart
class DailyGate {
  /// 今日是否可进行仪式
  static bool canDraw({required DateTime now, required Draw? lastDraw}) {
    if (lastDraw == null) return true;
    final today = dateKey(now);
    final last = lastDraw.localDate;         // 存的是当时的本地日期字符串
    if (today == last) return false;          // 同一天：已完成
    if (today.compareTo(last) < 0) return false; // 时钟被回拨：仍视为已完成
    return true;
  }

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
```

| 场景 | 行为 | 理由 |
|---|---|---|
| 同一天重复打开 | 灵物保持 lit，直接展示今日牌 | 仪式已完成，不是"再来一次" |
| 跨过本地 0 点 | 灵物回休眠，可再次仪式 | 正常路径 |
| 用户把系统时间往回拨一天 | **不允许**再抽，界面提示"今天已经点亮过了" | 防止刷牌；同时避免"抽到明天"的怪异状态 |
| 用户把系统时间往前拨 | 允许抽（会记为未来日期），下一次真实日期到来时因 `today < last` 被锁 | 副作用是可能连续两天不能抽。**接受**：防作弊优先；界面在锁住时给出温和解释 |
| 跨时区飞行（日期变早/变晚） | 按新时区本地日期判断 | 简单、与通知时间一致 |
| 夏令时切换日 | 按本地日期字符串判断，23/25 小时日都不影响 | 用日期字符串而非"距上次 ≥24h" |

**跨日检测时机**：① App 启动 ② `AppLifecycleState.resumed` ③ 主场景可见时每 60 秒轻量检查一次（用户长时间停留在前台跨过 0 点）。发现跨日 → 发 `DayRolledOver` 事件 → 灵物 `reset()`。

**通知文案不能承诺"今天还没抽"**——因为用户可能已抽。通知文案统一写成不涉状态的邀请式（见 §15）。

---

## 6. 确定性抽牌

### 6.1 算法

```dart
class DrawEngine {
  static Draw draw({
    required int profileSeed,
    required String localDate,
    required List<String> recentCardIds,   // 近 30 天已抽牌 id，用于去重
    required Deck deck,
  }) {
    final rng = Random(fnv1a64('$profileSeed:$localDate'));
    final pool = deck.cards.where((c) => !recentCardIds.contains(c.id)).toList();
    final candidates = pool.isEmpty ? deck.cards : pool;   // 极端情况兜底
    final card = candidates[rng.nextInt(candidates.length)];

    final orientation = rng.nextInt(100) < 40
        ? Orientation.shadow
        : Orientation.upright;

    final register = RegisterPicker.pick(
      profileSeed: profileSeed, localDate: localDate,
      recentRegisters: /* 近 7 天寄存器，避免连续三天相同 */,
    );

    final copy = deck.copyFor(card.id, orientation, register);
    return Draw(
      localDate: localDate,
      cardId: card.id,
      orientation: orientation,
      register: register,
      copyId: copy.id,            // 例：'stillness.shadow.blunt'
      drawnAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
```

### 6.2 保证与测试点

| 保证 | 测试 |
|---|---|
| 同一 `seed + 日期` 永远同一张牌 | 固定输入跑 1000 次断言一致 |
| 同一天重开 App 展示同一张牌 | 状态从 sqlite3 恢复，不重新抽 |
| 30 天内不重复 | 构造 30 天序列断言无重复；第 31 天允许重复 |
| 牌池为空不崩 | 极端单测 |
| Upright/Shadow 比例约 60/40 | 10 万次采样统计，容差 ±2% |
| **seed 与生日的映射稳定** | 生日 → seed 的哈希算法一旦发布**永不修改**（改了老用户灵物会变）。算法写进 `domain/pure/seed.dart` 并加注释锁死 |

**无生日用户**：`profileSeed` 在首次启动时随机生成并持久化（不是每次启动随机），保证"我的灵物"稳定。

---

## 7. 数据模型与持久化（sqlite3 直连）

> **选型变更（2026-12-08）**：原定 Drift，改为 `sqlite3 ^3.5.2` 直连 + 手写 SQL。原因见 §7.4。

### 7.1 表结构（DDL，与 `lib/data/db/schema.dart` 一致）

```sql
-- profiles：固定 1 行（id = 1）
CREATE TABLE IF NOT EXISTS profiles (
  id                 INTEGER PRIMARY KEY,
  birthday           TEXT,                          -- 'YYYY-MM-DD'
  seed               INTEGER NOT NULL,              -- 灵物变体种子（永不修改）
  object_name        TEXT,                          -- 用户给灵物起的名字
  current_object_id  TEXT NOT NULL DEFAULT 'ember',
  created_at_ms      INTEGER NOT NULL,
  updated_at_ms      INTEGER NOT NULL
);

-- draws：local_date 的 UNIQUE 即"每日一次"的数据库级保证
CREATE TABLE IF NOT EXISTS draws (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  local_date       TEXT NOT NULL UNIQUE,            -- 'YYYY-MM-DD'
  card_id          TEXT NOT NULL,
  orientation      TEXT NOT NULL,                   -- 'upright' | 'shadow'
  register         TEXT NOT NULL,                   -- 'blunt' | 'hushed' | 'bright'
  copy_id          TEXT NOT NULL,                   -- A/B 主键
  copy_revision    INTEGER NOT NULL,                -- §8.2 双版本号之一
  content_version  INTEGER NOT NULL,                -- §8.2 双版本号之二
  object_id        TEXT NOT NULL,
  drawn_at_ms      INTEGER NOT NULL,
  dwell_ms         INTEGER NOT NULL DEFAULT 0,      -- 阅读时长
  kept_at_ms       INTEGER,
  shared_at_ms     INTEGER
);

CREATE TABLE IF NOT EXISTS entitlements (
  sku              TEXT PRIMARY KEY,
  transaction_id   TEXT NOT NULL,
  purchased_at_ms  INTEGER NOT NULL,
  source           TEXT NOT NULL                    -- 'purchase' | 'restore'
);

CREATE TABLE IF NOT EXISTS settings (
  key    TEXT PRIMARY KEY,
  value  TEXT NOT NULL
);

-- copy_stats：本地 A/B 去重与调试镜像，遥测为权威
CREATE TABLE IF NOT EXISTS copy_stats (
  copy_id          TEXT NOT NULL,
  local_date       TEXT NOT NULL,
  copy_revision    INTEGER NOT NULL,
  content_version  INTEGER NOT NULL,
  impressions      INTEGER NOT NULL DEFAULT 0,
  shares           INTEGER NOT NULL DEFAULT 0,
  last_shown_at_ms INTEGER,
  PRIMARY KEY (copy_id, local_date)
);
```

**读取约定**：sqlite3 v3 的 `Row` 是 `Map<String, dynamic>`，按名字取值容易与列名漂移。仓储层统一**显式写死列顺序**并用 `row.columnAt(i)` 取值（`SqliteRitualRepository._drawColumns`），列顺序变更必须同步改下标。

### 7.2 关键约束与策略

- **`draws.local_date` 的 UNIQUE 索引是"每日一次"的数据库级保证**：即使状态机有 bug，重复插入会抛 `SqliteException`。以数据库为准，状态机失败时回读数据库。
- **`copy_stats` 只保留 90 天**：主键 `(copy_id, local_date)`，用于给遥测提供 `is_first_view_today` 去重标志（§8.5.1）。超过 90 天的行按日期清理，**遥测是权威数据源，本地表不承担统计职责**。
- **迁移策略**：`kSchemaVersion` 每次变更 +1，在 `schema.dart` 的迁移表里追加该版本的 SQL 列表；`AppDatabase._migrate()` 读 `PRAGMA user_version`，把大于当前版本的迁移**逐版本放进事务**执行（`BEGIN` → 执行 → 写 `user_version` → `COMMIT`，失败 `ROLLBACK`）。P0 只有 v1，但**从第一天就写好迁移骨架**——App 上线后再改表结构，没有迁移会丢用户数据。
- **备份**：数据库文件必须放在 `Documents/`（可被 iCloud/Finder 备份），**不能放 Caches**。这是"无后端 + 换机不丢数据"的唯一依赖。
- **iCloud 同步（P0 不做）**：沙盒备份只覆盖"整机恢复/迁移"，不覆盖"两台设备同时用"。若将来要做，需 CloudKit 私有库（P2）。**这是已知限制，需在设置页的说明里如实写"数据随设备备份"**。

### 7.3 Settings 键清单

| key | 值 | 默认 |
|---|---|---|
| `onboarding_completed` | '1' | 无 |
| `notification_enabled` | '1'/'0' | '0' |
| `notification_time` | 'HH:mm' | '08:00' |
| `haptics_enabled` | '1'/'0' | '1' |
| `sound_enabled` | '1'/'0' | '1' |
| `reduce_motion_override` | 'system'/'on'/'off' | 'system' |
| `last_seen_date` | 'YYYY-MM-DD' | — |
| `first_launch_at_ms` | int | — |

### 7.4 为什么不用 Drift（选型变更记录）

原方案是 Drift（类型安全 + 迁移 DSL）。实际接入时该路线在当前工具链下**不可用**：

| 问题 | 细节 |
|---|---|
| 依赖冲突 | Flutter 3.38.7 把 `meta` 固定在 `1.17.0`，而 `drift_dev` 所需的 analyzer 版本要求 `meta ^1.18.0`，`pub get` 无法解析 |
| 代码生成失败 | `build_runner ^2.15.1` 的 AOT 编译 builders 报 `Failed to compile build script`；`--force-jit` 能跑到一半但抛 `Could not resolve annotation` / `BuildStepCompletedException` |
| 降级互斥 | 降到 `build_runner >=2.4.0 <2.6.0` 又与 `drift_dev` 的版本约束互斥 |

结论：5 张表、查询全是单表 CRUD 的量级，**手写 SQL 比修工具链更省事，也去掉了 build_runner 这个 CI 依赖**（CI 少一个最容易坏的东西）。

配套调整：
- 依赖从 `drift` + `drift_flutter` + `drift_dev` + `build_runner` + `sqlite3_flutter_libs` 改为 **`sqlite3 ^3.5.2` 单包**（v3 自带 native assets，不需要 `sqlite3_flutter_libs`）。
- 数据层目录 `lib/data/db/` 由 `database.dart` / `tables.dart` / `database.g.dart` 改为 `schema.dart`（DDL + 迁移表）/ `app_database.dart`（连接 + 迁移执行）/ `database_factory.dart`（打开 Documents 下的 `aurea.sqlite`）。
- 仓储实现为 `lib/data/repositories/sqlite_ritual_repository.dart`，**列顺序显式写死 + `columnAt(i)`**。
- 迁移用 `PRAGMA user_version` + 手写事务，语义与 Drift 的 `MigrationStrategy` 等价。
- 隐私清单里 `FileTimestamp`（C617.1）的理由由"Drift/文件读写"改为"SQLite 数据库文件读写"（§19.1）。

| key | 值 | 默认 |
|---|---|---|
| `onboarding_completed` | '1' | 无 |
| `notification_enabled` | '1'/'0' | '0' |
| `notification_time` | 'HH:mm' | '08:00' |
| `haptics_enabled` | '1'/'0' | '1' |
| `sound_enabled` | '1'/'0' | '1' |
| `reduce_motion_override` | 'system'/'on'/'off' | 'system' |
| `last_seen_date` | 'YYYY-MM-DD' | — |
| `first_launch_at_ms` | int | — |

---

## 8. 内容资产（牌组、文案与 A/B 字段）

### 8.1 目录与职责

```
assets/content/
  deck.json               # 48 张牌元数据（文案按 cardId 引用，与牌面解耦）
  copy_en.json            # 主文案 + 行动建议 + A/B 元数据
  objects.json            # 8 款灵物元数据 + SKU
  notifications_en.json   # 通知文案（确定性轮换）
tools/
  check_content.dart      # 内容校验器（纯 Dart CLI，CI 阻断）
  check_banned_words.dart # UI 字符串禁用词扫描
  sku_manifest.json       # App Store Connect 已配置 SKU 清单（人工维护，校验器比对）
  schemas/                # JSON Schema，校验器与编辑器共用
    copy.schema.json
    deck.schema.json
    objects.schema.json
  wordlists/
    banned_predict.txt    # 预测词
    banned_promise.txt    # 承诺词
    banned_clinical.txt   # 临床词
    banned_divination.txt # 占卜词
    banned_religion.txt   # 宗教词
    banned_pressure.txt   # 催促/焦虑词（通知文案专用）
    allowlist.txt         # 技术标识符白名单，每行 `词|理由|批准人`
```

### 8.2 字段规格

#### 8.2.1 文件级字段（`copy_en.json`）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `contentVersion` | int | 是 | 文案包版本，**每次发版递增**；所有文案类遥测事件必带 |
| `locale` | string | 是 | `en` |
| `deckVersion` | int | 是 | 牌组结构版本，牌增减时递增 |
| `generatedAt` | string (ISO date) | 是 | 最后修改日期 |
| `copies` | array | 是 | 见 §8.2.2 |

#### 8.2.2 文案条目字段（含 A/B 元数据）

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `id` | string | 是 | **copyId**，格式 `<cardId>.<orientation>.<register>`；发布后**永不复用** |
| `cardId` | string | 是 | 必须与 `id` 前缀一致（校验器强制） |
| `orientation` | `upright` \| `shadow` | 是 | 必须与 `id` 中段一致 |
| `register` | `blunt` \| `hushed` \| `bright` | 是 | 必须与 `id` 末段一致 |
| `text` | string | 是 | 主文案：4–25 词且 ≤140 字符，无换行、无 `!`、无 emoji |
| `actions` | string[3] | 是 | 行动建议 3 条，互不相同；每条 3–20 词且 ≤90 字符 |
| `revision` | int | 是 | **该 copyId 的第几次改写**，从 1 开始，只增不减 |
| `status` | `active` \| `retired` | 是 | 末位淘汰后置 `retired`，**条目保留在文件里不删** |
| `retiredAt` | string (ISO date) | 条件 | `status=retired` 时必填 |
| `retiredReason` | string | 条件 | 如 `share_rate_bottom_20pct`、`manual_rewrite` |
| `supersededBy` | string \| null | 否 | 被新 copyId 取代时（并发实验）指向新 id |
| `firstPublishedAt` | string (ISO date) | 是 | **首次**上线日期，重写时不改（用于计算生命周期） |
| `notes` | string | 否 | 写作意图备注，不展示给用户。例：`核心张力：把回避说成平静` |

#### 8.2.3 为什么必须有两个版本号

| | 作用 | 缺了会怎样 |
|---|---|---|
| `contentVersion` | 标识"这一批文案整体是哪一版"，用于按发版切分数据 | 无法区分不同发版的数据，趋势图会串 |
| `revision` | 标识"这一条具体改过几次"，用于判断单条文案的生命周期 | **改写前后的分享率混成一条曲线**——旧差文案与新好文案被平均，末位淘汰的结论失效 |

只靠 `copyId` 是不够的。淘汰机制要成立，这两个字段必须同时进 JSON 和遥测。

#### 8.2.4 不做同 copyId 的并发 A/B

**一次只上线一个 `revision`。** 若要同时对比两个写法，用**新的临时 copyId**（例 `stillness.upright.blunt.b`），有结论后把败方置 `retired` 并写 `supersededBy`。

理由：同一个 copyId 挂两个版本，遥测无法区分用户看到的是哪一个（除非再加曝光明细事件），复杂度和隐私成本都不划算。

#### 8.2.5 `deck.json` / `objects.json` 关键字段

`deck.json`：`version`（= deckVersion）、`cards[]`，每张含 `id`（`^[a-z]+$`）、`name`、`category`（`state|action|relation|shift`）、`art`（`assets/card_art/<id>.webp`）、`tags`（3–5 个）。

`objects.json`：`version`、`objects[]`，每款含 `id`、`name`、`sku`（`^aurea\.object\.[a-z]+$`）、`unlockType`（`free|paid`）、`priceTier`、`sortOrder`、`description`（≤120 字符，**不得含功效暗示**）、`assets`（`preview` / `dormant` / `lit` / `bloom`）。

### 8.3 JSON Schema（`tools/schemas/copy.schema.json`）

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://aurea.app/schemas/copy.schema.json",
  "type": "object",
  "required": ["contentVersion", "locale", "deckVersion", "generatedAt", "copies"],
  "additionalProperties": false,
  "properties": {
    "contentVersion": { "type": "integer", "minimum": 1 },
    "locale": { "const": "en" },
    "deckVersion": { "type": "integer", "minimum": 1 },
    "generatedAt": { "type": "string", "format": "date" },
    "copies": {
      "type": "array",
      "minItems": 288,
      "maxItems": 420,
      "items": { "$ref": "#/$defs/copy" }
    }
  },
  "$defs": {
    "copy": {
      "type": "object",
      "required": ["id", "cardId", "orientation", "register", "text",
                   "actions", "revision", "status", "firstPublishedAt"],
      "additionalProperties": false,
      "properties": {
        "id": { "type": "string",
                "pattern": "^[a-z]+\\.(upright|shadow)\\.(blunt|hushed|bright)(\\.[a-z0-9]+)?$" },
        "cardId": { "type": "string", "pattern": "^[a-z]+$" },
        "orientation": { "enum": ["upright", "shadow"] },
        "register": { "enum": ["blunt", "hushed", "bright"] },
        "text": { "type": "string", "minLength": 20, "maxLength": 140,
                  "pattern": "^[^\\n\\r!]+$" },
        "actions": {
          "type": "array", "minItems": 3, "maxItems": 3,
          "items": { "type": "string", "minLength": 10, "maxLength": 90,
                     "pattern": "^[^\\n\\r!]+$" }
        },
        "revision": { "type": "integer", "minimum": 1 },
        "status": { "enum": ["active", "retired"] },
        "retiredAt": { "type": "string", "format": "date" },
        "retiredReason": { "type": "string", "maxLength": 64 },
        "supersededBy": { "type": ["string", "null"] },
        "firstPublishedAt": { "type": "string", "format": "date" },
        "notes": { "type": "string", "maxLength": 200 }
      },
      "allOf": [
        {
          "if": { "properties": { "status": { "const": "retired" } } },
          "then": { "required": ["retiredAt", "retiredReason"] }
        }
      ]
    }
  }
}
```

Schema 只兜结构与长度；**语义规则（词表、唯一性、交叉引用、统计分布）由校验器负责**，不要试图全塞进 Schema。

### 8.4 校验器规格（`tools/check_content.dart`）

#### 8.4.1 规则表

| 规则 | 检查内容 | 级别 |
|---|---|---|
| **R01** | JSON 语法合法 + 结构校验：必填字段齐全、枚举取值合法、`additionalProperties: false`（未知字段即阻断）、`card id` 必须匹配 `^[a-z]+$`、`sku` 匹配 `^aurea\.object\.[a-z]+$`、`firstPublishedAt` 为 ISO 日期、`actions` 恰 3 条 | 阻断 |
| **R02** | 牌数 = 48；类别数量 16 / 12 / 10 / 10 | 阻断 |
| **R03** | `active` 文案数 = 288，且 48×2×3 组合**全覆盖、无缺无重** | 阻断 |
| **R04** | 每条 `active` 有 3 条互不相同的 `actions`，且不与 `text` 重复 | 阻断 |
| **R05** | `id` 与 `cardId` / `orientation` / `register` 三字段一致 | 阻断 |
| **R06** | `id` 全局唯一；`text` 全局唯一（**跨 register 相同也算重复**） | 阻断 |
| **R07** | 词数：主文案 4–25；行动建议 3–20 | 阻断 |
| **R08** | 字符数：主文案 ≤140；行动建议 ≤90；无换行 | 阻断 |
| **R09** | 标点与字符：禁止 `!`、emoji、全大写句子 | 阻断 |
| **R10** | 禁用词六类**零命中**（预测 / 承诺 / 临床 / 占卜 / 宗教 / 催促） | 阻断 |
| **R11** | 开头词不与同 `category` 前 10 条 `active` 文案重复 | 警告 |
| **R12** | 句长分布：同 `category` 内词数标准差 ≥3；陈述/否定/条件/对比四类句型均有占比 | 警告 |
| **R13** | `revision` 单调：与 `tools/copy_history.json`（或 git 历史）比对，不得回退 | 阻断 |
| **R14** | 同一 `contentVersion` 内每个 `id` 只有一个 `active` 条目 | 阻断 |
| **R15** | `retired` 条目必带 `retiredAt` + `retiredReason`，且不计入 288 | 阻断 |
| **R16** | `supersededBy` 指向的 id 必须存在 | 阻断 |
| **R17** | 牌面资源：文件存在、WebP、780×1170、≤120KB | 阻断 |
| **R18** | 牌面文件名与 `cardId` 一致；`deck.json` 的 `art` 路径可解析 | 阻断 |
| **R19** | `tags` 3–5 个；同一 tag 在牌组内出现不超过 8 次（**类别名 state/action/relation/shift 属结构性标签，不计入上限**） | 警告 |
| **R20** | 通知文案不命中催促词表（miss you / haven't / still waiting / streak / don't break），也不命中其余五类禁用词；少于 30 条为警告 | 阻断（条数不足为警告） |
| **R21** | **UI 字符串扫描**：`lib/**/*.dart` 字符串字面量 + `lib/l10n/*.arb`，禁用词零命中（`allowlist.txt` 豁免） | 阻断 |
| **R22** | `objects.json` 的 `sku` 与 `tools/sku_manifest.json` 一致；`description` 过禁用词 | 阻断 |
| **R23** | 分享卡片排版预检（**不在 CLI 里**，由 widget 测试执行）：全量 `active` 文案在 560 逻辑宽 / 28pt 下 ≤5 行 | 阻断（测试） |
| **R24** | 占位内容：`notes` 含 `PLACEHOLDER` 的文案条目数（发版前必须清零，`--strict` 下阻断） | 警告 |

R10 与 R21 是**提审的第一道防线**：一个 "luck" 出现在按钮文案里，就足以让审核员把整个 App 归到占卜类。

**Schema 与校验器的分工**：`tools/schemas/copy.schema.json` 是**规范文档**（给写文案的人/AI 看），`tools/checker/content_checker.dart` 是**执行者**（手写实现，不引入 JSON Schema 依赖）。两者约束必须一致——**改 Schema 必须同步改 R01 并补反例单测**，否则会出现"Schema 说过、CI 放行"的漏洞。

#### 8.4.2 CLI 行为

```
dart run tools/check_content.dart                # 全量
dart run tools/check_content.dart --only=R10     # 单规则调试
dart run tools/check_content.dart --format=json  # 机器可读，供 CI 注释
dart run tools/check_content.dart --strict       # 警告也阻断（发版 tag 用）
dart run tools/check_content.dart --skip-assets  # 跳过牌面资源检查（牌面尚未生成时）
dart run tools/check_content.dart --root=<path>  # 指定工程根目录（默认当前目录）
dart run tools/check_content.dart --help         # 用法
```

未知参数直接退出码 3（校验器自身出错），避免把"打错参数"误读成"内容通过"。

| 退出码 | 含义 |
|---|---|
| 0 | 全部通过（可含警告） |
| 1 | 存在阻断级失败 |
| 2 | 仅存在警告（默认不失败，`--strict` 下为 1） |
| 3 | 校验器自身出错（文件缺失、无法解析）——**与内容失败区分开** |

输出格式（每条失败必须能直接定位并修）：

```
BLOCK R10 banned-word   stillness.upright.hushed   "reading" (divination)
BLOCK R07 word-count    surge.shadow.blunt         27 words (max 25)
BLOCK R13 revision      drift.upright.bright       revision 2 < history 3
WARN  R11 first-word    tide.upright.bright        "You" used by 6/10 in category
------------------------------------------------------------
288 active · 12 retired · 3 blocking · 4 warnings
```

#### 8.4.3 词表与匹配规则

- 词表外置在 `tools/wordlists/`，与《文案体系》§3 和 PRD §1 保持一致；**改词表要同步改文档**
- 匹配按**词边界、不区分大小写**（避免 `sign` 命中 `design`、`luck` 命中 `plucky`）
- `allowlist.txt` 每行 `词|理由|批准人`，只用于技术标识符（例：`reading|事件名 reading_completed|zhuanz`）。**不允许把用户可见文案加进白名单**
- 词表变更属于合规变更，PR 里必须 @ 产品确认

#### 8.4.4 校验器自身的测试（别省）

`test/tools/check_content_test.dart`：**每条规则至少一个反例**——构造坏数据，断言退出码与规则号。校验器如果自己坏了却没人知道，等于没有防线。

#### 8.4.5 CI 接线

| 触发 | 命令 | 阻断 |
|---|---|---|
| 每个 PR | `check_content` + `check_banned_words` | 是（退出码 1） |
| 发版 tag | 同上 + `--strict` | 是（含警告） |

### 8.5 A/B 度量口径（分享率）

#### 8.5.1 指标定义

| 项 | 定义 |
|---|---|
| **曝光（分母）** | `reading_completed` 事件数，且 `is_first_view_today = true` |
| **分子** | `share_created` 事件数，且 `is_first_view_today = true` |
| `share_rate` | 分子 / 分母 |
| 辅助指标 | `share_saved`、`share_sheet_opened`、`dwell_ms` 中位数 |

- 分母用 `reading_completed` 而非 `reading_started`：分享入口在文案完整显示后才出现，没读完的用户不可能分享，计入分母会系统性低估
- `is_first_view_today` 由本地 `CopyStats` 去重得出（同一 `copyId` + 同一 `localDate` 只计一次曝光）。否则同一用户当天反复打开会稀释分享率
- 分子用 `share_created`（卡片**成功生成**）而非"点了分享按钮"——按钮点下去没生成不算

#### 8.5.2 可比性：三条不能违反的规则

1. **只在同一 `register` 内部排名。** register 由画像与今日能量决定，不同 register 面向不同用户群，跨 register 比分享率是错的
2. 同一 register 内再按 `category` 分层看——牌面视觉本身影响分享率
3. **不跨 `contentVersion` 比较**；新老用户分开看（新用户首日分享意愿显著更高）

#### 8.5.3 样本量门槛（决定什么时候才能做淘汰）

检测"基线 15% → 12%（相对下降 20%）"、power 80%、α 0.05 的双比例检验，**每条文案约需 2000 次曝光**。

288 条 × 2000 ≈ **57.6 万次曝光**。这意味着早期（日活几千）根本做不了统计淘汰。分阶段执行：

| 阶段 | 条件 | 允许的动作 |
|---|---|---|
| 1 | 单条曝光 < 500 | **不做淘汰**。只做定性审查 + 收集用户反馈 |
| 2 | 500 ≤ 曝光 < 2000 | 按点估计排序，只重写**明显垫底**（分享率 < 均值一半）的 |
| 3 | 曝光 ≥ 2000 | 正式末位 20% 淘汰 |

**每季度最多轮换一次。** 长期只优化分享率会让文案越来越"金句化"、越来越像营销话术——这是真实的退化风险，也是为什么不能每月淘汰。

#### 8.5.4 淘汰流程（SOP）

1. 导出当前 `contentVersion` 的指标表：`copy_id, revision, 曝光, 分享, share_rate`
2. 按 `register` 分组，组内排序，取末位 20% 且满足 §8.5.3 样本量门槛
3. 重写：新条目 `revision + 1`、`status = active`、`firstPublishedAt` **保留原值**
4. 旧条目 `status = retired`、`retiredAt = 今天`、`retiredReason = share_rate_bottom_20pct`
5. `contentVersion + 1`，发版
6. **保留 `retired` 条目**：遥测历史需要，且防止 id 被误复用（配合 R06 唯一性校验）

### 8.6 共享断行器（`lib/core/text/line_breaker.dart`）

阅读页主文案与分享卡片**必须共用同一套断行**，否则用户会觉得"分享出去的和我看到的不一样"。契约：

| 项 | 规则 |
|---|---|
| 归属 | `core/text/line_breaker.dart`，纯 Dart + `TextPainter`（不依赖任何 feature） |
| 输入 | `text`、`style`（`TextStyle`）、`maxWidth`（逻辑 pt） |
| 输出 | `List<String>`（每行文本，不含换行符） |
| 断行策略 | ① 按句读切分（`.!?…` + 空格）；② 句子能放下就整句一行；③ 放不下则按词打包；④ 每行硬上限 **34 字符**；⑤ 末行若只剩 1 个词，向前一行借一个词（避免孤词） |
| 宽度测量 | `TextPainter.measureWidth`，**必须传真实字体**；字体未入包时测试环境用测试字体，宽度会偏大，因此单测只断言结构性不变量（不丢词、顺序一致、行不过长），不断言具体行数 |
| 使用方 | §9 S6 阅读页（`AureaType.reading`）、§12 分享卡片（`560pt` 宽 / `28pt` 字号） |
| 预检 | `test/tools/share_card_precheck_test.dart`：全量 `active` 文案跑 R23（560 宽 / 28pt ≤5 行）；字体未入包时跳过，入包后自动生效 |

**R21 与代码字面量的坑**：UI 字符串扫描器会扫描整个 `lib/` 的字符串字面量。`RenderTier` 的 wire 值曾写字面量 `'medium'`，被 R21 当作 UI 文案命中占卜词（"medium"=灵媒）导致阻断。**枚举↔wire 值转换一律用 `Enum.name` 生成，不写字面量**：既避免误报，也避免枚举改名后漏改。

### 8.7 本地通知通道（`lib/platform/notifications.dart` ↔ `ios/Runner/NotificationsChannel.swift`）

| 方法 | 参数 | 说明 |
|---|---|---|
| `getPermission` | — | `granted` / `denied` / `undetermined` |
| `requestPermission` | — | `UNUserNotificationCenter.requestAuthorization`，**读回真实状态**，不假设 granted 等于 authorized |
| `scheduleDaily` | `time: 'HH:mm'`、`lines: List<String>` | 删除旧请求 + 建一条 repeats 的 `UNCalendarNotificationTrigger` |

- **通知文案由 Dart 从 `notifications_en.json` 传入**，Swift 侧不写死任何文案，更不得含生日/灵物名字。
- **所有 Dart 调用 500ms 超时**（与触觉通道同一教训：`[weak self]` 回调在实例释放后永不回 result），
  ChannelNotifications 实例由 `AppDelegate` 强持有。
- 失败语义：`MissingPluginException` / `UNAVAILABLE` → 永久降级；`NOTIFICATION_ERROR` / 超时 → 只本次失败，不阻塞 onboarding。
- P0 无服务端推送、无通知 payload；仅 S4 授权 + 每日一次本地提醒。

---

## 9. 页面规格

统一约定：
- **全程深色**，不提供浅色模式（背景 #050506）
- 页面不显示 App 标题栏（`AppBar` 仅在设置/收藏等二级页使用，且为透明无边框）
- 所有文案走 `intl`/ARB，P0 仅 `en`，但**结构上不写死英文**

### S0 启动页（Launch）

| 项 | 内容 |
|---|---|
| 目的 | 冷启动过渡，掩盖内容加载 |
| 时长 | 目标 <1.2s；超过 2s 显示极简金色光点呼吸 |
| 行为 | 初始化数据库（迁移） → 加载内容资产 → 预热舞台 → 决定首屏 |
| 路由 | `onboarding_completed` 为空 → `/onboarding`；否则 → `/` |
| 埋点 | `app_launched`（含 `cold_start_ms`） |
| 异常 | 内容资产损坏 → 显示"请更新 App"并上报 `content_load_failed`（不静默崩溃） |

### S1 Onboarding · 视觉钩子

| 项 | 内容 |
|---|---|
| 目的 | 3 秒内让人知道"这东西很美" |
| 画面 | 灵物在黑暗中缓慢自转，光尘漂浮；无文字 1.5s 后浮现一行衬线字 |
| 文案 | `Something is waiting for you.`（不用"fortune"类词） |
| 交互 | 单击任意处继续 |
| 舞台 | 灵物用**默认变体**（seed 暂用固定值），`dormant` 但亮度略高（预览态） |

### S2 Onboarding · 生日

| 项 | 内容 |
|---|---|
| 文案 | `When were you born?` + 副文案 `It shapes your object. Nothing else.` |
| 控件 | iOS 原生风格日期滚轮（年/月/日），默认停在 1996-06-15 附近（避免滚动太久）；**年份不强调** |
| 按钮 | 主按钮 `Continue`；次要链接 `Skip`（跳过 → 用设备随机种子） |
| 校验 | 生日不得晚于今天；不早于 1900 |
| 隐私 | 副文案下方小字：`Stays on this device. Never uploaded.` |
| 埋点 | `onboarding_birthday_entered` / `onboarding_birthday_skipped` |

### S3 Onboarding · 生成与命名

| 项 | 内容 |
|---|---|
| 目的 | 制造"这是我的"感——本产品最重要的情绪锚点 |
| 画面 | 灵物从暗处聚合成形（1.6s），色调与结构随 seed 变化；随后浮出名字输入 |
| 文案 | `This is yours.` → 输入框占位 `Name it.`（可跳过） |
| 交互 | 输入 1–16 字符；回车/完成 → 进入下一步 |
| 舞台 | `dormant` → 短暂 `lit` 预览（600ms）→ 回 `dormant` |
| 埋点 | `onboarding_object_generated`（含 `object_id`、`seed_variant`） |

### S4 Onboarding · 通知授权

| 项 | 内容 |
|---|---|
| 原则 | **价值前置**：先展示"明早 8:00 点亮"，再请求系统权限 |
| 文案 | `Want a nudge at 8:00?` / `One reminder a day. That's all we send.` |
| 按钮 | `Yes, remind me`（触发系统授权）/ `Not now` |
| 行为 | 用户点 Yes → 系统弹窗；若拒绝 → 不再追问，仅在设置页留入口 |
| 埋点 | `onboarding_notification_prompted` / `_granted` / `_denied` |

**实现说明（W3 落地）**：
- **四步在一屏内用 `PageView` 切换**（`NeverScrollableScrollPhysics`），步骤状态只在内存，
  中途退出下次从头开始；只有最后一步完成才写 `settings.onboarding_completed = '1'`。
- **S2 生日**：`CupertinoPicker` 三列，默认停在 1996-06-15；`BirthdayValidation` 校验
  不早于 1900、不晚于今天，并钳制当月天数；`toKey` 固定补零，**不用 `toIso8601String`**（会带时间与时区）。
- **S3 写生日即写 seed**：`setBirthday` 走领域纯函数 `seedFromBirthday`（发布后永不修改），
  同时更新 `profiles.seed`。跳过生日则用 `seedFromRandom` 首次生成并持久化。
- **S3 聚合动画**：舞台 `reset` → 1.6s 聚合 → `completeCharge` 600ms lit 预览 → `reset`。
  业务代码只依赖 `ObjectStageController` 契约，不碰具体引擎。
- **通知授权失败不阻塞 onboarding**：`ChannelNotifications` 所有调用 500ms 超时 +
  三个失败类（同触觉通道教训），Swift 侧 `UNUserNotificationCenter` 未授权时静默跳过调度。
- **首屏路由**：`LaunchScreen` 读 `onboardingCompleted()` 决定去 `/onboarding` 还是 `/ritual`；
  生日改变 seed 后 `invalidate(ritualProvider)` 让状态机用新 seed 重建。

### S5 主场景（Ritual）—— 产品的家

**布局**（自下而上）：
```
┌─────────────────────────────┐
│  (透明顶栏)                  │  左：设置图标  右：收藏架图标
│                             │
│                             │
│        [ 灵物舞台 ]          │  占满全屏，视觉重心偏上 42%
│                             │
│                             │
│   提示行（随阶段变化）         │  距底 96pt
│   进度环（蓄力时）            │  环绕灵物或底部居中
└─────────────────────────────┘
```

| 阶段 | 提示文案 | 可交互 |
|---|---|---|
| dormant | `Press and hold`（首次）｜后续显示 `Hold to light it` | 长按全屏 |
| charging | 隐藏提示，显示进度环 + 触觉渐强 | 保持按住 |
| igniting/drawing | 无文字 | 不可交互（300ms 防误触） |
| revealed | `Tap to read` | 点击卡牌 |
| reading | 见 S6 | — |
| kept | `Lit for today.` + 今日牌名小字 + `See collection` 链接 | 可拖拽旋转灵物 |

**拖拽旋转 / 陀螺仪视差**：
- 视频轨（不可真旋转）→ 仅陀螺仪视差（±6° 位移），不提供拖拽
- 真 3D 轨 → 拖拽旋转 + 陀螺仪视差
- `kept` 阶段允许自由把玩；`dormant/charging` 阶段旋转输入被禁用（避免与长按冲突）

**手势冲突处理（重要）**：
- 长按与拖拽的区分：移动超过 12pt 视为拖拽 → 取消蓄力（`PressCancelled`）
- 舞台若为原生视图且吃掉触摸 → 外层 `GestureDetector` + 舞台 `IgnorePointer`（M0 已提示此风险，W1 验证）

**埋点**：`ritual_started`（press）、`ritual_cancelled`（松手，含 `charge_at_cancel`）、`object_lit`、`card_drawn`。

### S6 今日指引（Reading）

**版式（"信件"式，不是聊天气泡）**：
```
        [ 牌面 2:3 ]          ← 卡牌悬浮，缓慢呼吸
        STILLNESS             ← 牌名，衬线，全大写，字距 +1.2
        ─────  阴影面 / 向光面  ← 细金线 + 朝向标签
   Nothing is wrong.          ← 主文案，衬线 26/36，居中，
   You are just early.           逐行浮现（每行 700ms，间隔 400ms）
   Stop treating the quiet
   like a warning.

   · Leave one thing unfinished today, on purpose.
   · Say no to the next invitation…      ← 3 条行动建议
   · Sit with the discomfort…

        [ Keep it ]           ← 主按钮
     Share this card  ·  Draw again?（不提供）
```

**关键设计**：
- 主文案**逐行浮现**，不是整段淡入——阅读节奏由产品控制，这是"仪式感"的主要来源
- 用户可点击加速（点一下立即全部显示）
- 阅读完成后（全部显示 + 至少停留 3s）才允许 `Keep it`
- `dwellMs` 从主文案开始显示计时到点击 Keep，用于文案质量分析
- **不提供"再抽一次"**（每日一次是产品基石，任何绕过都会摧毁稀缺性）

**实现说明（W3 落地）**：
- **断行器共享**：阅读页与分享卡片共用 `lib/core/text/line_breaker.dart`（`LineBreaker`）——按句优先打包、每行 ≤34 字符、`TextPainter` 实测宽度、避免末行孤词。UI 显示的断行必须与分享卡片一致；不允许两处各写一套。见 §8.6。
- **逐行浮现**：每行 700ms `ease/decelerate` + 上移 8pt，行间 400ms；点击整页立即全部显示（`onTap` 必须是闭包调 `revealAll()`，不能在 build 期取方法引用——那时 key 还没挂上）。Reduce Motion 下整段 400ms 淡入。
- **阅读闸门由状态机强制**：UI 上报"全部行已浮现"后，`RitualController.completeReading()` 还会用 `ReadingGate` 校验最短停留 3s，不足则延迟到满足为止。所以点击加速**不能绕过** 3s。`readingMinDwellProvider` 可注入，测试覆盖为 60ms。
- **`dwellMs` 落库时机**：从主文案开始显示（`ReadingStarted`）到点击 Keep 的时长，在 `_keepCard()` 里写 `addReadingDwell`；**不在 `completeReading` 时写**。恢复场景（App 被杀后重进）无法还原阅读起点，不写 dwell，也直接视为已读完（否则会卡在"必须重读一遍才能收下"）。
- **底部固定操作区**：`Keep it` / `Share this card` 放在 `Column` 底部固定区，正文单独 `SingleChildScrollView`。标准 iPhone（844pt）上牌面 300pt + 文案 + 行动建议会超过一屏，动态字号 1.4× 时更明显——按钮不能塞在滚动内容末尾。
- **行动建议折叠**：正文 >6 行时折叠为 `More` / `Less`（`<Design System §11>` 固定文案）。
- **`Keep it` 可用条件**：`readingCompleted && !draw.isKept`；未读完时按钮禁用（变淡）。

**埋点**：`reading_started`、`reading_completed`（含 `copy_id`、`dwell_ms`）、`card_kept`、`share_tapped`。

### S7 分享卡片（Share）

见 §12 合成规格。界面是一个全屏预览 + 底部三个动作：
- `Save to Photos`（主）
- `Share…`（系统分享面板）
- `Done`

**不做**：IG Story 直连（需 Facebook App ID，属于 P1 增强）；不加二维码（PRD 明确）。

**埋点**：`share_created`（含 `copy_id`、`content_version`、`object_id`）、`share_saved`、`share_sheet_opened`。

**实现说明（W4 落地）**：
- 阅读页「Share this card」由 `RitualScreen` 注入 `context.push('/share')`；
  W3 起预留的 `onShare` 插槽现已接通。
- `ShareScreen` 全屏预览 + `Save to Photos` / `Share…` / `Done`，合成在
  `initState` 后触发，无需二次点击。合成器/动作层均为可注入契约
  （`shareCardComposerProvider` / `shareActionsProvider`），单测不触发真实系统面板。
- `share_created` 在**合成成功**时上报（非点击时），含 A/B 三键
  `copy_id + copy_revision + content_version` 与 `is_first_view_today`
  （`draw.sharedAtMs == null`）。生日、灵物名、完整日期一律不报。

### S8 灵物收藏架（Collection）

| 项 | 内容 |
|---|---|
| 布局 | 2 列网格，每格：灵物预览（静态图或低功耗舞台）+ 名称 + 状态 |
| 状态 | 当前使用（`Current` 标签）/ 已解锁 / 未解锁（预览加暗 + 价格） |
| 交互 | 点已解锁 → 设为当前（带切换动画）；点未解锁 → 打开付费墙 Sheet |
| 预览 | **不要为 8 个灵物同时起 8 个舞台实例**（内存与发热）。当前灵物用真舞台；其余用静态预览图（灵物主视觉静帧） |
| 埋点 | `collection_opened`、`object_switched`、`paywall_opened`（含 `sku`） |

**实现说明（W3 落地）**：
- **只起一个舞台**：当前灵物用真舞台；其余格子用 `ObjectPreview` 程序化绘制
  （`variantOfSeed(seed)` 决定细金线几何，5 种结构），**绝不为 8 个灵物同时起 8 个舞台**。
  素材入包后 `ObjectPreview` 会优先加载静帧 WebP，失败再回退到程序化绘制。
- **三态**：当前（`CURRENT` + 金框）/ 已解锁（可点切换）/ 未解锁（预览 35% 透明 + 锁图标 + 价格）。
- **切换**：`profileProvider.setObjectId` 落库 + `stage.setObject(id, seed: variantOfSeed(seed))`；
  seed 不随灵物变（生日决定变体），切完立即返回主场景。
- **顶栏入口**：主场景右上收藏架图标，阅读页/已读时隐藏顶栏避免遮挡按钮；设置页在 W4 实现，
  目前保留占位不放假按钮。

### S9 付费墙（Paywall Sheet）

| 项 | 内容 |
|---|---|
| 触发 | 仅：收藏架点未解锁灵物；阅读完成后用户主动点"收藏架"；**绝不**启动时弹、绝不自动弹 |
| 内容 | 灵物实时预览（舞台）+ 名称 + 一句描述 + 价格按钮 `Unlock · $2.99` + 底部小字 `Restore purchases` |
| 文案 | `Unlock a new look.` 类；**严禁** "Bring more luck" / "Improve your energy" |
| 状态 | 加载中（价格未就绪 → 按钮禁用）/ 购买中 / 成功（灵物切换动画）/ 失败（可重试）/ 待批准（Ask to Buy，说明"需要家长批准"） |
| 埋点 | `paywall_shown`、`purchase_started`、`purchase_completed`、`purchase_failed`、`restore_started` |

**实现说明（W3 落地，v0.6 已接通购买）**：`PaywallSheet` 展示完整状态机与文案，购买动作走可注入的
`purchaseHandler`（生产由 `purchaseServiceProvider.handle` 提供，测试可单独注入）。
未注入时按钮禁用并显示 `Purchases are not available in this build.`，避免"点了没反应"的假交互；
注入后由 `StorePurchaseService` 完成验签、落库与 finish，成功后回主场景。
取消静默、待批准显示 `Waiting for approval.`、失败显示统一可重试文案。

### S10 设置（Settings）

分组列表（iOS 风格 inset grouped，深色）：
- **Daily reminder**：开关 + 时间选择
- **Experience**：触觉开关、声音开关、Reduce Motion（跟随系统/强制开/强制关）
- **Collection**：`Restore purchases`
- **About**：版本号、Privacy Policy、Terms、`Aurea is for reflection, not advice.`（免责声明）
- **Data**：`Erase everything`（二次确认，说明会清空抽牌记录与解锁状态——**注意：本地清除后 StoreKit 权益仍可恢复，需说明"重新下载可恢复购买"**）

**不设账户登录**：Sign in with Apple 已确认 P0 移除（§23 决策 22）；数据迁移靠设备备份，设置页不出现登录项。

**实现说明（W4 落地）**：
- `SettingsScreen` 深色 inset grouped 五分组全部落地；主场景顶栏设置入口已接通
  （W3 的占位盒移除）。
- **触觉可关**：`hapticsProvider` 跟随 `experienceSettingsProvider.hapticsEnabled`，
  关闭时降级为 `NoopHaptics`。声/Reduce Motion 开关写入 `settings` 表。
- **Reduce Motion** 三档走纯函数 `resolveReduceMotion`（`domain/pure/`，零 Flutter
  依赖，三档单测覆盖）；设置页改动后 `ref.listen` 立即同步到状态机与舞台，无需重启。
- **通知**：开关/时间复用 W3 的 `notificationSettingsProvider`；改时间后立刻重排
  `scheduleDaily`（§15 重排时机）；未授权时静默跳过。
- **Restore purchases**：可注入 `restoreHandler`（生产由 `purchaseServiceProvider.restoreAll`
  提供，走 `AppStore.sync()` + `currentEntitlements`）；未注入时按钮禁用，与 PaywallSheet 一致。
- **Erase everything**：二次确认弹窗明说"清空抽牌/设置/解锁 + 重新下载可恢复购买"；
  确认后调 `RitualRepository.eraseAll()`（单事务清空 5 张表）并失效相关 provider。

### S11 法务页（Legal Sheet）

- 免责声明：`Aurea is a tool for reflection. It does not predict the future and is not a substitute for professional advice.`
- 隐私政策（静态页，可本地 HTML 或外链）
- **放置位置**：设置页 + 首次启动的 onboarding 末尾小字可点

**实现说明（W4 落地）**：免责声明 / 隐私政策 / 条款三份静态文案放在
`assets/content/legal_en.json`，由 `legalCopyProvider` 加载；设置页 About 分组可点开
BottomSheet 阅读。**不放 Dart 字符串字面量**——免责声明含 `predict`，会命中 R21 的
`banned_predict`（R21 只扫 `lib/**/*.dart` 与 `.arb`，JSON 资产不受限）。onboarding 末尾
入口沿用 S11 规格，M2 补链。

---

## 10. 交互时序总表

| 阶段 | 时长 | 曲线 | 触觉 | 音频 | 备注 |
|---|---|---|---|---|---|
| 休眠呼吸 | 6000ms 循环 | easeInOutSine | — | 环境底噪（-30dB） | 亮度 0.25↔0.35 |
| 蓄力 | 3000ms | 线性 | 渐强 0.15→1.0 | 音高上行 | 镜头推近 scale 1.00→1.06 |
| 点亮 | 400ms | emphasized | 重冲击 + 一次强瞬态 | 和弦起 | 光从核心外扩 |
| 绽放 | 2400ms | 峰值在 600ms | 轻冲击 ×2 | 峰值 + 余韵 | 粒子外爆后回落 |
| 牌浮现 | 900ms | decelerate | — | — | 从灵物中心上浮 |
| 牌翻转 | 900ms | easeInOutCubic | 中点轻触 | 翻牌音 | Y 轴 180° |
| 文案逐行 | 每行 700ms，间隔 400ms | decelerate | — | — | 点击可跳过 |
| 收下 | 700ms | accelerate | 中冲击 | 收束音 | 牌飞向右上收藏架 |
| 分享合成 | 目标 <1200ms | — | — | — | 见 §12 |
| 页面转场 | 480ms | emphasized | — | — | 淡入 + 8pt 上移 |

**Reduce Motion 开启时**：蓄力保留进度环但取消镜头推近与粒子加速；绽放 → 600ms 交叉淡入；翻转 → 交叉淡入；逐行浮现 → 整段淡入；取消陀螺仪视差。**触觉与音频保留**（它们不是动效）。

---

## 11. 触觉与音频

### 11.1 触觉（必须自写 Platform Channel）

Flutter 的 `HapticFeedback` 只有 light/medium/heavy/selection **离散档位**，做不出"随蓄力渐强"。这是本产品的关键体验放大器，需要 Core Haptics。

```dart
abstract class AureaHaptics {
  Future<void> startRamp();                 // 开始一段持续触觉
  Future<void> updateIntensity(double v);   // 0..1，每 16ms 调用
  Future<void> stop();
  Future<void> impact(AureaImpact kind);    // light / medium / heavy / rigid
  Future<void> transient({double intensity, double sharpness});
}
```

**通道契约**（`ios/Runner/HapticsChannel.swift` ↔ `lib/platform/haptics.dart`）

| 方法 | 参数 | 说明 |
|---|---|---|
| `startRamp` | — | 起一段连续事件（30s + loop，实际由 `stop` 结束） |
| `updateIntensity` | `value: double` | 0..1，改 `hapticIntensityControl` 与 `hapticSharpnessControl` |
| `stop` | — | **无条件调用**：即使 Dart 侧认为没在蓄力也要发，防止原生连续事件一直震到自然结束 |
| `impact` | `kind: String` | light / medium / heavy / rigid → 瞬态强度与锐度 |
| `transient` | `intensity`, `sharpness` | 单次瞬态 |

**失败语义（三类必须分开）**：

| 情况 | 原生侧返回 | Dart 侧行为 |
|---|---|---|
| 设备不支持 Core Haptics | `FlutterError(code: "UNAVAILABLE")` | **永久**降级到 Flutter 离散档位，之后不再调原生 |
| 通道不存在（未注册 / 非 iOS） | `MissingPluginException` | 同上，永久降级 |
| 引擎被系统打断、后台启动失败 | `FlutterError(code: "HAPTICS_ERROR")` | **只降级这一次**，下次仍走原生 |
| 原生侧不回 result（通道实例被释放等） | 无响应 | **250ms 超时**后只降级这一次，下次仍走原生 |

> 若把临时失败也当成"永久不可用"，一次来电就会让整场仪式的渐强触觉消失——这是最容易被忽略的体验事故。

> **另一类更隐蔽的事故：原生侧永不回 result。** `FlutterMethodChannel.setMethodCallHandler` 的闭包通常写
> `[weak self]`，如果通道实例没有被强持有（例如注册时 `_ = HapticsChannel(...)`），实例会被立刻释放，
> 原生侧收到调用后什么都不做、**Dart 侧的 Future 永久挂起**。仪式控制器里有 `await _haptics.stop()`，
> 这会让状态机永久卡在当前阶段。所以两条硬规则：
> 1. **通道实例必须由 `AppDelegate` 强持有**（`register` 返回实例，`@discardableResult`）；
> 2. **Dart 侧每次调用都要 `.timeout()`**，超时按临时失败处理，绝不让触觉把业务流程挂住。
>
> 这两条是实测踩出来的：模拟器上触觉通道曾静默挂死，加上超时与强引用后立即恢复（模拟器不支持 Core Haptics，
> 会收到 `UNAVAILABLE` 并永久降级；**真机振动效果仍需真机验证**）。

iOS 实现要点：
- `CHHapticEngine` 单例，`isAutoShutdownEnabled = true`
- 用 `CHHapticAdvancedPatternPlayer` 播放连续事件，运行时通过 `CHHapticDynamicParameter`（`hapticIntensityControl` / `hapticSharpnessControl`）改强度与锐度
- 引擎被系统中断（来电、后台）后需 `start()` 恢复：监听 `stoppedHandler`（丢弃 player 并置空引擎）与 `resetHandler`（重新 `start()`）
- 事件构造用 `CHHapticEvent(eventType:parameters:relativeTime:duration:)`（注意不是 `timeInterval:`）
- 用户关闭触觉开关 → 全部 no-op

### 11.2 音频

- 全部**程序化合成**（PRD 要求，避免版权素材）。建议在构建期用脚本生成 4–5 个短 WAV/CAF 资产（环境底噪、蓄力上行、点亮和弦、绽放、收束），而不是运行时合成（运行时合成耗 CPU 且有延迟）
- 使用 `audioplayers`，音频会话设为 `ambient`（不打断用户自己的音乐）——**这点很重要**：一个每天打开的仪式 App 抢占用户正在听的音乐会很烦
- 蓄力上行音需支持**随 charge 变调**：用 `setPlaybackRate`（0.8→1.25）近似，或预生成 3 段交叉淡入
- 用户关闭声音 → 全部静音；静音开关（硬件）打开时也静音

---

## 12. 分享卡片合成

### 12.1 关键约束

舞台可能是**原生视图**（Filament/Unity），Flutter 的 `RepaintBoundary.toImage` **抓不到平台视图**。所以合成必须走"字节输入"：

```
舞台.captureSnapshot(2160×3840) → Uint8List（PNG/JPEG）
        ↓
ShareCardComposer（纯 Flutter Canvas，PictureRecorder 离屏绘制）
  背景渐变 + 暗角 → 灵物快照 → 牌面 → 牌名 → 朝向 → 文案 → 日期 → AUREA 字标
        ↓
ui.Image → PNG 字节 → 保存相册 / 系统分享
```

### 12.2 合成器规格

- 输出 **2160×3840**（9:16），逻辑画布按 720×1280 设计，`canvas.scale(3)`
- 精确版式坐标见《设计系统与动效规范》§8
- **文字排版必须自己做断行**（`TextPainter` 分行后逐行绘制），保证与 App 内阅读页断行一致——不一致会让用户觉得"分享出去的和我看到的不一样"
- 峰值内存：2160×3840×4 ≈ 33MB/张。合成完立即 `dispose` 中间 `ui.Image`
- 耗时目标 <1200ms（iPhone 12）；超时风险主要在快照而非绘制
- 失败降级：快照失败 → 用灵物静态主视觉代替；仍失败 → 提示"无法生成卡片"而非崩溃

### 12.3 快照实现的两条路（取决于 M0 定案）

| 舞台 | 快照方式 | 风险 |
|---|---|---|
| 真 3D（Filament/Unity） | 引擎侧离屏渲染指定分辨率 → 平台通道回传 PNG | 引擎是否支持指定分辨率离屏（M0 W1 可行性报告第 4 项） |
| 视频 | ① `RepaintBoundary.toImage`（若 Texture 能被抓到）② 原生 `AVAssetImageGenerator` 按当前时间抽帧 | ①在 iOS 上有失败先例，**W1 必须实测**；②需平台通道 |

### 12.4 保存与分享

- 保存相册用 `gal`（仅需 `NSPhotoLibraryAddUsageDescription`，**不申请完整相册权限**——审核更友好）
- 系统分享用 `share_plus` + `XFile`
- 分享链接：**无后端 → 无短链**。系统分享面板的文本里带 App Store URL（`https://apps.apple.com/app/id<appId>`），上线前替换
- **IG Story 直连：P0 不做**（§23 决策 24）。不配置 `instagram-stories` URL Scheme、不申请 Facebook App ID；用户经系统分享面板选 Instagram 即可，无需额外集成

### 12.5 实现说明（W4 落地）

- 新增 `lib/features/share/`：`share_card_composer.dart`（`PictureRecorder` 离屏 Canvas，
  逻辑 720×1280 → `canvas.scale(3)` 导出 2160×3840 PNG）、`share_actions.dart`
  （保存相册走 `gal`、系统分享走 `share_plus` + `XFile`）、`share_provider.dart`、
  `share_screen.dart`。
- **字节输入**：`stage.captureSnapshot(width:, height:)` 回传 `Uint8List`；解码失败或
  返回 null 时用程序化灵物光晕占位，**不阻断分享**。牌面几何抽成
  `features/reading/card_art.dart` 的 `paintCardArt()`，阅读页与分享卡片共用同一套，
  消除"两处各写一套"的风险。
- **断行一致性**：合成器直接复用 `LineBreaker`（28pt/40、560 宽）；≤5 行原样，
  6 行降 26pt/38，>6 行截断至 5 行加省略号并回调 `onCopyOverflow`（内容缺陷信号）。
- **内存**：中间 `ui.Image` / `Picture` 在 `finally` 里 `dispose`，峰值约 33MB/张。
- **依赖**：`gal ^2.3.3`、`share_plus ^13.3.1`；Info.plist 只加
  `NSPhotoLibraryAddUsageDescription`（不申请完整相册读取权限）。
- **App Store 链接**：`shareActions.dart` 的 `kAppStoreUrl` 是占位
  `id0000000000`，**上线前必须替换为真实 App ID**（M2 提审清单）。
- 单测：输出尺寸、字节输入/fake 解码、快照降级、>6 行截断、日期格式化、合成异常契约。

---

## 13. 设备分级与性能

### 13.1 设备分级（Platform Channel）

```dart
enum RenderTier { high, medium, low }

class DeviceInfo {
  final RenderTier tier;
  final bool lowPowerMode;     // NSProcessInfo.isLowPowerModeEnabled
  final ThermalState thermal;  // nominal / fair / serious / critical
  final String modelId;        // 'iPhone13,2'
}
```

| 档位 | 判定 | 粒子 | 帧率目标 | 特效 |
|---|---|---|---|---|
| high | iPhone 12 及以上 | 4000 | 60 | 全开 |
| medium | iPhone X–11 | 2000 | 60（必要时 30） | 关闭屏幕空间扭曲 |
| low | 更低 / 低电量 / 热状态 serious+ | 1000 | 30 | 关闭后处理 bloom |

**通道契约**（`ios/Runner/DeviceChannel.swift` ↔ `lib/platform/device.dart`）

- 方法通道 `aurea/device`：`getInfo` / `startMonitoring` / `stopMonitoring`
- 事件通道 `aurea/device/events`：电量、热状态、低电量模式变化时推送（原生侧负责回到平台线程再发事件）
- `getInfo` 返回：`modelId`（如 `iPhone13,2`）、`baseTier`（机型决定的基础档位）、`lowPowerMode`、`thermal`、
  `batteryLevel`（-1 = 未知）、`batteryState`、`systemVersion`
- **原生只如实上报原始状态，降档与迟滞决策全部在 Dart**（`DeviceMonitor`），这样规则可单测、不必为了调参重编 iOS

**动态降级（迟滞）**：
- 热状态 `serious` → **立即**降一档；`critical` → 直接降到 `low`
- 低电量模式 → 降一档（离散开关，不设迟滞）
- 回到 `nominal/fair` 后，若此前是**因热状态**降的档，必须**稳定 30s** 才升回（避免在临界点反复抖动）；
  等待期间若再次变热，升档定时器取消
- 每次档位变化都通过 `DeviceMonitor.onTierChanged` 发出，舞台与埋点（`render_tier_changed`）都从这里读
- 原生通道不可用时（未注册 / 非 iOS）不做动态降级，按 `high` 起步并标记 `isNative = false`；
  **将来上安卓必须补真实探测**，否则安卓会一律跑在 high 档

### 13.2 性能预算

| 项 | 预算 |
|---|---|
| 冷启动到主场景 | <2.0s（iPhone 12） |
| 蓄力期间掉帧 | 0 帧 >16.7ms（high 档） |
| 主场景常驻内存 | <350MB |
| 分享合成 | <1.2s，峰值 <+80MB |
| 包体 | <80MB |
| 连续使用 5 分钟机身温度 | 不触发系统热警告 |

### 13.3 帧率监控

开发期接入 `SchedulerBinding.addTimingsCallback`，统计 >16.7ms 的帧数与最长帧，按 `render_tier` 上报到遥测（**仅采样，不逐帧上报**）。这是判断"炫酷是否以卡顿为代价"的唯一客观数据。

---

## 14. 无障碍

| 项 | 实现 |
|---|---|
| Reduce Motion | 读 `MediaQuery.disableAnimations` + 设置覆盖；降级表见 §10 |
| 动态字号 | 支持系统字号缩放，**上限 1.4×**（再大会破坏信件式排版）；主文案随字号缩放，UI 标签不缩放 |
| VoiceOver | 舞台语义化：`"Your object, Ember, resting. Double tap and hold to light it."`；蓄力期间朗读进度（每 25% 一次）；卡牌朗读 `"Stillness, shadow side"` + 文案全文 |
| 长按替代 | VoiceOver 开启时，长按改为**双击触发自动蓄力**（3 秒自动完成），否则 VoiceOver 用户无法完成核心流程 |
| 对比度 | 正文 ≥7:1；次要文字 ≥4.5:1；**第三级文字仅用于非必要信息** |
| 不靠颜色区分 | Upright/Shadow 除色调外还有几何形变与文字标签 |
| 触觉可关 | 设置页开关 |
| 键盘/外接 | P0 不支持 |

### 14.1 实现说明（W4 落地）

- **动态字号**：`AureaApp.builder` 统一 `textScaler.clamp(1.0, 1.4)`（§3.3）；
  `LineBreaker` 接收 `MediaQuery.textScalerOf`，保证断行与实际渲染一致。
- **Reduce Motion**：设置页三档（跟随系统 / 强制开 / 强制关）经
  `resolveReduceMotion(systemDisableAnimations, override)` 解析；状态机 `setReduceMotion`
  同步给舞台，改动后 `ref.listen` 即时生效。阅读页整段 400ms 淡入、舞台停呼吸、
  取消陀螺仪视差（后两项由舞台实现响应）。
- **VoiceOver 长按替代**：`RitualScreen` 检测 `MediaQuery.accessibleNavigationOf`；
  开启时**禁用长按**、改为 `onDoubleTap` 触发 `pressStart()` 自动蓄力（3 秒自然完成），
  否则读屏用户无法完成核心流程。
- **舞台语义化**：休眠态播报 "Your object, {id}, resting. Double tap and hold to light it."；
  蓄力期用 `liveRegion` 每跨 25% 播报一次进度（不在每帧播报）；已点亮播报 "Lit for today."。
- **卡牌/文案朗读**：`CardFace` 已有 `Semantics(image:true, label: 牌名 + 朝向)`；
  `_RevealLines` 用整段 `Semantics(label: 全文)` 包住逐行动画，读屏用户无需逐行等待。
- **不靠颜色区分**：Upright/Shadow 三重编码（色调 + 几何 + 文字标签）在
  `card_art.dart` / 阅读页标签处实现，分享卡片共用同一几何。
- **对比度**：正文 `text/primary` ≥7:1、次要 `text/secondary` ≈8:1；
  `text/tertiary` 仅用于版本/日期等非必要信息。

---

## 15. 通知

- `flutter_local_notifications` + `timezone`，本地定时，**无服务端推送**
- 每天 1 条，用户设定时间（默认 08:00）；用 `zonedSchedule` + `matchDateTimeComponents: DateTimeComponents.time` 每日重复
- **重排时机**：App 启动、`resumed`、用户改时间、时区变化（`tz.local` 变化）
- 权限：`requestPermissions(alert: true, sound: true, badge: false)`——**不要 badge**（红点制造焦虑，与产品调性冲突）
- 文案库约 30 条，按日期哈希确定性轮换（同一用户同一周内不重复）。文案要求：**不涉状态、不承诺、不催促**。例：
  - `Your thirty seconds are here.`
  - `It is still dark out. Good time to light something.`
  - `One card. Then you get on with it.`
- **不发送**：连续未打开的催促（"你已经 3 天没来了"）——这是本产品明确不做的事，写进代码注释防止后人加功能

---

## 16. 内购（StoreKit 2，无后端）

### 16.1 方案确认：自写通道（已实现）

PRD 决定不用 RevenueCat。无后端方案能否成立，取决于**设备端本地验签**：只接受 StoreKit 2 的 `VerificationResult.verified`，unverified 交易一律不解锁。

**结论**：不引入 `in_app_purchase` 插件，按 §16.3 自写 StoreKit 2 通道。理由：

1. 自写通道能显式守住"只认 verified"，不依赖插件底层究竟走 StoreKit 1 还是 2；若走 StoreKit 1 收据体系，无后端方案不成立。
2. 项目其余平台能力（触觉/通知/设备/快照）均为自写通道，统一超时与降级约定。
3. 需要的 `currentEntitlements` / `Transaction.updates` / `AppStore.sync()` 在原生侧都是一等 API，没有插件封装损耗。

> 实现文件：`lib/platform/store_kit.dart`、`lib/app/purchase_service.dart`、`ios/Runner/StoreKitChannel.swift`。

### 16.2 需要的接口（无论插件还是自写）

```dart
abstract class StoreGateway {
  Future<List<StoreProduct>> queryProducts(Set<String> ids);
  Future<StorePurchase> purchase(String sku);          // 非消耗型，返回本次结果与交易号
  Future<List<StoreEntitlement>> currentEntitlements(); // 启动对账，权威来源
  Future<List<StoreEntitlement>> restore();             // AppStore.sync() + 权威列表
  Future<void> finishTransaction(String transactionId); // 落库成功后才调用
  Stream<StorePurchase> get updates;                    // 外部购买/退款/待批准
}
```

相对早期草图的调整：`purchase` 直接返回本次结果（含 `transactionId` 与状态），`currentEntitlements` / `restore` 返回带交易号的权威列表，便于精确落库与对账；`complete` 改名为 `finishTransaction`，强调时序。

### 16.3 自写通道实现（已落地）

`StoreKitChannel.swift` 用 StoreKit 2 原生 API：

- `Product.products(for:)` 拉商品（真实价格以 StoreKit 返回为准）
- `product.purchase()` 购买，只接受 `.success(.verified(_))`
- `Transaction.currentEntitlements` + `VerificationResult` 本地验签（**"无后端"成立的关键**）
- `Transaction.updates` 经 EventChannel 推送外部购买、退款/撤销、Ask to Buy 批准
- `AppStore.sync()` 实现恢复购买
- **时序**：Dart 先 `addEntitlement` 落库，再 `finishTransaction`；掉电不丢单
- **撤销**：交易 `revocationDate != nil` 推 `revoked`，Dart 侧删除本地权益

`ChannelStoreGateway` 的超时分两档：查询/对账/finish 为 8 秒；购买/恢复为 5 分钟（必须等用户完成系统支付面板或 Apple ID 登录）。非 iOS（`flutter test` 默认平台）与通道缺失时降级为 `NoopStoreGateway`，不产生假成功。

`purchaseServiceProvider` 在首次装配时注册 `Transaction.updates` 与 `resumed` 对账；启动对账由 `entitlementsProvider.build()` 完成，避免在 build 期 invalidate。

### 16.4 权益与 SKU（已实现）

| 项 | 规则 |
|---|---|
| SKU 命名 | `aurea.object.<id>`（例 `aurea.object.tide`）；P1 牌组包 `aurea.deck.<id>` |
| 商品类型 | 全部**非消耗型**（可恢复） |
| 权益来源 | **以 StoreKit `currentEntitlements` 为权威**，本地 sqlite3 只是缓存。启动 + `resumed` 对账，本地多出的权益不删（可能是网络问题），本地缺少的权益补上。实现见 `EntitlementsNotifier.build()` / `StorePurchaseService.reconcile()` |
| 恢复购买 | 设置页 + 付费墙底部，已接 `AppStore.sync()` |
| 失败态 | 网络失败 → 可重试；取消 → 静默；待批准 → `Waiting for approval.`；撤销 → 删除本地权益 |
| 促销价 | 用 App Store Connect 的促销价格功能（PRD 已放弃优惠码） |

**合规**：商品描述只讲视觉与内容；每个 SKU 在 App Store Connect 配审核截图；**付费墙不做倒计时、不做"仅此一次"**（Apple 对诱导性设计 increasingly 严格）。

---

## 17. 埋点

TelemetryDeck，App ID 通过 `--dart-define=TELEMETRY_APP_ID=...` 注入（**不进代码库**）。

| 事件 | 属性 |
|---|---|
| `app_launched` | `cold_start_ms`, `render_tier` |
| `onboarding_step` | `step`, `action`（entered/skipped/completed） |
| `object_lit` | `object_id`, `date_key` |
| `ritual_cancelled` | `charge_at_cancel` |
| `card_drawn` | `card_id`, `orientation`, `register`, `copy_id`, `copy_revision`, `content_version` |
| `reading_completed` | `copy_id`, `copy_revision`, `content_version`, `card_id`, `orientation`, `register`, `dwell_ms`, `is_first_view_today`, `is_new_user` |
| `card_kept` | `copy_id`, `copy_revision` |
| `share_created` | `copy_id`, `copy_revision`, `content_version`, `card_id`, `orientation`, `register`, `object_id`, `is_first_view_today` |
| `paywall_shown` | `sku`, `trigger` |
| `purchase_completed` | `sku`, `price` |
| `render_tier_changed` | `from`, `to`, `reason` |
| `content_load_failed` | `file`, `error` |

**禁止上报**：生日、灵物名字、完整日期（`date_key` 只用于内部去重，不上报）、设备名、IP。**生日绝不出设备**——这是产品承诺，写进代码 review 清单。

**A/B 口径**：完整定义见 §8.5。实现时必须守住四点：
1. `share_rate = share_created / reading_completed`，两者都**只计 `is_first_view_today = true`**
2. 聚合键必须是 `copy_id + copy_revision + content_version`——只按 `copy_id` 聚合会把改写前后的数据混在一起
3. **只在同一 `register` 内部排名**，不跨 `contentVersion` 比较
4. 样本量门槛见 §8.5.3：单条曝光 < 500 时不做任何淘汰

`is_new_user` 定义：首次完成仪式的当天为 `true`（本地 `first_launch_at_ms` 与今日同日期）。本地 `CopyStats` 表仅作去重与调试镜像，**遥测为权威**。

---

## 18. 错误处理与离线

| 原则 | 说明 |
|---|---|
| 跨层不抛异常 | 用 `Result<T, AppError>`；只有真正不可恢复的初始化失败才 `throw` |
| 离线优先 | 除内购外全部功能离线可用。无网络时付费墙显示"需要联网"而非空白 |
| 用户可见错误 | 必须说人话 + 给下一步。禁止显示 "Error: -1009" |
| 内容加载失败 | 阻断级（无法抽牌）→ 提示更新 App；非阻断（通知文案）→ 用兜底文案 |
| 舞台异常 | 舞台崩溃/黑屏 → 降级为静态灵物图 + 上报；不阻塞仪式流程 |
| 全局兜底 | `FlutterError.onError` + `PlatformDispatcher.onError` → 上报 + 不白屏（保留上一个可交互画面） |

---

## 19. 隐私与合规（提审相关）

### 19.1 iOS 隐私清单 `PrivacyInfo.xcprivacy`（必做，缺失直接拒审）

| 声明 | 值 |
|---|---|
| `NSPrivacyTracking` | `false` |
| `NSPrivacyTrackingDomains` | 空 |
| `NSPrivacyCollectedDataTypes` | 仅声明 TelemetryDeck 采集的最小项（设备型号、系统版本、崩溃信息），**不声明生日等用户内容** |
| `NSPrivacyAccessedAPITypes` | `UserDefaults`（CA92.1）、`FileTimestamp`（C617.1，SQLite 数据库文件读写）、`DiskSpace`（E174.1，如用到）、`SystemBootTime`（35F9.1，如用到） |

> 每个"必需原因 API"都要填对应 reason code，**填错或漏填是 2024 年后最常见的拒审原因之一**。上线前用 Xcode 的 Privacy Report 复核。

### 19.2 权限文案（Info.plist）

| 键 | 文案 |
|---|---|
| `NSPhotoLibraryAddUsageDescription` | `Aurea saves your card to your photos so you can share it.` |
| `NSUserNotificationsUsageDescription` | （系统不显示文案，但需配置） |

**不申请**：相机、麦克风、定位、通讯录、完整相册、IDFA。

### 19.3 禁用词防线

- 扫描范围：`lib/**/*.dart` 字符串字面量 + `lib/l10n/*.arb` + `assets/content/**`（规则 R21，见 §8.4.1）
- 词表在 `tools/wordlists/`（按类别分文件），与 PRD §1、《文案体系》§3 保持一致；**改词表属于合规变更，PR 须 @ 产品确认**
- 技术标识符豁免走 `tools/wordlists/allowlist.txt`，格式 `词|理由|批准人`；**用户可见文案一律不得进白名单**
- **新增或修改任何 UI 文案必须过这个脚本**，写进 PR 检查清单

### 19.4 免责声明

设置页 + 法务页 + 首次启动可点：`Aurea is a tool for reflection. It does not predict the future and is not a substitute for professional advice.`

---

## 20. 测试策略

| 层 | 内容 | 工具 | 门槛 |
|---|---|---|---|
| 纯算法单测 | 抽牌确定性、每日闸门（含时钟回拨/跨时区/DST）、寄存器分配、seed 稳定性 | `dart test` | 必过，覆盖率 ≥90% |
| 状态机单测 | 事件序列 → 状态 + 舞台调用顺序（fake stage） | `flutter test` | 必过 |
| 内容校验 | §8.4.1 全部 23 条规则 | `dart run tools/check_content.dart` | CI 阻断；发版 tag 加 `--strict` |
| 校验器自测 | 每条规则至少一个反例，断言退出码与规则号 | `test/tools/check_content_test.dart` | 必过 |
| 文案排版预检 | 全量 `active` 文案在分享卡片版式（560 宽 / 28pt）下 ≤5 行（R23） | widget 测试 + 真实字体 | 必过 |
| Widget 测试 | 关键页面渲染、按钮可点、禁用词脚本 | `flutter test` | 必过 |
| 黄金测试 | 分享卡片版式（固定输入 → 固定 PNG 比对） | `golden_toolkit` | 警告级（人工看） |
| 集成测试 | 完整仪式流程（用 fake 舞台与 fake StoreKit） | `integration_test` | 必过 |
| 真机手测 | 触觉、发热、帧率、通知、IAP 沙盒、VoiceOver、Reduce Motion | 人工清单 | 提审前全绿 |
| 性能 | 冷启动、帧率、内存、合成耗时 | Xcode Instruments + 遥测 | 达 §13.2 预算 |

**必须真机验证、无法自动化**的项（提审前 checklist）：
- [ ] 触觉渐强在 iPhone 12+ 与旧机型上都可感知
- [ ] 长按手势不被舞台吃掉
- [ ] 分享快照在两种舞台实现下都能出图
- [ ] 低电量模式与热降级生效
- [ ] VoiceOver 能完成完整仪式
- [ ] Reduce Motion 下全程可完成
- [ ] StoreKit 沙盒：购买、恢复、取消、Ask to Buy 四种路径
- [ ] 跨日：改系统日期验证锁与解锁
- [ ] 通知在改时区后时间正确

---

## 21. 构建与发布

| 项 | 配置 |
|---|---|
| Flavors | `dev`（本地 mock 舞台与假 IAP）/ `prod` |
| 注入 | `--dart-define=TELEMETRY_APP_ID`、`FLAVOR` |
| 最低系统 | iOS 16.0（不做版本分层） |
| 签名 | 个人开发者账号，自动签名；真机 UDID 注册 |
| 版本 | `1.0.0+1`，Build 号递增 |
| CI（最小） | `flutter analyze` + `dart test` + `check_content` + `check_banned_words`（发版 tag 追加 `--strict`） |
| TestFlight | M2 结束发内部测试；M3 灰度 |
| 崩溃 | TelemetryDeck 崩溃信号（Sentry 等带追踪的 SDK 不用） |

---

## 22. M1 任务拆解（5 周，1 名 Flutter 全职 + AI 写码）

| 周 | 任务 | 出口 |
|---|---|---|
| **W1** | 项目骨架、路由、主题 token、sqlite3 v1 + 迁移骨架、内容加载、`check_content` 脚本、平台通道（触觉/设备） | 空壳 App 能跑通启动→主场景；内容校验脚本可用 |
| **W2** | 仪式状态机 + fake 舞台接入 + 蓄力/触觉/音频 + 舞台契约补完（生命周期/画质） | 用 fake 舞台能完整走完 dormant→kept；单测过 |
| **W3** | 抽牌引擎 + 阅读页（逐行浮现）+ 收藏架 + onboarding 四步 | 真实内容走通全流程；onboarding 可完成 |
| **W4** ✅ | 分享卡片合成 + 设置页 + 无障碍（VoiceOver/Reduce Motion/动态字号） | 164 项单测全绿；能导出 2160×3840 卡片；VoiceOver 双击可完成仪式；iOS 模拟器构建通过。通知通道已在 W3 落地（onboarding S4） |
| **W5** | 接入 M0 定案的舞台实现 + 联调 + 性能与真机手测清单 + 缺陷修复 | M1 出口：真机上完整走通每日仪式，帧率达标 |

**M2（4 周）前端任务预览**：StoreKit 2 接入与对账、埋点全量、分享面板、TestFlight、提审材料、隐私清单、崩溃兜底。

**风险前置**：W1 结束前必须回答"StoreKit 2 插件是否够用"（§16.1），否则 M2 第一周会被占满。

---

## 23. 已定事项（第四批，用户已确认）

| # | 议题 | 决策 | 落地影响 |
|---|---|---|---|
| 22 | Sign in with Apple | **P0 移除** | 不做账户体系；设置页无登录项；换机数据迁移依赖设备备份（§7.2）。P2 若做 CloudKit 同步再引入 |
| 23 | 历史记录页 | **不进 P0** | `draws` 表照常落库（§7.1）；P0 只在主场景展示今日牌；P1「牌义图鉴」直接复用该表 |
| 24 | IG Story 直连 | **P0 不做** | 分享只做「存相册 + 系统分享面板」（§12.4）；不配置 `instagram-stories` URL Scheme，不申请 Facebook App ID |

**连带修订（已同步到 PRD）**：§4 P0 模块移除「账户」；§11.1 分享渠道改为「存相册 / 系统分享面板（带 App Store 链接）」；§14.5 技术栈移除 `sign_in_with_apple`。

---

## 附录 A：与 M0 契约的差异（修订说明）

| 项 | M0 交接单 | 本设计 | 原因 |
|---|---|---|---|
| 蓄力驱动 | UI 层 `Timer` 直接调 `updateCharge` | `RitualController` 驱动，UI 只发事件 | 跨页面/跨生命周期可恢复；触觉音频舞台共用一份 charge；可单测 |
| 舞台接口 | 7 个方法 | 增加 `pause()` / `resume()` / `setRenderTier()` / `dispose()` | 后台暂停省电；画质降级；避免泄漏 |
| 快照返回 | `Uint8List` | `Uint8List`（保持） | 两种舞台实现都能满足 |
| 触觉 | `HapticFeedback` | 自写 Core Haptics 通道 | 离散档位做不出渐强 |
| 状态枚举 | `ObjectPhase`（舞台） | 新增 `RitualPhase`（业务） | 业务状态比舞台状态多（reading/kept），两者映射见 §4.3 |

**`ObjectPhase` 保持不变**——M0 的两条轨实现不需要改签名，只需补方法。

## 附录 B：关键代码骨架索引

| 文件 | 内容 |
|---|---|
| `domain/pure/daily_gate.dart` | §5 |
| `domain/pure/draw_engine.dart` | §6.1 |
| `domain/ritual/ritual_controller.dart` | §4.4 |
| `data/db/schema.dart` | §7.1 DDL + 迁移表 |
| `data/db/app_database.dart` | §7.2 迁移执行 |
| `data/repositories/sqlite_ritual_repository.dart` | §7.1 读取约定（`columnAt`） |
| `tools/checker/content_checker.dart` | §8.4.1 规则实现 |
| `tools/checker/ui_string_scanner.dart` | §8.4.1 R21 |
| `platform/haptics.dart`（Dart 侧抽象 + 通道降级） | §11.1 |
| `platform/device.dart`（探测 + 档位迟滞） | §13.1 |
| `ios/Runner/HapticsChannel.swift` | §11.1 |
| `ios/Runner/DeviceChannel.swift` | §13.1 |
| `core/text/line_breaker.dart` | §8.6 共享断行器 |
| `core/widgets/aurea_button.dart` | §10 主按钮组件（Primary / TextLink） |
| `features/reading/reading_view.dart` | §9 S6 阅读页信件式版式 |
| `features/reading/card_face.dart` | §9 S6 牌面三重编码 |
| `domain/pure/reading_gate.dart` | §9 S6 阅读闸门（最短停留 3s） |
| `test/tools/share_card_precheck_test.dart` | §8.6 R23 预检 |
| `domain/models/profile.dart` | §7.1 档案模型 |
| `domain/pure/birthday.dart` | §9 S2 生日校验 |
| `platform/notifications.dart` | §9 S4 / §8.7 通知通道 |
| `ios/Runner/NotificationsChannel.swift` | §9 S4 / §8.7 |
| `features/onboarding/onboarding_screen.dart` | §9 S1–S4 |
| `features/onboarding/object_preview.dart` | §9 S1/S3/S8 程序化预览 |
| `features/collection/collection_screen.dart` | §9 S8 |
| `features/collection/paywall_sheet.dart` | §9 S9 |
| `features/share/share_card_composer.dart` | §12.2 |
| `tools/check_content.dart` | §8.4 |
| `tools/schemas/copy.schema.json` | §8.3 |
| `tools/wordlists/*.txt` | §8.4.3 |
| `tools/sku_manifest.json` | §8.4.1 R22 |

---

*本文件为前端实现依据，随 M0 定案与实现反馈持续更新。视觉与动效数值以《Aurea-设计系统与动效规范.md》为准。*
