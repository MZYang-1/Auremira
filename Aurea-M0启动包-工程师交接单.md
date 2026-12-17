# Aurea M0 启动包（工程师交接单）

**日期**：2026-12-08
**周期**：4 周（W1–W4）
**人力**：Flutter 工程师 1 名全职 + AI 写代码 + 产品（素材生成与决策）
**目标**：在投入 12 周功能开发之前，把"3D 到底能炫到什么程度"这个不确定性打掉

---

## 1. 五分钟背景

我们在做一个 iOS 优先的每日仪式 App（Flutter）。用户每天打开 App，长按 3 秒点亮一个悬浮的 3D 灵物，抽一张牌，读一句关于自己的话。

**产品定位不是算命**，是"每日正念仪式"。这一点对技术实现有影响：所有文案和元数据不能用占卜类词汇，牌组是原创的 48 张抽象符号牌，不是塔罗。

**M0 只验证一件事：灵物的视觉表现力。** 不做账户、不做内购、不做通知、不做数据持久化。

---

## 2. 两条轨

因为团队没有 3D/Shader 美术，且 3D 引擎选型未定，M0 并行做两个小样，W4 真机对比后定案。

| | 轨 1：真 3D | 轨 2：视频驱动 |
|---|---|---|
| 做法 | Filament（或 Unity）渲染程序化几何体 + 自定义着色器 | 播放 AI 生成的循环视频，叠加实时粒子与光效 |
| 优势 | 可真正旋转、无限变体、包体小 | 视觉上限高、无需调 shader |
| 劣势 | shader 表现力靠 AI 调，风险高 | **不可真正旋转**、包体大 |
| 素材 | 无（代码生成） | 9 条循环视频（产品手工生成） |

**已确认**：可以接受 M0 结论为"放弃真 3D、改为视频驱动"。所以两条轨都可以放胆做，不必为了保住 3D 而将就。

---

## 3. 最重要的一条：3D 视图与 UI 必须解耦

M0 结束时可能换引擎。所以业务代码不能依赖具体的渲染实现。

**做法**：定义一个 `ObjectStageController` 契约，UI 层只依赖它。轨 1 和轨 2 各提供一个实现，W4 定案后删掉另一个，**业务代码一行不用改**。

### 3.1 状态定义

```dart
import 'package:flutter/foundation.dart';

/// 灵物场景的阶段。UI 层与 3D/视频视图之间唯一的语义契约。
enum ObjectPhase {
  /// 休眠态：暗、缓慢呼吸、无光
  dormant,

  /// 蓄力中：长按过程中，charge 从 0 走到 1
  charging,

  /// 已点亮：稳定发光、粒子活跃、缓慢自转
  lit,

  /// 绽放：抽牌瞬间的光爆，持续 2–3 秒
  blooming,

  /// 牌已揭晓：卡牌悬浮在灵物旁
  revealed,
}

@immutable
class ObjectState {
  final ObjectPhase phase;

  /// 长按蓄力进度，0.0–1.0。charging 阶段由 UI 层驱动
  final double charge;

  /// 灵物标识：'ember' | 'tide' | 'orbit'
  final String objectId;

  /// 生日哈希，决定色调与结构变体。同一生日永远得到同一变体
  final int seed;

  /// 系统"减弱动效"开启时为 true，视图应降级为淡入淡出
  final bool reduceMotion;

  const ObjectState({
    required this.phase,
    required this.charge,
    required this.objectId,
    required this.seed,
    this.reduceMotion = false,
  });

  ObjectState copyWith({
    ObjectPhase? phase,
    double? charge,
    String? objectId,
    int? seed,
    bool? reduceMotion,
  }) {
    return ObjectState(
      phase: phase ?? this.phase,
      charge: charge ?? this.charge,
      objectId: objectId ?? this.objectId,
      seed: seed ?? this.seed,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }
}
```

### 3.2 控制器契约

```dart
/// 灵物舞台控制器。轨 1（真 3D）与轨 2（视频）各提供一个实现。
/// UI 层只依赖这个接口，不依赖任何渲染细节。
abstract class ObjectStageController extends ChangeNotifier {
  ObjectState get state;

  /// 切换灵物。seed 决定色调与结构变体。
  Future<void> setObject(String objectId, {required int seed});

  /// 用户开始长按
  void beginCharge();

  /// 长按过程中持续回调，value 为 0.0–1.0
  void updateCharge(double value);

  /// 蓄力完成（value 达到 1.0）后调用：dormant → lit
  Future<void> completeCharge();

  /// 用户中途松手：回退到 dormant
  Future<void> cancelCharge();

  /// 播放抽牌瞬间的绽放效果：lit → blooming → revealed
  Future<void> playBloom();

  /// 回到休眠态（次日重置用）
  Future<void> reset();

  /// 截取当前画面，用于生成分享卡片。
  /// 目标 2160×3840。轨 2（视频）需要能截取当前视频帧。
  Future<Uint8List> captureSnapshot({int width = 2160, int height = 3840});
}
```

