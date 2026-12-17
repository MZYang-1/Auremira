# Aurea 美术资产交付清单 & Seedance 提示词手册 v0.2

**日期**：2026-12-10
**取代**：v0.1（v0.1 的牌名清单、牌面比例、色值三处与实现冲突，请勿再使用）
**配套**：PRD §14.3 资产管线、《Aurea-前端详细设计.md》§7/§12、《Aurea-设计系统与动效规范.md》§7/§8
**用法**：把本文件整份发给美工/素材执行人。提示词块可整段复制。方括号 `[...]` 内的内容按表替换。

---

## 0. 开工前：v0.1 的四处错误（必须先看）

| # | v0.1 写法 | 实际规格（以代码为准） | 后果 |
|---|---|---|---|
| 1 | 牌名自造 48 个：Flicker / Gravity / Static / Thaw / Mend / Ghost… | `deck.json` 实际是另一套 48 个：Settle / Friction / Clarity / Ease / Glow / Ground / Ask / Forgive / Choose / Anchor / Tether / Room / Signal / Debt / Crossing / Unfold… | 文件名对不上 `cardId`，**R18 阻断**，素材全部作废 |
| 2 | 牌面比例 3:4，图像 ≥2048×3640 | **2:3，780×1170 px，WebP，≤120KB/张** | R17 阻断；App 内阅读页 200×300pt 也是 2:3 |
| 3 | 色值 `#E8C27A` / `#0B0B0C` | `gold/core #E6C27A`、`gold/bright #F6E2AE`、`accent/shadow #8E9BB8`、`bg/void #050506`、`bg/surface #0C0C0F` | 与 UI 拼接处出现两套金 |
| 4 | 未提 Upright / Shadow 两套图 | **必须两态**：同一符号的"完整闭合" vs "未完成/偏移"变体；**不是倒置、不是只换色** | 现在代码只加载一张图，Shadow 会跟 Upright 长得一样，三重编码塌成两重 |

**第 4 条的处理建议**：不要重新生成 48 张 Shadow（AI 很难保证"同一符号的未完成版"）。做法是——**48 张 Upright 用图像模型生成 → Figma 批量派生 48 张 Shadow**：① 把线条色从暖金换成冷灰蓝 `#8E9BB8`；② 在符号主体上擦除/断开 10–20% 的一段（断口放在非对称位置）。详见 §5.4。

---

## 1. 交付清单（按优先级）

| 优先级 | 资产 | 数量 | 规格 | 代码接入点 | 说明 |
|---|---|---|---|---|---|
| **P0-1** | 牌面 Upright | 48 张 | 2:3 / 780×1170 / WebP / ≤120KB | `assets/card_art/<id>.webp` | 文件名必须用 `deck.json` 的 `id`，见 §5.3 |
| **P0-2** | 牌面 Shadow | 48 张 | 同上 | 待工程加 orientation 选图（见 §8） | 建议 Figma 派生，见 §5.4 |
| **P0-3** | 灵物预览静帧 | 8 张 | 1:1 / 1024×1024 / WebP / ≤80KB | `assets/objects/<id>_preview.webp` | 收藏架 + onboarding 用；现在全是程序化几何 |
| **P0-4** | 字体入包 | 5 文件 | Cormorant Garamond R/M/Italic + Inter R/M/SemiBold + OFL.txt | `assets/fonts/` + `pubspec.yaml` | 工程侧任务，非美工；但**不做的话所有衬线文字都是系统字体**，分享卡片版式预检 R23 无法生效 |
| **P1-1** | 灵物循环视频（M0 最小集） | 3 款 × 3 态 = 9 条 | 9:16 / ≥1080×1920 / HEVC / 5–6s / 2–4MB | `assets/video/<id>_<state>.mp4` | Ember / Tide / Orbit，材质差异最大 |
| **P1-2** | App 图标 | 1 张 | 1024×1024 PNG，无圆角 | Xcode AssetCatalog | 见 §6.1 |
| **P2-1** | 灵物循环视频（全量） | 8 款 × 3 态 = 24 条 | 同上 | 同上 | M0 后补 |
| **P2-2** | 品牌主视觉静帧 | 1 张 | 9:16 / ≥1440×2560 | 启动页 / 官网 | 见 §6.2 |
| **P2-3** | App Store 预览视频 | 3 段 × 5s | 9:16 | App Store Connect | 建议真机录屏 + Figma 合成，见 §6.3 |
| **P2-4** | 细线图标 | 10 个 | 20/24/28pt，1.5pt 描边，SVG | 代码内绘制 or 资产 | **v0.1 完全漏了**：设置、收藏架、分享、关闭、锁、勾、时钟、铃、还原、箭头右 |

