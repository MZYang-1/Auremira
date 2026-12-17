# Aurea 美术资产提示词手册 v0.1（已废弃）

> ⚠️ **请勿使用本版生成素材。** 本版的 48 张牌名清单与代码 `deck.json` 完全不一致、牌面比例写成 3:4（实际 2:3）、色值与 UI token 不符，直接照做会触发 R17/R18 阻断、素材全部作废。
> **请改用《Aurea-美术资产提示词手册-v0.2.md》**——已按代码实际资产清单对齐，并补齐灵物预览静帧、Shadow 变体和 Seedance 可直接复制提示词。
> 本文件仅作历史记录保留。

**日期**：2026-12-08
**用途**：你手工在 Seedance / 图像生成模型中生成素材时，直接复制粘贴用
**配套**：PRD §14.3 资产管线、§14.4 授权合规

---

## 0. 先说三件必须知道的事

**① 视频模型做不了牌面，但可以"抽帧"应急。**
牌面是 48 张静帧图。如果手上只有 Seedance（视频），可以用"生成 3 秒视频 → 抽中间一帧"的办法得到静帧，但分辨率和构图稳定性都不如图像模型，且 48 张要抽 48 次，效率低。
**建议**：配一个图像生成模型（Seedream 或同类）。这不是可选项，是必需项。

**② AI 视频的"无缝循环"要靠首尾帧，不是靠提示词。**
在提示词里写 "seamless loop" 基本没用。正确做法：**首帧和尾帧填同一张图**，让模型自己生成回到原点的运动。Seedance 支持首尾帧关键帧。

**③ 黑底是硬要求。**
所有灵物视频/图像都用**纯黑背景**，这样在 App 里才能用加色混合（screen / additive blending）与 UI 融合，也方便暗色界面无缝衔接。生成时如果背景不是纯黑，后期抠像成本会很高。

---

## 1. 通用约束（所有提示词都适用）

| 项 | 要求 |
|---|---|
| 画幅 | 竖屏 9:16 |
| 分辨率 | 视频 ≥ 1080×1920；图像 ≥ 2048×3640（牌面） |
| 背景 | 纯黑，无地面、无地平线、无地面反射 |
| 镜头 | 固定机位，无推拉、无摇移、无变焦 |
| 禁止内容 | 文字、字母、水印、logo、人物、手、动物、宗教符号 |
| 运动强度 | Seedance 设为 **Subtle（微妙）** 或自定义极缓慢 |
| 色彩 | 暖金（#E8C27A）为主，底色近黑（#0B0B0C） |

---

## 2. 灵物循环视频（M0 阶段只做 3 款）

### 2.1 通用模板

把 `[OBJECT]` 和 `[STATE]` 替换掉即可。

```
A single floating [OBJECT] suspended in pure black void, perfectly centered, 
[STATE]. The object rotates extremely slowly on its vertical axis while fine 
golden dust particles drift upward around it. Locked-off static camera, no zoom, 
no camera movement, no panning. Pure black background, no floor, no horizon, 
no ground reflection. Photoreal macro product cinematography, shallow depth of 
field, soft volumetric light, cinematic color grade, warm gold tones. 
No text, no watermark, no letters, no people, no hands. Vertical 9:16.
```

### 2.2 三种状态（替换 `[STATE]`）

**Dormant（休眠态）**
```
dim and unlit, only a faint ember-like glow deep inside the core, almost 
motionless, a very slow breathing pulse every four seconds, very few particles
```

**Lit（点亮态）**
```
warm inner glow radiating from the core, light spilling through the facets, 
gentle rim light on the edges, particles drifting upward steadily, calm and steady
```

**Bloom（绽放态，仅抽牌瞬间 2–3 秒）**
```
a sudden burst of light from the core, a bright flare expanding outward, 
particles scattering in all directions, peak brightness then settling back down
```

### 2.3 八款灵物（替换 `[OBJECT]`）

