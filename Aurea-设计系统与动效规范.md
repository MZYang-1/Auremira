# Aurea — 设计系统与动效规范

**日期**：2026-12-08
**版本**：v1.3（v1.2 → v1.3：W4 分享卡片版式落地——§8 坐标已在 `ShareCardComposer` 实现；
牌面几何抽为 `card_art.dart` 与阅读页共用；新增 settings / legal 固定文案，见 §11）
**配套**：《Aurea-前端详细设计.md》（工程实现）
**原则**：本文件是所有视觉数值的**唯一来源**。代码里的颜色/字号/间距/时长必须引用 `lib/core/tokens/`，不允许写字面量。

---

## 1. 五条设计原则

| # | 原则 | 落地含义 |
|---|---|---|
| 1 | **暗场，单一光源** | 全屏近黑，灵物是唯一光源。UI 不得引入第二个发光体（按钮不用高饱和填充） |
| 2 | **金色要克制** | 金色只用于：灵物光效、当前状态、关键动作。到处用金 = 廉价 |
| 3 | **没有边框，没有卡片** | 用留白和亮度分层，不用线框。列表行之间最多一条 8% 透明度的发丝线 |
| 4 | **文字是主角** | 主文案用衬线、大字号、充足行距。它是产品护城河，排版不能将就 |
| 5 | **动效服务于仪式** | 每个动效都必须对应一个情绪目的（蓄力=期待，绽放=释放，收下=完结）。不做装饰性动画 |

---

## 2. 色彩 token

### 2.1 基础

| token | 值 | 用途 |
|---|---|---|
| `bg/void` | `#050506` | 全局背景 |
| `bg/surface` | `#0C0C0F` | Sheet、设置分组底 |
| `bg/elevated` | `#141418` | 浮层、输入框 |
| `line/hairline` | `rgba(255,255,255,0.08)` | 分隔线 |
| `line/strong` | `rgba(255,255,255,0.16)` | 输入框聚焦前 |

### 2.2 金色（品牌主色，三档）

| token | 值 | 用途 |
|---|---|---|
| `gold/core` | `#E6C27A` | 主按钮描边、当前状态、牌名 |
| `gold/bright` | `#F6E2AE` | 高光、文字强调、hover/pressed |
| `gold/deep` | `#9A7B3F` | 禁用、次要描边、进度环底 |

### 2.3 文字

| token | 值 | 对比度（对 `bg/void`） | 用途 |
|---|---|---|---|
| `text/primary` | `#F4F1EA` | ≈18:1 | 主文案、标题 |
| `text/secondary` | `rgba(244,241,234,0.62)` | ≈8:1 | 行动建议、说明 |
| `text/tertiary` | `rgba(244,241,234,0.38)` | ≈4.6:1 | **仅用于非必要信息**（版本号、法务小字） |
| `text/on-gold` | `#0A0A0C` | — | 金色填充按钮上的文字 |

### 2.4 语义

| token | 值 | 用途 |
|---|---|---|
| `accent/upright` | `#E6C27A`（暖金） | 向光面标识 |
| `accent/shadow` | `#8E9BB8`（冷灰蓝） | 阴影面标识 |
| `state/error` | `#D9705B` | 错误提示（低饱和，不用纯红） |
| `state/success` | `#7FB69A` | 购买成功 |

**Upright / Shadow 的区分必须三重编码**：色调（暖金 vs 冷灰蓝）+ 牌面几何形变 + 文字标签（`UPRIGHT` / `SHADOW`）。只靠颜色会在色弱用户和截图压缩后失效。

---

## 3. 字体与字号

### 3.1 字体

| 角色 | 字体 | 授权 |
|---|---|---|
| 衬线（品牌/文案） | **Cormorant Garamond**（Regular / Medium / Italic） | OFL 1.1 |
| 无衬线（UI） | **Inter**（Regular / Medium / SemiBold） | OFL 1.1 |

**必须随包保留 `OFL.txt`**，放在 `assets/fonts/`。不用任何"免费但仅个人使用"的字体。

### 3.2 字号阶梯（iOS pt）