**现在的实际状态**：`assets/` 下只有 5 个 JSON（`deck.json` / `copy_en.json` / `objects.json` / `notifications_en.json` / `legal_en.json`），**图片、视频、字体一个都没有**。App 里所有视觉都是程序化几何兜底——版式能看，但不是产品该有的样子。

---

## 2. 通用约束（所有 Seedance 提示词都适用）

| 项 | 要求 |
|---|---|
| 画幅 | 灵物视频 9:16；灵物预览静帧 1:1；牌面 2:3 |
| 背景 | **纯黑 `#050506`**，无地面、无地平线、无反射、无渐变背景 |
| 镜头 | 锁定机位，无推拉、无摇移、无变焦 |
| 禁止内容 | 文字、字母、数字、水印、logo、人物、手、动物、宗教符号 |
| 运动强度 | Seedance 选 **Subtle（微妙）**；提示词里再写一遍 `extremely slow, almost imperceptible motion` |
| 色彩 | 暖金 `#E6C27A` 为唯一光源色；冷灰蓝 `#8E9BB8` 只用于 Shadow 态 |
| 时长 | 视频 5–6 秒；静帧生成 1 张即止 |

**关于"无缝循环"**：在提示词里写 `seamless loop` 基本没用。正确做法是 **Seedance 首帧和尾帧填同一张图**（首帧/尾帧关键帧功能），让模型自己生成回到原点的运动。

**关于牌面用 Seedance**：Seedance 是视频模型，做静帧要"生成 3 秒 → 抽中间一帧"，稳定性和分辨率都不如图像模型。**推荐图像模型（Seedream 或同类）出牌面**；本节仍给出 Seedance 抽帧提示词，供只有视频模型时使用。

---

## 3. 灵物循环视频（Seedance 主战场）

### 3.1 通用模板

把 `[OBJECT]` 和 `[STATE]` 替换掉即可：

```
A single floating [OBJECT] suspended in pure black void #050506, perfectly
centered, occupying the middle third of the frame, [STATE]. The object rotates
extremely slowly on its vertical axis while fine golden dust particles drift
upward around it. Locked-off static camera, absolutely no camera movement, no
zoom, no panning, no tilt. Pure black background, no floor, no horizon, no
ground reflection, no gradient. Photoreal macro product cinematography, shallow
depth of field, soft volumetric light, cinematic color grade, warm gold #E6C27A
tones, extremely slow almost imperceptible motion. No text, no watermark, no
letters, no logo, no people, no hands. Vertical 9:16.
```

### 3.2 三态（替换 `[STATE]`）

**Dormant（休眠态）** — 主场景默认态
```
dim and unlit, only a faint ember-like glow deep inside the core, almost
motionless, a very slow breathing pulse every four seconds, very few particles
```

**Lit（点亮态）** — 蓄力完成 / 阅读页背景
```
warm inner glow radiating from the core, light spilling through the facets,
gentle rim light on the edges, particles drifting upward steadily, calm and
steady
```

**Bloom（绽放态）** — 抽牌瞬间 2–3 秒，非循环
```
a sudden burst of light from the core, a bright flare expanding outward,
particles scattering in all directions, peak brightness then settling back down
```

### 3.3 八款灵物（替换 `[OBJECT]`）