### 3.3 舞台 Widget 契约

```dart
/// 灵物舞台 Widget。内部可以是 3D 视图，也可以是视频 + 特效层。
abstract class ObjectStage extends StatelessWidget {
  const ObjectStage({super.key, required this.controller});

  final ObjectStageController controller;
}
```

### 3.4 UI 层的用法（两条轨完全一致）

```dart
class RitualScreen extends StatefulWidget {
  const RitualScreen({super.key, required this.stage});

  final ObjectStage stage; // 由外部注入：轨 1 或轨 2 的实现

  @override
  State<RitualScreen> createState() => _RitualScreenState();
}

class _RitualScreenState extends State<RitualScreen> {
  final _charge = ValueNotifier<double>(0);
  Timer? _ticker;

  void _onLongPressStart(LongPressStartDetails _) {
    _ticker = Timer.periodic(const Duration(milliseconds: 16), (t) {
      _charge.value = (_charge.value + 0.016 / 3.0).clamp(0.0, 1.0);
      widget.stage.controller.updateCharge(_charge.value);
      if (_charge.value >= 1.0) {
        t.cancel();
        widget.stage.controller.completeCharge();
      }
    });
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    _ticker?.cancel();
    if (_charge.value < 1.0) {
      widget.stage.controller.cancelCharge();
    }
    _charge.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: _onLongPressStart,
      onLongPressEnd: _onLongPressEnd,
      child: Stack(children: [widget.stage, /* 文案层等 */]),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _charge.dispose();
    super.dispose();
  }
}
```

**注意**：蓄力时长固定 3 秒（`0.016 / 3.0` 的含义是每 16ms 增加 1/3 秒的进度）。触觉反馈强度应与 `charge` 同步渐强——这是关键体验放大器，M0 就要验证。

---

## 4. 周计划

| 周 | 轨 2（视频驱动） | 轨 1（真 3D） | 产品 |
|---|---|---|---|
| **W1** | Flutter 骨架 + `VideoObjectStage`（循环视频 + 加色混合 + 状态切换） | **Filament 可行性报告（2 个工作日内出结论）** + 3D 轨骨架 | 生成 Ember / Tide / Orbit 基准图与 9 条视频 |
| **W2** | 叠加实时粒子 + 光晕 + 屏幕空间扭曲；接入触觉 | 3 款程序化几何 + 基础材质着色器 | 生成首批 8 张牌面验证风格统一性 |
| **W3** | 蓄力交互完整实现；性能测试（帧率、内存、发热） | 写材质/光效 shader；粒子；蓄力交互 | 审阅小样，给审美反馈 |
| **W4** | 真机对比评审；包体与帧率数据 | 真机对比评审；包体与帧率数据 | **定案** |

---

## 5. W1 交付物与验收标准

### 5.1 共同交付物
- [ ] Flutter 项目骨架（iOS 16 最低版本，**不做版本分层**）
- [ ] `ObjectState` / `ObjectStageController` / `ObjectStage` 契约实现
- [ ] 一个最小可运行 demo：长按 3 秒 → 灵物从 dormant 切到 lit

**验收**：真机上能跑通长按点亮全流程，触觉渐强可感知。

### 5.2 轨 2 交付物
- [ ] `VideoObjectStage`：循环播放视频 + 与 UI 层加色混合
- [ ] 状态切换：dormant / lit / blooming 三条视频无缝切换

**验收**：
- 连续播放 2 分钟**看不出循环接缝**
- 三态切换无黑屏、无闪烁
- 3 条视频同时驻留时的内存占用可接受

### 5.3 轨 1 交付物（最高优先级：可行性报告）
**2 个工作日内**回答以下问题，逐项打勾或打叉：

| # | 问题 | 结论 |
|---|---|---|
| 1 | Filament 插件是否支持**自定义 GLSL 材质**？ | |
| 2 | 是否支持**后处理**（bloom / 辉光）？ | |
| 3 | 是否有**粒子系统**？GPU 还是 CPU？ | |
| 4 | 能否**离屏渲染指定分辨率**（截图要 2160×3840）？ | |
| 5 | iOS 16 最低版本下 Metal 后端是否可用？ | |
| 6 | 3D 视图是否**吃掉触摸事件**（与 Flutter 长按手势冲突吗）？ | |
| 7 | 包体增量多少 MB？ | |
| 8 | 插件最近维护时间？是否有已知 issue？ | |

**如果 Filament 任何一项关键能力（1、2、4）不满足，立刻切换到 Unity as Library，并在报告中给出接入成本估算（预计几天）。**

---

## 6. 需要工程师在 W1 内回答的技术问题