| # | 名称 | `[OBJECT]` 描述 |
|---|---|---|
| 01 | Ember | `a cluster of rough-cut amber crystals, irregular hexagonal prisms with sharp facets, warm translucent stone` |
| 02 | Tide | `a perfect sphere of dark liquid mercury with slow ripples moving across its surface, mirror-like reflections` |
| 03 | Orbit | `three concentric thin brass rings like an armillary sphere, each ring tilted at a different angle, with small glowing points of light traveling along them` |
| 04 | Prism | `a tall triangular glass prism of clear optical crystal, splitting a single beam of white light into a soft rainbow spectrum` |
| 05 | Bloom | `a geometric flower made of thin translucent petals arranged in perfect radial symmetry, slowly opening and closing` |
| 06 | Monolith | `a tall slab of polished black obsidian, perfectly smooth, with thin bright lines of light tracing its edges` |
| 07 | Lattice | `a cubic crystal lattice structure, a three-dimensional grid of thin glowing rods connected at small nodes, like a molecular model` |
| 08 | Halo | `a thin upright ring of bright light, with soft volumetric glow and dust motes suspended inside the ring` |

### 2.4 M0 最小集
**只做 3 款：Ember（01）、Tide（02）、Orbit（03）× 3 态 = 9 条视频。**
这三款材质差异最大（石质 / 液态 / 金属），最能验证视频方案的表现力上限。

### 2.5 无缝循环操作步骤
1. 先用图像模型生成该灵物的**主视觉静帧**（用 §4.1 的提示词）
2. 选一张最满意的作为基准图
3. Seedance 里**首帧和尾帧都填这张基准图**
4. `[STATE]` 按状态填写，运动强度设为 Subtle
5. 时长 5–6 秒
6. 用 ffmpeg 压缩（见 §7）

如果首尾仍有轻微跳变，用 §7.3 的交叉淡化命令做二次处理。

---

## 3. 牌面图像（48 张）

### 3.1 通用模板

```
Minimalist abstract symbol for a meditation card: [SYMBOL]. Thin gold line art 
on a deep black background, single continuous line weight, geometric, 
symmetrical, generous negative space, perfectly centered, flat vector 
illustration, no shading, no gradient mesh. Premium, calm, elegant. 
Warm gold (#E8C27A) on near-black (#0B0B0C). No text, no letters, no numbers, 
no border, no frame, no ornament, no background texture. Vertical 3:4.
```

### 3.2 四类牌组的视觉语言

| 类别 | 数量 | 视觉规则 |
|---|---|---|
| **State**（能量态） | 16 | **单一几何体 + 内部纹理**。只有一个主体，表达内在状态 |
| **Action**（行动） | 12 | **方向性线条**。含隐含箭头、轨迹或施力方向 |
| **Relation**（关系） | 10 | **两个几何体的关系**。距离、重叠、镜像、阻隔 |
| **Shift**（转折） | 10 | **形变或过渡**。断裂、相位、穿过、展开 |

**统一性检查**：48 张放进同一屏时，线宽、留白比例、视觉重心必须一致。这是牌组"像一副牌"的关键。如果生成结果线宽不一，用 Figma 统一描边粗细。

### 3.3 48 张牌面符号清单

**State（16）**

| # | 牌名 | `[SYMBOL]` |
|---|---|---|
| 01 | Stillness | `a single horizontal line with one small still dot resting beneath it` |
| 02 | Drift | `a slow undulating wave line with no beginning and no end` |
| 03 | Surge | `several upward arcs growing from thin to thick` |
| 04 | Hush | `a closed circle, completely empty inside` |
| 05 | Tension | `two arcs facing each other with a narrow gap between them` |
| 06 | Fog | `several overlapping concentric circles with soft fading edges` |
| 07 | Overflow | `a container outline with a line spilling over its edge` |
| 08 | Hollow | `an empty ring with a gap in its wall` |
| 09 | Weight | `a solid circle sunk low, with one short horizontal line above it` |
| 10 | Spark | `a single dot with eight short lines radiating outward` |
| 11 | Flicker | `a zigzag line alternating between bright and dim segments` |
| 12 | Gravity | `several dots falling downward with trailing lines` |
| 13 | Echo | `the same circle repeated three times, each one smaller` |
| 14 | Static | `dense short horizontal dashes, scattered but overall symmetrical` |
| 15 | Thaw | `a frozen angular line whose lower half softens into a curve` |
| 16 | Rest | `two parallel horizontal lines with empty space between them` |