| # | id | 名称 | `[OBJECT]` |
|---|---|---|---|
| 01 | `ember` | Ember | `a cluster of rough-cut amber crystals, irregular hexagonal prisms with sharp facets, warm translucent stone` |
| 02 | `tide` | Tide | `a perfect sphere of dark liquid mercury with slow ripples moving across its surface, mirror-like reflections` |
| 03 | `orbit` | Orbit | `three concentric thin brass rings like an armillary sphere, each ring tilted at a different angle, with small glowing points of light traveling along them` |
| 04 | `prism` | Prism | `a tall triangular glass prism of clear optical crystal, splitting a single beam of white light into a soft spectrum` |
| 05 | `bloom` | Bloom | `a geometric flower made of thin translucent petals arranged in perfect radial symmetry, slowly opening and closing` |
| 06 | `monolith` | Monolith | `a tall slab of polished black obsidian, perfectly smooth, with thin bright lines of light tracing its edges` |
| 07 | `lattice` | Lattice | `a cubic crystal lattice structure, a three-dimensional grid of thin glowing rods connected at small nodes, like a molecular model` |
| 08 | `halo` | Halo | `a thin upright ring of bright light, with soft volumetric glow and dust motes suspended inside the ring` |

### 3.4 M0 最小集：9 条可直接复制的提示词

> 每条 = 通用模板 + 对应 `[OBJECT]` + 对应 `[STATE]`。下面是**拼好的完整版**，直接复制即可。

**① ember_dormant.mp4**
```
A single floating cluster of rough-cut amber crystals, irregular hexagonal
prisms with sharp facets, warm translucent stone, suspended in pure black void
#050506, perfectly centered, occupying the middle third of the frame, dim and
unlit, only a faint ember-like glow deep inside the core, almost motionless, a
very slow breathing pulse every four seconds, very few particles. The object
rotates extremely slowly on its vertical axis while fine golden dust particles
drift upward around it. Locked-off static camera, absolutely no camera movement,
no zoom, no panning, no tilt. Pure black background, no floor, no horizon, no
ground reflection, no gradient. Photoreal macro product cinematography, shallow
depth of field, soft volumetric light, cinematic color grade, warm gold #E6C27A
tones, extremely slow almost imperceptible motion. No text, no watermark, no
letters, no logo, no people, no hands. Vertical 9:16.
```

**② ember_lit.mp4**
（同上，把 `dim and unlit, only a faint ember-like glow deep inside the core, almost motionless, a very slow breathing pulse every four seconds, very few particles` 替换为：）
```
warm inner glow radiating from the core, light spilling through the facets,
gentle rim light on the edges, particles drifting upward steadily, calm and steady
```

**③ ember_bloom.mp4**
（同上，状态段替换为：）
```
a sudden burst of light from the core, a bright flare expanding outward,
particles scattering in all directions, peak brightness then settling back down
```

**④⑤⑥ tide_dormant / tide_lit / tide_bloom.mp4**
```
A single floating perfect sphere of dark liquid mercury with slow ripples
moving across its surface, mirror-like reflections, suspended in pure black void
#050506, perfectly centered, occupying the middle third of the frame, [STATE].
The object rotates extremely slowly on its vertical axis while fine golden dust
particles drift upward around it. Locked-off static camera, absolutely no camera
movement, no zoom, no panning, no tilt. Pure black background, no floor, no
horizon, no ground reflection, no gradient. Photoreal macro product
cinematography, shallow depth of field, soft volumetric light, cinematic color
grade, warm gold #E6C27A tones, extremely slow almost imperceptible motion. No
text, no watermark, no letters, no logo, no people, no hands. Vertical 9:16.
```
`[STATE]` 分别填 §3.2 的 Dormant / Lit / Bloom 三段。

**⑦⑧⑨ orbit_dormant / orbit_lit / orbit_bloom.mp4**
```
A single floating three concentric thin brass rings like an armillary sphere,
each ring tilted at a different angle, with small glowing points of light
traveling along them, suspended in pure black void #050506, perfectly centered,
occupying the middle third of the frame, [STATE]. The object rotates extremely
slowly on its vertical axis while fine golden dust particles drift upward around
it. Locked-off static camera, absolutely no camera movement, no zoom, no panning,
no tilt. Pure black background, no floor, no horizon, no ground reflection, no
gradient. Photoreal macro product cinematography, shallow depth of field, soft
volumetric light, cinematic color grade, warm gold #E6C27A tones, extremely slow
almost imperceptible motion. No text, no watermark, no letters, no logo, no
people, no hands. Vertical 9:16.
```
`[STATE]` 分别填 §3.2 的三段。