### 轨 2（视频）
| # | 问题 |
|---|---|
| 1 | 加色混合用什么实现？`BlendMode.plus` / `ShaderMask` / `saveLayer`？各自性能如何？ |
| 2 | 循环视频用什么播放器？`video_player` 官方插件能否做到无缝循环（首尾帧相同时）？ |
| 3 | 3 条视频同时驻留的内存峰值是多少？是否需要按状态懒加载？ |
| 4 | `captureSnapshot` 如何实现？需要能截取**当前视频帧**并与 UI 层合成为 2160×3840 图片 |
| 5 | 发热情况：连续运行 5 分钟的机身温度与帧率曲线 |

### 轨 1（真 3D）
| # | 问题 |
|---|---|
| 6 | 程序化几何（参数化晶体、液态球、同心环）在 Filament 里怎么生成？有无现成的几何 API？ |
| 7 | AI 写的 GLSL 着色器如何调试？Xcode Metal Shader Validation 够用吗？ |
| 8 | 灵物自转 + 陀螺仪视差（用户倾斜手机时灵物轻微偏移）是否可行？ |

### 共同
| # | 问题 |
|---|---|
| 9 | iOS 16 最低版本 + Xcode 26.4.1 + Flutter 3.38.7 的组合有无已知问题？ |
| 10 | 分享卡片截图（2160×3840）在真机上的耗时与内存峰值？会不会崩？ |

---

## 7. 目录结构建议

```
lib/
  stage/                      # 灵物舞台（3D/视频的抽象层）—— M0 的核心
    object_state.dart         # 状态定义
    object_stage_controller.dart  # 契约
    object_stage.dart         # Widget 契约
    filament/                 # 轨 1 实现（W4 后可能删除）
    video/                    # 轨 2 实现（W4 后可能删除）
  ritual/                     # 每日仪式流程（蓄力交互、文案层）
  ui/                         # 通用 UI 组件
  main.dart
assets/
  video/                      # 轨 2 的 9 条循环视频
  placeholder/                # 3 张占位牌面
```

**M0 阶段不要建**：`models/`、`services/`、`data/`、`features/` 等业务目录。等 M1 再按需扩展。

---

## 8. M0 明确不做的事

避免过度设计，把时间全花在视觉表现力上：

- ❌ 账户登录（Sign in with Apple）
- ❌ 内购
- ❌ 通知
- ❌ 数据持久化（Drift / iCloud）
- ❌ 真实牌组（用 3 张占位牌）
- ❌ 真实文案（用占位文案）
- ❌ 多语言
- ❌ 深色/浅色模式适配（全程深色）
- ❌ iOS 17+ 版本分层（**全部按 iOS 16 实现**）
- ❌ 动画缓动精修（W3 再做）
- ❌ 完整 48 张牌面

---

## 9. 环境（本机已确认）

| 项 | 版本 |
|---|---|
| Flutter | **3.38.7**（stable） |
| Dart | 3.10.7 |
| Xcode | **26.4.1**（Build 17E202） |
| ffmpeg | 8.1 |

**真机需求**：
- 1 台 **iPhone 12 或以上**（性能基准，60fps 目标）
- 1 台 **iPhone X / 11**（测低端机降级策略）

**素材处理**：产品手工生成的视频放在 `assets/video/`，工程师提供压缩命令（见《美术资产提示词手册》§7.1，目标 2–4MB/条）。

---

## 10. W4 定案的四个判断题

M0 结束时按顺序回答：

1. **哪个更炫？**——这是产品的核心卖点，不妥协。
2. **哪个更可控？**——shader 调参成本 vs 视频抽卡成本（产品侧的重复生成次数）。
3. **包体与性能是否达标？**——目标 < 80MB / iPhone 12 以上 60fps。
4. **是否保留"可旋转灵物"这个交互？**——若放弃，视频轨立刻胜出。

**补充判断**：如果两条轨都做不到"炫"，不要勉强上线，回到方案讨论（可能是引擎选型问题，也可能是这个视觉母题本身不够有冲击力）。

---

## 11. 风险提示

| 风险 | 应对 |
|---|---|
| Filament 插件关键能力缺失 | W1 的 2 天可行性报告就是为此设计；不行立刻切 Unity |
| AI 写的 shader 调不到位 | 这是轨 1 最大的不确定性。W3 若仍不达标，提前向产品预警 |
| 视频循环接缝明显 | 首尾帧用同一张基准图生成；仍跳变则用 ffmpeg 交叉淡化 |
| 长按手势与 3D 视图冲突 | 用 `GestureDetector` 包裹 3D 视图；若 3D 视图吃掉触摸事件，考虑 `IgnorePointer` + 自定义命中测试 |
| 截图崩溃（2160×3840 高分辨率） | 分块渲染或降低截图分辨率；W1 就要验证 |
| 发热与降频 | 蓄力限制 3 秒；lit 态降低粒子数量；提供低电量模式降级 |

---

*M0 结束时应产出：定案结论 + 两条轨的真机录屏对比 + 包体与性能数据 + M1 的技术方案。*