| token | 字体 | 字号/行高 | 字距 | 用途 |
|---|---|---|---|---|
| `type/display` | 衬线 Regular | 44/48 | −0.4 | Onboarding 主句、卡牌名（大） |
| `type/title` | 衬线 Regular | 32/38 | −0.3 | 页面标题、卡牌名 |
| `type/reading` | 衬线 Regular | **26/36** | −0.2 | **主文案（产品主角）** |
| `type/cardName` | 衬线 Medium | 20/26 | **+1.2（全大写）** | 阅读页牌名（`STILLNESS`），与 `micro` 标签区分 |
| `type/action` | 衬线 Regular | 20/30 | −0.1 | 行动建议 |
| `type/ui` | 无衬线 Medium | 17/24 | 0 | 按钮、列表主文字 |
| `type/ui-small` | 无衬线 Regular | 15/20 | 0 | 列表次要文字 |
| `type/caption` | 无衬线 Regular | 13/18 | +0.1 | 说明、时间 |
| `type/micro` | 无衬线 Medium | 11/14 | **+1.2（全大写）** | 标签（`UPRIGHT`、`CURRENT`） |

**主文案 26/36 是刻意选的**：一屏能放 4–5 行，读完约 8 秒，符合"30 秒仪式"的节奏。不要为了塞更多内容缩小它。

### 3.3 动态字号

- 缩放上限 **1.4×**（`TextScaler` clamp）
- `type/reading` 与 `type/action` 参与缩放；`type/micro`、`type/caption` 不缩放
- 缩放后主文案超过 6 行时，行动建议折叠为"展开"（避免首屏过载）

---

## 4. 间距与安全区

| token | 值 | 用途 |
|---|---|---|
| `space/1` | 4 | 图标与文字 |
| `space/2` | 8 | 紧凑元素 |
| `space/3` | 12 | 列表行内 |
| `space/4` | 16 | 标准 |
| `space/5` | 24 | 组间 |
| `space/6` | 32 | 区块间 |
| `space/8` | 48 | 页面级 |
| `space/10` | 64 | 大留白 |

- **页面左右边距**：24pt（iPhone 标准宽度）
- **底部安全区**：内容距底 ≥ `safeAreaBottom + 24`
- **顶部**：不使用导航栏，标题距状态栏 ≥ 56
- **灵物视觉重心**：屏幕高度 42% 处（偏上，给底部文案留空间）

---

## 5. 图标与线条

- 全套自绘细线图标，**1.5pt 描边**，`gold/core` 或 `text/secondary`
- 尺寸：20（顶栏）/ 24（列表）/ 28（主操作）
- 需要的图标：设置、收藏架、分享、关闭、锁、勾、时钟、铃、还原、箭头右
- **不使用**：emoji、Material 图标默认集（风格不匹配）、带填充的实心图标

---

## 6. 组件规格

### 6.1 按钮

| 变体 | 样式 | 尺寸 | 用途 |
|---|---|---|---|
| **Primary** | 金色描边 1.5pt + `text/primary` 文字，透明底；按下时底色 `gold/core` 12% | 高 56，圆角 28（全胶囊） | `Keep it`、`Continue`、`Unlock` |
| **Secondary** | 无描边，`text/secondary` 文字 | 高 44 | `Not now`、`Skip` |
| **Text link** | `gold/core` 文字，无框 | 高 32 | `Restore purchases`、`See collection` |
| **Destructive** | `state/error` 文字，无框 | 高 44 | `Erase everything` |

**不使用实心金色大按钮**——实心金色会变成画面第二个光源，抢灵物的戏。

### 6.2 进度环（蓄力）

- 直径 96pt（位于灵物下方居中）或环绕灵物（真 3D 轨可选）
- 轨道：`gold/deep` 40% 透明；进度：`gold/bright`
- 描边 2pt，圆头
- **蓄力到 100% 时不"消失"**，而是向外扩散成点亮的光环（过渡到 igniting）

### 6.3 Bottom Sheet

- 圆角 28（顶部两角），背景 `bg/surface`，顶部拖拽指示条 36×4 `line/strong`
- 高度：内容自适应，最大 86% 屏高
- 遮罩：`rgba(0,0,0,0.6)` + 背景模糊 20pt
- 入场 480ms `ease/emphasized`；出场 280ms