**Action（12）**

| # | 牌名 | `[SYMBOL]` |
|---|---|---|
| 17 | Release | `an open arc letting go, with a small dot drifting away from it` |
| 18 | Reach | `a single line extending from lower left toward upper right, its end left open` |
| 19 | Wait | `an hourglass outline, perfectly symmetrical` |
| 20 | Build | `three squares stacked into ascending steps` |
| 21 | Cut | `a single diagonal line passing cleanly through a circle` |
| 22 | Mend | `two broken lines joined by a small ring` |
| 23 | Turn | `an arrow rotating ninety degrees` |
| 24 | Hold | `two arcs cradling a circle from below` |
| 25 | Speak | `a circle emitting three arcs outward` |
| 26 | Stop | `a line ending in a short perpendicular bar` |
| 27 | Begin | `a single dot with one short arc moving away from it` |
| 28 | Gather | `scattered dots converging toward a center point` |

**Relation（10）**

| # | 牌名 | `[SYMBOL]` |
|---|---|---|
| 29 | Mirror | `two identical shapes mirrored left and right with a vertical line between them` |
| 30 | Boundary | `a vertical line with one circle on each side` |
| 31 | Bridge | `an arc connecting two separate circles` |
| 32 | Tangle | `two lines intertwined in a loose knot` |
| 33 | Orbit | `a large circle with a small circle circling it` |
| 34 | Distance | `two circles with a dashed line between them` |
| 35 | Merge | `two circles partially overlapping` |
| 36 | Wall | `a thick vertical line blocking a circle on one side` |
| 37 | Give | `one circle passing a small dot to another circle` |
| 38 | Ghost | `a solid circle overlapping a dashed outline of the same circle` |

**Shift（10）**

| # | 牌名 | `[SYMBOL]` |
|---|---|---|
| 39 | Threshold | `a vertical line with a circle passing through it` |
| 40 | Eclipse | `two circles, one covering the other` |
| 41 | Return | `a spiral curving back to its starting point` |
| 42 | Season | `a circle divided into four quadrants, one quadrant filled` |
| 43 | Break | `a circle split into two halves with light in the gap` |
| 44 | Bloom | `a closed shape unfolding outward into petals` |
| 45 | Fade | `a line that goes from solid to dashed` |
| 46 | Shift | `two parallel lines offset from each other` |
| 47 | Crest | `a wave line at its highest point` |
| 48 | Ground | `a wavy line settling into a straight horizontal line` |

### 3.4 负面提示词（图像模型如有该字段）
```
text, letters, typography, watermark, logo, signature, border, frame, ornament, 
pattern, texture, gradient mesh, glow effect, drop shadow, 3d render, photo, 
realistic, human, face, hand, eye, animal, religious symbol, cross, mandala, 
multiple colors, busy composition, cluttered
```

---

## 4. 其他素材

### 4.1 灵物主视觉静帧（视频首尾帧基准图）

用 §2.3 的 `[OBJECT]` + Lit 状态描述，图像模型生成，竖屏 9:16，≥ 1440×2560。
每款生成 3–4 张，选最好的一张作为循环视频的首尾帧基准。

### 4.2 App 图标

```
App icon design, a minimal geometric crystal shape glowing softly, centered on a 
deep black background, flat vector with subtle inner gradient, generous margin, 
rounded square composition, premium and elegant, warm gold (#E8C27A) on 
near-black (#0B0B0C). No text, no letters, no symbols, no border. Square 1:1.
```

生成后用 Figma 裁成 1024×1024，去掉圆角（iOS 系统会自动加圆角）。