### 3.5 无缝循环操作步骤

1. 先用图像模型生成该灵物的**主视觉静帧**（§4.1 提示词），选最满意的一张作为基准图
2. Seedance 里**首帧和尾帧都填这张基准图**
3. `[STATE]` 按状态填，运动强度 Subtle，时长 5–6 秒
4. 用 ffmpeg 压缩（§7.1）；Bloom 态不做循环，3 秒即可
5. 首尾仍有跳变 → §7.3 交叉淡化

---

## 4. 灵物预览静帧（8 张，P0）

收藏架和 onboarding 用的是**正方形静帧**，不是视频。现在代码是 5 种程序化几何变体，8 个灵物靠 hash 区分细节——用户看到的是抽象线稿，不是灵物本体。

### 4.1 通用模板（1:1，替换 `[OBJECT]`）

```
A single floating [OBJECT] suspended in pure black void #050506, perfectly
centered, fully contained inside the frame, warm inner glow radiating from the
core, light spilling through the facets, gentle rim light on the edges. Fine
golden dust particles drifting upward. Locked-off camera. Pure black background,
no floor, no horizon, no reflection, no gradient. Photoreal macro product
photography, soft volumetric light, cinematic color grade, warm gold #E6C27A
tones. No text, no watermark, no letters, no logo, no people, no hands.
Square 1:1.
```

`[OBJECT]` 用 §3.3 表格里对应行的描述。8 张分别命名：
`ember_preview.webp` / `tide_preview.webp` / `orbit_preview.webp` / `prism_preview.webp` /
`bloom_preview.webp` / `monolith_preview.webp` / `lattice_preview.webp` / `halo_preview.webp`

### 4.2 验收要点

- 缩到 **160×160 pt** 还能认出是哪款灵物（收藏架卡片尺寸）——主体占画面 60–70%，不要小
- 纯黑底，加色混合到 `bg/void #050506` 上不能出现灰边
- 未解锁态会被代码压暗至 35% + 模糊，所以**亮态原图不要太暗**，否则收藏架下半排看不见

---

## 5. 牌面图像（48 × 2 态，P0）

### 5.1 通用模板

```
Minimalist abstract symbol for a meditation card: [SYMBOL]. Thin gold #E6C27A
line art on a deep near-black #0C0C0F background, single continuous line weight,
geometric, symmetrical, generous negative space, perfectly centered, flat
vector illustration, no shading, no gradient mesh. Premium, calm, elegant,
restrained. No text, no letters, no numbers, no border, no frame, no ornament,
no background texture. Vertical 2:3.
```

### 5.2 四类视觉语言

| 类别 | 数量 | 视觉规则 |
|---|---|---|
| **State** | 16 | 单一几何体 + 内部纹理。只有一个主体，表达内在状态 |
| **Action** | 12 | 方向性线条。含隐含箭头、轨迹或施力方向 |
| **Relation** | 10 | 两个几何体的关系。距离、重叠、镜像、阻隔 |
| **Shift** | 10 | 形变或过渡。断裂、相位、穿过、展开 |

**统一性检查**：48 张放进同一屏时，线宽、留白比例、视觉重心必须一致——这是牌组"像一副牌"的关键。生成结果线宽不一时，用 Figma 统一描边粗细。R17 要求金线最细处 **≥3px**（缩放后不消失）。

### 5.3 48 张牌面符号清单（**以 `deck.json` 为准，已对齐 id 与文件名**）

**State（16）**