### 6.4 列表行（设置）

- 高 56，左图标 20 + 文字 `type/ui` + 右侧值/开关
- 分组：圆角 16 的 `bg/surface` 容器，组间 `space/5`
- 分隔线：`line/hairline`，左缩进 56

### 6.5 锁态（收藏架未解锁）

- 灵物预览图整体压暗至 35% + 轻微模糊
- 右下角价格标签：`$2.99`，`type/caption`，`gold/core`
- **不使用**"🔒" emoji，用细线锁图标

### 6.6 Toast / 轻提示

- 底部居中，距底 120pt，`bg/elevated` 圆角 20，`type/ui-small`
- 显示 2.4s，自动消失，不阻塞操作
- 仅用于：`Saved to Photos`、`Today is already lit`、`Purchase restored`

### 6.7 输入框（灵物命名）

- 无边框，仅底部一条 `line/strong`；聚焦时变 `gold/core`
- 居中对齐，衬线 32pt（命名是仪式的一部分，不该像表单）
- 字数上限 16，超出时禁用输入而非截断提示

---

## 7. 牌面规格

### 7.1 尺寸与比例

- 比例 **2:3**
- 分享卡片中：780×1170 px（2160 宽画布）
- App 内阅读页：宽 200pt × 高 300pt
- 圆角：宽度的 6%
- 牌背：细金线几何图形（与灵物呼应的抽象符号），底色 `bg/surface`

### 7.2 牌面视觉语言（与《美术资产提示词手册》一致）

| 类别 | 视觉语言 | 例 |
|---|---|---|
| **State**（16） | 单一几何体 | Stillness：水平线下方一个静止圆点 |
| **Action**（12） | 方向性线条 | Reach：一条自下而上的斜线 |
| **Relation**（10） | 两个几何体的关系 | Mirror：两个相对称的半圆 |
| **Shift**（10） | 形变过渡 | Threshold：一条竖线，一个圆正在穿过它 |

### 7.3 Upright / Shadow 的牌面区分

| | Upright | Shadow |
|---|---|---|
| 色调 | 暖金线 | 冷灰蓝线 |
| 几何 | 完整、闭合 | **同一符号的"未完成/偏移"变体**（不是倒置） |
| 标签 | `UPRIGHT` | `SHADOW` |

**明确不做"倒置牌面"**——倒置是塔罗的占卜符号，会把产品拉回占卜类。

### 7.4 牌面资源规格

- 格式 WebP，**≤120KB/张**，48 张共 ≤6MB
- 分辨率 780×1170（2× 于最大显示尺寸）
- 纯黑底（便于加色混合），金线最细处 ≥3px（缩放后不消失）

---

## 8. 分享卡片版式（2160×3840）

设计基准 **720×1280 逻辑**，导出 ×3。所有坐标为逻辑值。

```
┌──────────────────────────────── 720 ────────────────────────────────┐
│                                                                     │ 0
│                          （顶部留白 100）                            │
│                                                                     │
│                    ┌───────────────────────┐                        │
│                    │                       │                        │ 174
│                    │      牌面 260×390      │                        │
│                    │                       │                        │
│                    └───────────────────────┘                        │ 564
│                                                                     │
│                        UPRIGHT   ← micro 11pt, +1.2, gold/core       │ 596
│                       Stillness  ← 衬线 36pt, text/primary           │ 620
│                        ───────   ← 金线 80×1, gold/core 60%          │ 678
│                                                                     │
│          Nothing is wrong. You are just early.                      │
│          Stop treating the quiet like a warning.                    │ 706
│                   ← 衬线 28pt/40pt，居中，最大宽 560，最多 5 行        │
│                                                                     │
│                                                                     │
│                        ──  ──  ──                                   │ 1090  细金线 48×1
│                        DEC 8, 2026   ← caption 13pt, text/tertiary   │ 1110
│                           A U R E A   ← micro 11pt, 字距 +6, gold    │ 1150
│                                                                     │
│                          （底部留白 90）                             │ 1280
└─────────────────────────────────────────────────────────────────────┘
```