### 4.3 启动页 / 品牌主视觉

```
A single floating amber crystal glowing warmly in pure black void, fine golden 
dust particles drifting upward, soft volumetric light, cinematic, minimal, 
premium, calm. No text, no letters, no people. Vertical 9:16.
```

### 4.4 App Store 预览视频（3 段，每段 5 秒）

| 段 | 画面 | 叠加文字（后期用 Figma 加，不要让模型生成文字） |
|---|---|---|
| 1 | Ember 灵物从休眠到点亮 | "Thirty seconds. Once a day." |
| 2 | 卡牌翻转揭晓 | "One card. Something true." |
| 3 | 灵物收藏架，多款灵物并列 | "Collect what lights you up." |

预览视频建议直接用 App 真机录屏 + Figma 合成，比纯生成视频更真实可信。

---

## 5. 工具与资源清单（明确版）

### A. 生成工具
| # | 工具 | 用途 | 必需性 |
|---|---|---|---|
| 1 | **Seedance**（视频） | 灵物三态循环、氛围视频 | M0 必需 |
| 2 | **图像生成模型**（Seedream 或同类） | 48 张牌面、灵物基准图、图标 | **必需**，无替代 |
| 3 | 备用提示词变体 | 抽卡失败时替换 | 建议每款备 2–3 个 |

### B. 后处理工具（全部免费）
| # | 工具 | 用途 |
|---|---|---|
| 4 | **ffmpeg**（命令行） | 视频转码、压缩、抽帧、循环裁切（命令见 §7） |
| 5 | **ImageOptim** 或 pngquant | 图像无损压缩 |
| 6 | **Figma**（免费版） | 牌面线宽统一、App Store 截图合成、图标处理 |

### C. 开发工具
| # | 工具 | 用途 |
|---|---|---|
| 7 | Flutter SDK + **Xcode** | iOS 16+ 目标构建 |
| 8 | 3D 轨：Filament 插件 / **Unity Hub + Unity LTS** | 真 3D 小样 |
| 9 | Xcode Metal Shader Validation | 着色器调试 |
| 10 | 真机：**1 台 iPhone 12+**（性能基准）+ **1 台 iPhone X/11**（测降级） | 性能验证 |

### D. 字体（**最容易踩的坑，必须明确**）
| # | 用途 | 推荐 | 授权 |
|---|---|---|---|
| 11 | 英文衬线（文案/标题） | **Cormorant Garamond** 或 **Playfair Display** | OFL，可随 App 分发 |
| 12 | 英文无衬线（UI） | **Inter** | OFL |
| 13 | 中/日文（多语言阶段） | **Noto Sans / Noto Serif** | OFL |

**红线**：不要使用任何未确认商用授权的字体（尤其"免费但仅个人使用"的字体）。OFL 字体随 App 分发时**必须保留许可文件**（放在 App 包的 licenses 目录或关于页）。

### E. 音频
| # | 方案 | 说明 |
|---|---|---|
| 14 | **程序化合成**（代码生成） | 推荐，零版权风险 |
| 15 | 免版税音效库 | 必须确认商用授权并保留授权文件 |

### F. 合规与存证
| # | 项 | 说明 |
|---|---|---|
| 16 | 火山引擎版权存证 | 对所有入包生成素材做存证 |
| 17 | **素材台账**（CSV / 表格） | 每条素材记录：文件、提示词、生成时间、账户、授权凭证 |
| 18 | 生成标识豁免确认 | App 内素材加水印会破坏视觉，需向官方确认能否豁免 |

### G. 账号与上架
| # | 项 | 说明 |
|---|---|---|
| 19 | Apple Developer Program（**个人账号**，$99/年） | 已确认 |
| 20 | **税务：非美国居民填 W-8BEN**（不是 W-9） | Apple 会按税率预扣 |
| 21 | 收款银行账户 | **中国居民需注意境外收入的外汇与税务申报，建议咨询税务专业人士** |
| 22 | 身份证件验证 | 个人账号提审前需完成身份验证 |