| # | id / 文件名 | 名称 | `[SYMBOL]` |
|---|---|---|---|
| 01 | `stillness` | Stillness | `a single horizontal line with one small still dot resting beneath it` |
| 02 | `drift` | Drift | `a slow undulating wave line with no beginning and no end` |
| 03 | `surge` | Surge | `several upward arcs growing from thin to thick` |
| 04 | `settle` | Settle | `a descending line coming to rest on a horizontal baseline, the lower half still` |
| 05 | `hush` | Hush | `a closed circle, completely empty inside` |
| 06 | `friction` | Friction | `two short parallel lines rubbing past each other with a narrow gap, slight tremor at the contact point` |
| 07 | `clarity` | Clarity | `a single clean circle with a thin line passing exactly through its center` |
| 08 | `weight` | Weight | `a solid circle sunk low, with one short horizontal line above it` |
| 09 | `spark` | Spark | `a single dot with eight short lines radiating outward` |
| 10 | `fog` | Fog | `several overlapping concentric circles with soft fading edges` |
| 11 | `overflow` | Overflow | `a container outline with a line spilling over its edge` |
| 12 | `ease` | Ease | `a curve that starts tight and gradually opens into a straight line` |
| 13 | `tension` | Tension | `two arcs facing each other with a narrow gap between them` |
| 14 | `glow` | Glow | `a small circle with three short rays, brightest at the center` |
| 15 | `hollow` | Hollow | `an empty ring with a gap in its wall` |
| 16 | `ground` | Ground | `a wavy line settling into a straight horizontal line` |

**Action（12）**

| # | id / 文件名 | 名称 | `[SYMBOL]` |
|---|---|---|---|
| 17 | `release` | Release | `an open arc letting go, with a small dot drifting away from it` |
| 18 | `reach` | Reach | `a single line extending from lower left toward upper right, its end left open` |
| 19 | `wait` | Wait | `an hourglass outline, perfectly symmetrical` |
| 20 | `hold` | Hold | `two arcs cradling a circle from below` |
| 21 | `speak` | Speak | `a circle emitting three arcs outward` |
| 22 | `rest` | Rest | `a line that curves down and flattens, with no motion marks` |
| 23 | `cut` | Cut | `a single diagonal line passing cleanly through a circle` |
| 24 | `build` | Build | `three squares stacked into ascending steps` |
| 25 | `ask` | Ask | `a small open arc with one short line rising from it, like a question left open` |
| 26 | `forgive` | Forgive | `two lines that were broken now touching at one end, the gap closing` |
| 27 | `choose` | Choose | `one line splitting into two diverging paths from a single point` |
| 28 | `begin` | Begin | `a single dot with one short arc moving away from it` |

**Relation（10）**

| # | id / 文件名 | 名称 | `[SYMBOL]` |
|---|---|---|---|
| 29 | `mirror` | Mirror | `two identical shapes mirrored left and right with a vertical line between them` |
| 30 | `boundary` | Boundary | `a vertical line with one circle on each side` |
| 31 | `bridge` | Bridge | `an arc connecting two separate circles` |
| 32 | `distance` | Distance | `two circles with a dashed line between them` |
| 33 | `anchor` | Anchor | `a circle with a short line descending from it to a small fixed point below` |
| 34 | `echo` | Echo | `the same circle repeated three times, each one smaller` |
| 35 | `tether` | Tether | `two circles connected by a single taut line` |
| 36 | `room` | Room | `a large enclosing circle with one small circle inside, generous empty space` |
| 37 | `signal` | Signal | `a small circle sending three short straight lines outward to a larger empty circle` |
| 38 | `debt` | Debt | `two circles of unequal size, one slightly lower, connected by a thin line` |

**Shift（10）**

| # | id / 文件名 | 名称 | `[SYMBOL]` |
|---|---|---|---|
| 39 | `threshold` | Threshold | `a vertical line with a circle passing through it` |
| 40 | `eclipse` | Eclipse | `two circles, one covering the other` |
| 41 | `return` | Return | `a spiral curving back to its starting point` |
| 42 | `turn` | Turn | `a line bent at a ninety degree angle with a rounded corner` |
| 43 | `crossing` | Crossing | `two lines crossing at a single point, each continuing beyond` |
| 44 | `fade` | Fade | `a line that goes from solid to dashed` |
| 45 | `unfold` | Unfold | `a closed compact shape unfolding outward into several flat petals` |
| 46 | `break` | Break | `a circle split into two halves with light in the gap` |
| 47 | `mend` | Mend | `two broken lines joined by a small ring` |
| 48 | `season` | Season | `a circle divided into four quadrants, one quadrant filled` |

### 5.4 Shadow 变体（48 张，推荐 Figma 派生）

**规则**：同一符号的"未完成 / 偏移"版本。三重编码 = 色调 + 几何 + 文字标签，三者缺一不可。
**严禁**：倒置牌面（塔罗符号，会把产品拉回占卜类）、只换颜色不改几何。

