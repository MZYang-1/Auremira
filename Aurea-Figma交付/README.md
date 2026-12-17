# Aurea — 48 张 Shadow 牌面（Figma 交付）

生成日期：2026-12-11　　派生依据：《Aurea-美术资产提示词手册-v0.2》§5.4

## 先说清楚：为什么不是 `.fig` 文件

Figma 的 `.fig` 是**专有二进制格式**，没有开放的写入 API，任何第三方代码都无法生成真正的 `.fig`。
能落地的、Figma 原生支持的形式是 **SVG**（矢量画板）和 **PNG**（位图）。本交付两种都给了：

| 文件 | 用途 | 说明 |
|---|---|---|
| `Aurea-Shadow-48.svg` | **导入 Figma 看全貌 / 继续编辑** | 自包含：48 个带名称的画板（6 列 × 8 行），每张 Shadow 图以 base64 内嵌，无需外部图片。5.0MB |
| `Shadow-PNG/*.png` | 单张导出 / 替换 / 二次加工 | 48 张 780×1170 无损 PNG，文件名 `牌id_shadow.png` |

## 怎么在 Figma 里打开

1. Figma → `File` → `Import...` → 选 `Aurea-Shadow-48.svg`
2. 会得到 48 个画板，画板名形如 `shadow_stillness`，每格下方有 `牌名 · 类别 · SHADOW` 标签
3. 每个画板内是一张**位图图层**（源素材本来就是 AI 生成的位图，不是矢量，Figma 里也无法变成真矢量路径）
4. 若要单独改某张：用 `Shadow-PNG/` 里对应文件替换，或直接用 `Place image`

## Shadow 是怎么派生的（手册 §5.4 三原则）

以 48 张 Upright 位图为源，逐张程序化派生：

1. **色调**：暖金 `#E6C27A` → 冷灰蓝 `#8E9BB8`，按原图亮度等比映射，保留渐变质感
2. **擦断**：在符号主体上擦断约 13% 宽度的一段，断口放在非对称位置（62% 处）；
   自动识别"最长连续线段"，只断一处（避免圆弧类上下各断），只擦符号像素、保留背景噪点
3. **偏移**：Shift 类额外整体水平偏移 15% 符号宽度，强化"未完成"感

质量保证：48 张全部通过程序化校验——无暖金残留、符号完整、WebP ≤120KB。

## 还要做什么（不在本次交付范围）

- **App 接入**：`CardFace` 目前只读 `card.artPath` 一张图（Upright）。要显示 Shadow，
  需工程加按 `orientation` 选图逻辑：`upright → assets/card_art/{id}.webp`，
  `shadow → assets/card_art/shadow/{id}_shadow.webp`。WebP 版已放在 App 资源树对应位置
  （`aurea/assets/card_art/shadow/`，共 540KB），PNG 版特意没放进 App 树，避免 3.9MB 无用打包。
- **真机目视**：确认断口位置、冷灰蓝亮度在真机屏幕上符合预期；个别实心符号（如箭头类）断口较弱，
  如需更强对比可在 Figma 里手动加宽断口。
- **重生成**：源文件在 `aurea/tools/derive_shadow_art.py`（派生）与
  `aurea/tools/build_figma_shadow_svg.py`（打包 SVG）。改参数后重跑即可。