| 元素 | 逻辑坐标 (x, y) | 尺寸 | 样式 |
|---|---|---|---|
| 背景 | 全幅 | — | 径向渐变：`#0B0B0E` 中心 → `#030304` 边缘；四角暗角 |
| 灵物快照 | 全幅，居中，垂直中心偏上 40% | — | 与背景加色混合，透明度 0.9 |
| 牌面 | 中心 x=360，顶 y=174 | 260×390 | 圆角 16，`gold/core` 1pt 描边 30% |
| 朝向标签 | 中心 y=596 | — | `type/micro` 全大写，`accent/upright` 或 `accent/shadow` |
| 牌名 | 中心 y=620 | — | 衬线 36pt，`text/primary` |
| 金线 | 中心 y=678 | 80×1 | `gold/core` 60% |
| 主文案 | 顶 y=706，左右各留 80 | 最大宽 560 | 衬线 28/40，居中，`text/primary`，最多 5 行 |
| 分隔线 | 中心 y=1090 | 48×1 | `gold/core` 40% |
| 日期 | 中心 y=1110 | — | `type/caption`，`text/tertiary` |
| 字标 | 中心 y=1150 | — | `AUREA`，`type/micro`，字距 +6，`gold/core` |

**安全区约束**：Instagram Story 会在顶部约 250px、底部约 350px（物理像素）叠加 UI。因此**所有文字必须落在 y ∈ [300, 3450] 物理像素内**（即逻辑 y ∈ [100, 1150]）。上表已满足。

**文案超长处理**：
- ≤5 行：正常排版
- 6 行：字号降至 26pt，行距 38
- >6 行（不应出现，校验脚本已限 25 词）：截断并加省略号——**这是内容缺陷，上报 `copy_overflow`**

**断行一致性**：分享卡片的断行必须与 App 内阅读页一致（同字体、同宽度比例）。实现上两边共用同一个 `LineBreaker`（基于 `TextPainter` 的分行结果），不要各写一套。

---

## 9. 动效 token

### 9.1 曲线

| token | cubic-bezier | 用途 |
|---|---|---|
| `ease/emphasized` | (0.2, 0.0, 0.0, 1.0) | 页面转场、Sheet 入场、点亮 |
| `ease/decelerate` | (0.05, 0.7, 0.1, 1.0) | 元素进入、牌浮现、文案浮现 |
| `ease/accelerate` | (0.3, 0.0, 0.8, 0.15) | 元素退出、牌飞走 |
| `ease/standard` | (0.2, 0.0, 0.0, 1.0) | 通用 |
| `ease/breath` | (0.45, 0.05, 0.55, 0.95) | 休眠呼吸（近似正弦） |

### 9.2 时长

| token | ms | 用途 |
|---|---|---|
| `dur/instant` | 80 | 按下反馈 |
| `dur/short` | 160 | 开关、勾选 |
| `dur/medium` | 280 | 局部变化 |
| `dur/long` | 480 | 页面转场、Sheet |
| `dur/xlong` | 720 | 文案单行浮现 |
| `dur/bloom` | 2400 | 绽放 |
| `dur/ritual` | **3000** | **蓄力（不可改）** |

### 9.3 关键动效规格

| 动效 | 规格 |
|---|---|
| 休眠呼吸 | 亮度 0.25↔0.35，周期 6s，`ease/breath`；粒子低速漂浮 |
| 蓄力 | 3s 线性；镜头 scale 1.00→1.06；粒子速度 ×1→×3；光晕半径 ×1→×1.4 |
| 点亮 | 400ms `ease/emphasized`；光从核心向外扩散；粒子短暂过曝后回落 |
| 绽放 | 2400ms，峰值 600ms；粒子外爆（速度 ×5）→ 缓慢回落；光晕外扩 1.4→1.8→1.5 |
| 牌浮现 | 900ms `ease/decelerate`；从灵物中心上浮 120pt，同时 scale 0.6→1.0，opacity 0→1 |
| 牌翻转 | 900ms `ease/standard`；绕 Y 轴 180°；中点换面（避免看到镜像文字） |
| 文案逐行 | 每行 700ms `ease/decelerate`，行间 400ms；每行上移 8pt + opacity 0→1 |
| 收下 | 700ms `ease/accelerate`；牌缩小到 0.2 并飞向右上收藏架图标，图标轻微脉冲 |
| 灵物切换 | 900ms；旧灵物淡出 300ms → 新灵物淡入 600ms |