**Figma 批量操作（推荐）**：
1. 复制 Upright 图层，命名 `<id>_shadow`
2. 描边色 `#E6C27A` → `#8E9BB8`（冷灰蓝）
3. 用白色矩形遮罩擦断主体线条的一小段（断口占周长 10–20%，**放在非对称位置**，如右下或左上）
4. 对 Shift 类再额外偏移 15% 宽度，强化"未完成"感
5. 导出 780×1170 WebP，≤120KB

**若必须用 Seedance 重生成**（仅在 Figma 派生效果不理想时）：

```
Minimalist abstract symbol for a meditation card: [SYMBOL], deliberately
incomplete and slightly offset, one segment of the main line broken and left
unfinished at an asymmetric position, not inverted, not rotated. Thin cool
grey-blue #8E9BB8 line art on a deep near-black #0C0C0F background, single
continuous line weight, geometric, symmetrical overall composition, generous
negative space, perfectly centered, flat vector illustration, no shading, no
gradient mesh. No text, no letters, no numbers, no border, no frame, no
ornament, no texture. Vertical 2:3.
```

`[SYMBOL]` 仍用 §5.3 表格里对应行的描述。

### 5.5 负面提示词（图像模型如有该字段）

```
text, letters, typography, watermark, logo, signature, border, frame, ornament,
pattern, texture, gradient mesh, glow effect, drop shadow, 3d render, photo,
realistic, human, face, hand, eye, animal, religious symbol, cross, mandala,
multiple colors, busy composition, cluttered
```

---

## 6. 其他素材

### 6.1 App 图标（P1）

```
App icon design, a minimal geometric crystal shape glowing softly, centered on
a deep black #050506 background, flat vector with subtle inner gradient, warm
gold #E6C27A, generous margin, rounded square composition, premium and elegant.
No text, no letters, no symbols, no border. Square 1:1.
```
生成后裁成 1024×1024，**去掉圆角**（iOS 系统自动加）。

### 6.2 品牌主视觉静帧（P2）

```
A single floating amber crystal glowing warmly in pure black void #050506, fine
golden dust particles drifting upward, soft volumetric light, cinematic,
minimal, premium, calm, warm gold #E6C27A. No text, no letters, no people.
Vertical 9:16.
```

### 6.3 App Store 预览视频（P2，3 段 × 5s）

| 段 | 画面 | 叠加文字（后期 Figma 加，别让模型生成文字） |
|---|---|---|
| 1 | Ember 灵物从休眠到点亮 | `Thirty seconds. Once a day.` |
| 2 | 卡牌翻转揭晓 | `One card. Something true.` |
| 3 | 灵物收藏架，多款灵物并列 | `Collect what lights you up.` |

**建议直接用 App 真机录屏 + Figma 合成**，比纯生成视频更真实可信。

### 6.4 细线图标（P2，v0.1 漏项）

10 个：设置 / 收藏架 / 分享 / 关闭 / 锁 / 勾 / 时钟 / 铃 / 还原 / 箭头右。
规格：1.5pt 描边，`gold/core #E6C27A` 或 `text/secondary`；尺寸 20 / 24 / 28pt。
**不用** emoji、Material 默认图标、实心填充图标。

---

## 7. 工具与验收

### 7.1 ffmpeg：转码压缩（5s 竖屏 → HEVC，2–4MB）

```bash
ffmpeg -i in.mp4 -t 5 -vf "scale=1080:-2" -c:v libx265 -crf 26 -preset slow \
  -pix_fmt yuv420p -an -movflags +faststart out.mp4
```
`-an` 去音轨（App 内音效用程序化合成），`-movflags +faststart` 让 iOS 边下边播。

### 7.2 抽首帧 / 尾帧

```bash
ffmpeg -i in.mp4 -frames:v 1 first.png
ffmpeg -sseof -0.1 -i in.mp4 -frames:v 1 last.png
```

### 7.3 交叉淡化做无缝循环