### H. M0 人力（4 周）
| 角色 | 投入 | 职责 |
|---|---|---|
| Flutter 工程师 | **全职 1 人 × 4 周** | 真机调试、构建、性能测试、3D 轨接入 |
| AI（我） | 持续 | 写代码、写 shader、写提示词 |
| 你 | 约 30% 精力 | 手工生成素材、审美判断、决策 |
| 产品/设计（可选） | 1–2 天/周 | 分享卡片、App Store 截图设计 |

**M0 不需要**：3D 美术、后端工程师、测试、运营。

---

## 6. 素材台账模板

每生成一条素材就记一行，别等以后补：

| 文件名 | 类型 | 提示词（完整） | 模型/版本 | 生成时间 | 账户 | 授权凭证 | 存证状态 | 是否入包 |
|---|---|---|---|---|---|---|---|---|
| ember_lit_v3.mp4 | 灵物视频 | （粘贴完整提示词） | Seedance 2.x | 2026-12-10 | xxx | 商用授权编号 | 已存证 | 是 |

---

## 7. ffmpeg 参考命令

### 7.1 转码压缩（5 秒竖屏 → HEVC，目标 2–4MB）
```bash
ffmpeg -i in.mp4 -t 5 -vf "scale=1080:-2" -c:v libx265 -crf 26 -preset slow \
  -pix_fmt yuv420p -an -movflags +faststart out.mp4
```
`-an` 去掉音轨（App 内音效用程序化合成），`-movflags +faststart` 让 iOS 能边下边播。

### 7.2 抽首帧 / 尾帧（做基准图或检查循环接缝）
```bash
# 首帧
ffmpeg -i in.mp4 -frames:v 1 first.png

# 尾帧（取最后 0.1 秒内的帧）
ffmpeg -sseof -0.1 -i in.mp4 -frames:v 1 last.png
```

### 7.3 交叉淡化做无缝循环（首尾有轻微跳变时用）
```bash
ffmpeg -i in.mp4 -filter_complex \
  "[0]split[a][b];[a]trim=0:4.5,setpts=PTS-STARTPTS[main];\
   [b]trim=4.5:5,setpts=PTS-STARTPTS[tail];\
   [tail][main]xfade=transition=fade:duration=0.5:offset=4" \
  -c:v libx265 -crf 26 -preset slow -pix_fmt yuv420p -an out_loop.mp4
```
原理：把末尾 0.5 秒淡入到开头，实现首尾衔接。生成后用 `ffmpeg -stream_loop 3 -i out_loop.mp4 -f null -` 连续播放检查接缝。

### 7.4 从视频抽静帧（应急方案：只有视频模型时生成牌面）
```bash
ffmpeg -ss 1.5 -i card.mp4 -frames:v 1 -q:v 1 card_frame.png
```
取中间帧（`-ss 1.5`）比首帧稳定，因为模型开头的构图往往还没稳定。

---

## 8. 抽卡失败时的排查顺序

| 现象 | 调整 |
|---|---|
| 背景不是纯黑 | 在提示词开头加 `pure black void background`，结尾重复一次；负面加 `floor, ground, reflection, gradient background` |
| 出现文字/水印 | 负面加 `text, watermark, logo, letters, signature`；把主体描述提前到句首 |
| 镜头乱动 | 重复两遍 `locked-off static camera, absolutely no camera movement` |
| 运动太快 | Seedance 运动强度改 Subtle；提示词加 `extremely slow, almost imperceptible motion` |
| 灵物太小或偏位 | 加 `perfectly centered, occupying the middle third of the frame` |
| 材质不像 | 换更具体的材质词（`rough-cut amber crystal with sharp facets` 优于 `crystal`） |
| 风格不一致 | 全部素材复用同一段风格描述（§2.1 模板后半段不要改） |
| 循环跳变明显 | 首尾帧用同一张图；仍跳变则用 §7.3 交叉淡化 |

---

*本手册随素材生产持续更新。提示词如有效，请回填到本文件以便复用。*