---

## 10. Reduce Motion 降级表

| 动效 | 标准 | Reduce Motion |
|---|---|---|
| 休眠呼吸 | 亮度呼吸 | 静态亮度 0.3 |
| 蓄力 | 镜头推近 + 粒子加速 | 仅进度环，粒子不加速 |
| 绽放 | 粒子外爆 | 600ms 交叉淡入 |
| 牌翻转 | Y 轴翻转 | 交叉淡入 |
| 文案逐行 | 逐行浮现 | 整段 400ms 淡入 |
| 收下 | 飞行 | 淡出 |
| 页面转场 | 淡入 + 位移 | 纯淡入，无位移 |
| 陀螺仪视差 | 开启 | 关闭 |
| 分享卡片 | — | 不受影响（静态图） |

**触觉与音频在 Reduce Motion 下保留**——它们不是动效，是反馈。

---

## 11. 文案在界面中的排版规则

| 规则 | 说明 |
|---|---|
| 主文案居中 | 阅读页与分享卡片一律居中，不用左对齐 |
| 每行 ≤ 34 字符 | 手动控制断行，避免孤词（末行只剩一个词） |
| 不用引号 | 文案本身已是"被说中"的话，加引号会显得像引用别人 |
| 行动建议左对齐 | 3 条，用 `·` 细点作项目符号（不用数字编号——编号像待办清单，破坏仪式感） |
| 朝向标签全大写 | `UPRIGHT` / `SHADOW`，字距 +1.2 |
| 禁用词 | 界面任何位置不得出现 PRD §1 禁用词；`tools/check_banned_words.dart` 强制扫描 |

**界面固定文案清单（P0）**：

| 位置 | 文案 |
|---|---|
| 启动/钩子 | `Something is waiting for you.` |
| 生日 | `When were you born?` / `It shapes your object. Nothing else.` / `Stays on this device. Never uploaded.` / `Continue` / `Skip` |
| 生成 | `This is yours.` / `Name it.` / `Create my object` |
| 通知授权 | `Want a nudge at 8:00?` / `One reminder a day. That's all we send.` / `Yes, remind me` / `Not now` |
| 主场景 | `Press and hold` / `Hold to light it` / `Tap to read` / `Lit for today.` / `See collection` |
| 阅读 | `Keep it` / `Share this card` / `More` / `Less`（>6 行时行动建议折叠） / `UPRIGHT` / `SHADOW`（朝向标签） |
| 已完成 | `Today is already lit.` |
| 收藏架 | `Collection` / `CURRENT` / `Done` |
| 付费墙 | `Unlock · $2.99` / `Restore purchases` / `Purchase could not be completed.` / `Purchases are not available in this build.` |
| 分享 | `Save to Photos` / `Share…` / `Done` |
| 免责声明 | `Aurea is a tool for reflection. It does not predict the future and is not a substitute for professional advice.` |

---

## 12. 交付清单

| 项 | 交付物 | 负责 |
|---|---|---|
| 设计 token | `lib/core/tokens/*.dart`（与本文件数值一一对应） | 前端 |
| 字体 | `assets/fonts/` + `OFL.txt` ×2 | 前端 |
| 图标 | 10 个细线图标 SVG → 转为 `IconData`/字体 | 设计（可用图像模型辅助后手工清理矢量） |
| 牌面 | 48 张 WebP（提示词见《美术资产提示词手册》） | 产品 |
| 灵物主视觉 | 8 张静帧（收藏架预览 + 分享降级兜底） | 产品 |
| 分享卡片模板 | 代码实现（`ShareCardComposer`），本文件 §8 为规格 | 前端 |
| 黄金基准图 | 分享卡片 3 张基准 PNG（用于回归比对） | 前端 |

**不需要 Figma 交付**：本产品界面元素极少（按钮、Sheet、列表、进度环），token + 代码实现比设计稿更准确。设计评审直接看真机。

---

*本文件为视觉与动效的唯一数值来源。修改任何数值须同步更新代码 token 并跑一遍分享卡片黄金测试。*