```bash
ffmpeg -i in.mp4 -filter_complex \
  "[0]split[a][b];[a]trim=0:4.5,setpts=PTS-STARTPTS[main];\
   [b]trim=4.5:5,setpts=PTS-STARTPTS[tail];\
   [tail][main]xfade=transition=fade:duration=0.5:offset=4" \
  -c:v libx265 -crf 26 -preset slow -pix_fmt yuv420p -an out_loop.mp4
```
用 `ffmpeg -stream_loop 3 -i out_loop.mp4 -f null -` 连播检查接缝。

### 7.4 从视频抽静帧（仅牌面应急）

```bash
ffmpeg -ss 1.5 -i card.mp4 -frames:v 1 -q:v 1 card_frame.png
```
取中间帧比首帧稳定（模型开头构图常未稳定）。

### 7.5 验收命令（工程侧执行）

```bash
dart run tools/check_content.dart   # R17/R18：文件名、格式、尺寸、大小
flutter test test/tools/share_card_precheck_test.dart  # R23：字体入包后生效
```

### 7.6 素材台账（每生成一条记一行）

| 文件名 | 类型 | 提示词（完整） | 模型/版本 | 生成时间 | 账户 | 授权凭证 | 存证状态 | 是否入包 |
|---|---|---|---|---|---|---|---|---|
| ember_lit_v3.mp4 | 灵物视频 | （粘贴完整提示词） | Seedance | 2026-12-10 | — | 商用授权编号 | 已存证 | 是 |

### 7.7 抽卡失败排查

| 现象 | 调整 |
|---|---|
| 背景不是纯黑 | 提示词开头加 `pure black void background #050506`，结尾重复；负面加 `floor, ground, reflection, gradient background` |
| 出现文字/水印 | 负面加 `text, watermark, logo, letters, signature`；主体描述提前到句首 |
| 镜头乱动 | 重复两遍 `locked-off static camera, absolutely no camera movement` |
| 运动太快 | Seedance 运动强度改 Subtle；加 `extremely slow, almost imperceptible motion` |
| 灵物太小/偏位 | 加 `perfectly centered, occupying the middle third of the frame` |
| 材质不像 | 换更具体的材质词（`rough-cut amber crystal with sharp facets` 优于 `crystal`） |
| 风格不一致 | 全部素材复用 §3.1 / §5.1 模板的后半段，不要改 |
| 循环跳变 | 首尾帧用同一张图；仍跳变则用 §7.3 |

---

## 8. 工程侧待办（**不是美工的活，但决定素材能否生效**）

| # | 待办 | 现状 | 影响 |
|---|---|---|---|
| 1 | `pubspec.yaml` 声明 `assets/objects/`、`assets/video/`、`assets/fonts/` | 只声明了 `content/` 和 `card_art/` | 灵物预览和视频**生成了也不会打包进 App** |
| 2 | `CardFace` 按 orientation 选 Upright / Shadow 图 | 只读 `card.artPath` 一张 | Shadow 图交付后会显示成同一张，丢掉几何差异 |
| 3 | `ShareCardComposer` 接入牌面 WebP | 目前用 `paintCardArt` 程序化绘制 | 分享出去的牌面 ≠ App 内牌面 |
| 4 | 字体入包 + `OFL.txt` | `pubspec.yaml` 里字体段是注释占位的假字体 | 衬线全是系统字体；R23 预检跳过 |
| 5 | 灵物视频轨（`FakeObjectStage` → 真实视频） | 全是程序化动画 | P1 视频交付后需要接 `stage` 契约 |
| 6 | 272 条 PLACEHOLDER 文案清零 | `copy_en.json` 里 272 条待撰写 | R24 发版前必须清零（文案任务，非美工） |

**给美工的说明**：上面 6 条你不用管，但请按 §1 的命名和规格交付——命名错了工程侧接不上，会返工。

---

## 9. 建议的生产顺序

1. **先做 1 张牌面 + 1 张灵物预览**（`stillness.webp` + `ember_preview.webp`），工程侧接入后真机看效果，确认线宽/亮度/黑底没问题，再批量做剩下的——避免 48 张全部返工。
2. **再做 Ember 三态视频**（9 条里的 3 条），验证循环接缝和真机性能。
3. 上述通过后：**Figma 批量派生 48 张 Shadow**（比逐个生成快且稳）。
4. 最后补字体、图标、App 图标等。

---

*本手册随素材生产持续更新。有效提示词请回填，失效的标注原因。*
