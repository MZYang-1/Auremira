# Auremira · App Store 审核信息清单 v1

**日期**：2026-12-17
**用途**：在 App Store Connect 逐项照抄填写版本 1.0 的审核信息（App 信息 / 版本信息 / 审核信息 / App 隐私 / 年龄分级 / 出口合规）。
**数据来源**：`aurea/tools/asc_metadata.json`（机器可读单一事实来源）、`aurea/tools/check_asc_metadata.py`（自检）。
**配套站点**：已发布到 GitHub Pages（`gh-pages` 分支）；Marketing `https://mzyang-1.github.io/Auremira/`、Privacy `https://mzyang-1.github.io/Auremira/privacy.html`、Support `https://mzyang-1.github.io/Auremira/support.html`。**需先在 GitHub 仓库 Settings → Pages → Source 选 `gh-pages` / root 启用一次，启用前链接为 404。**
**口径**：所有对外文案已过 `aurea/tools/wordlists/` 全部禁用词（词边界匹配）与 ASC 字段长度上限校验。

---

## 1. 本轮顺手补掉的工程侧合规缺口

| 项 | 状态 | 说明 |
|---|---|---|
| `ios/Runner/PrivacyInfo.xcprivacy` | ✅ 新增 | 原缺失（设计文档 §19.1 列为必做，缺失有拒审风险）。内容：不追踪、追踪域名为空、不收集数据、必需原因 API 仅 `UserDefaults (CA92.1)` 与 `FileTimestamp (C617.1)`；已登记进 `project.pbxproj` 的 Resources 构建阶段 |
| `ITSAppUsesNonExemptEncryption` | ✅ 新增 `false` | 仅用系统加密能力，免出口合规申报，避免上传后卡在“Missing Compliance” |
| `NSPhotoLibraryAddUsageDescription` | ✅ 文案改名 | 旧文案写的是 `Aurea saves your card...`，已改为 `Auremira saves your card to Photos only when you choose Save.` |
| 分享链接 | ✅ 替换真实 ID | `kAppStoreUrl` 由 `id0000000000` 占位改为 `https://apps.apple.com/app/id6848506109` |

> 说明：App 内 `legal_en.json` 的隐私政策/条款是本地弹层短版；本次三个 HTML 是面向外部的完整版，口径一致（无账号、无服务器、不追踪、购买由 Apple 处理）。

---

## 2. App 信息（App Information）

| 字段 | 填写值 | 限制 |
|---|---|---|
| 名称（Name） | `Auremira` | 30，8 字符 |
| 副标题（Subtitle） | `Daily Ritual & Reflection` | 30，25 字符 |
| 主要类别 | `Lifestyle` | — |
| 次要类别 | 留空（不选 Health & Fitness，避免被理解为健康功效类） | — |
| 内容权利 | 选「否，不包含第三方内容」 | — |
| 价格 | 免费（Free），内购为 7 个非消耗型解锁 | — |
| 可用性 | 首发 `United States`；后续可在 Availability 里扩区 | — |
| 版权（Copyright） | `2026 [LEGAL NAME]`（**待你填个人姓名或工作室名**） | — |
| 年龄分级 | 4+（问卷全部选 No / None） | — |

**年龄分级问卷口径**（全部无）：Cartoon or Fantasy Violence / Realistic Violence / Profanity or Crude Humor / Alcohol, Tobacco, or Drug Use / Mature or Suggestive Themes / Horror or Fear Themes / Gambling / Medical or Treatment Information / Contests / Unrestricted Web Access → 全部 **No**；「In-App Controls」无。结果自动为 **4+**。

---

## 3. 版本 1.0 信息（Version Information）

### 3.1 宣传文本（Promotional Text，≤170，162 字符）

```text
A quiet 30-second ritual for the start or end of your day. Light your object, draw one card, and sit with one line that feels true. No account, no feed, no noise.
```

### 3.2 描述（Description，≤4000，1886 字符）

```text
Auremira is a quiet 30-second ritual for the beginning or end of your day.

Light your object. Draw one card. Sit with a single line that feels true.

No account. No feed. No noise. Just a small, private moment that belongs to you.

HOW IT WORKS

• Light your object — Each of the eight objects has three states: resting, lit, and fully open. Tap to move through them at your own pace, or let them settle on their own.
• Draw one card a day — A deck of 48 cards, each with two sides: upright and shadow. Every draw comes in one of three voices — blunt, hushed, or bright.
• Read it like a letter — The card arrives as a short letter that reveals line by line. Tap to move faster, or stay with a line for as long as you like.
• Keep what lands — Save the line that stays with you, and look back on it whenever you need it.
• Share a card — Turn the day's card into a quiet, designed image for your photos or a message to a friend.

EIGHT OBJECTS TO COLLECT

Ember is free with the app. Seven more — Tide, Orbit, Prism, Bloom, Monolith, Lattice, and Halo — can be unlocked one at a time, each as a single one-time purchase. Every object is a small animated piece with its own resting, lit, and open states, and becomes a permanent part of your shelf.

PRIVATE BY DESIGN

Auremira runs entirely on your device. There is no account to create, no server to sync to, and no tracking across apps or websites. Your birthday shapes your local daily card and never leaves your phone. Your history, settings, and purchases live in the app's local storage and travel with your device backup if you use one. Deleting the app clears local data; purchases can be restored from your Apple account at any time.

A NOTE ON WHAT THIS IS

Auremira is a tool for reflection, not a promise about what comes next, and not a substitute for professional advice. You bring the meaning; the card is only a mirror.
```

### 3.3 关键词（Keywords，≤100，90 字符）

```text
mindfulness,intention,calm,focus,journal,grounding,presence,morning,selfcare,quiet,clarity
```

规则核对：逗号分隔、无空格、无重复、未重复 App 名/副标题里的词（`daily/ritual/reflection` 已在副标题，不重复占字符）；不含 tarot / oracle / horoscope / zodiac 等禁用词。

### 3.4 此版本新功能（What's New，≤4000，113 字符）

```text
First release. A quiet 30-second ritual: light your object, draw one card, and keep the line that stays with you.
```

### 3.5 URL

| 字段 | 值 | 说明 |
|---|---|---|
| 支持网址（Support URL） | `https://mzyang-1.github.io/Auremira/support.html` | GitHub Pages，**启用后生效**（必填） |
| 隐私政策网址（Privacy Policy URL） | `https://mzyang-1.github.io/Auremira/privacy.html` | GitHub Pages，**启用后生效**（必填） |
| 营销网址（Marketing URL） | 可选 | 上传 `site/index.html` 后的 https 地址 |

> 三个页面都在 `site/` 下，纯静态、无外部 CDN 依赖（字体已随包放在 `site/assets/fonts/`）。上传整个 `site/` 目录即可，三个页面互相有导航链接。页面内联系方式统一为 `aurelight@163.com`。

---

## 4. App 审核信息（App Review Information）

| 字段 | 填写值 |
|---|---|
| 登录要求 | 勾选「否」（无登录、无演示账号） |
| 联系姓名 | `[CONTACT NAME]`（待填） |
| 联系电话 | `[CONTACT PHONE]`（待填） |
| 联系邮箱 | `aurelight@163.com`（已与支持页、隐私页一致） |
| 备注（Notes） | 见下方，直接粘贴 |

```text
Thank you for reviewing Auremira.

• No account or login is required. Every part of the app works offline.
• The core flow is free: open the app, complete onboarding (birthday and notifications are optional), then light the object and draw the day's card.
• In-app purchases are seven non-consumable object unlocks (aurea.object.*). They unlock animated objects only — the daily card flow and all text content are available without them. To view the paywall: open the Collection tab and tap any locked object.
• No user data is collected, no analytics SDK is included, and no third-party tracking is present.
• The app is a tool for reflection. It does not provide medical, psychological, financial, or spiritual advice.
```

---

## 5. App 隐私（App Privacy）

| 项 | 填写 |
|---|---|
| 是否收集数据 | **Data Not Collected**（全部类别选 No） |
| 追踪 | 否 |
| 依据 | 无账号、无服务器、无第三方 SDK、无埋点后台上报（`NoopAnalytics` 仅 `debugPrint`）；内购由 Apple 处理，开发者不接收个人数据；与 `ios/Runner/PrivacyInfo.xcprivacy` 一致 |
| 隐私政策网址 | 同 §3.5（必填） |

---

## 6. 出口合规（Export Compliance）

- 已在 `Info.plist` 写入 `ITSAppUsesNonExemptEncryption = false`，上传构建后 ASC 通常会自动跳过加密问卷。
- 若仍被询问：选「仅使用系统提供的加密 / 豁免」，不使用自研或受限加密算法。

---

## 7. 自检与复现

```bash
cd /Users/Zhuanz/WorkBuddy/2026-12-08-13-48-58/aurea

python3 tools/check_asc_metadata.py      # 长度上限 + 禁用词 + keywords 规范（URL 为空给 WARN）
python3 tools/check_asc_products.py      # 7 个内购 SKU / 描述一致
dart run tools/check_content.dart --strict
python3 tools/copy_authoring/precheck.py
```

`check_asc_metadata.py` 现已 0 警告：三个 URL 已回填为 GitHub Pages 地址。启用 Pages 后访问 200 即可提交。

---

## 8. 提审前剩余缺口（按优先级）

| # | 缺口 | 状态 | 说明 |
|---|---|---|---|
| 1 | App 图标 | ✅ 已完成 | 基于即梦徽章图去掉底部 `Aurea` 文字并补全背景，1024×1024、RGB 无 alpha、sRGB、全出血深色底、徽章直径 900px 安全边距；`AppIcon.appiconset` 15 个尺寸全部重生成 |
| 2 | 审核截图 | ✅ 三版齐备 | ①合成横版 `Auremira-ASC截屏/` 6 张 2556×1179；②**iPhone 模拟器真实截图** `Auremira-ASC截屏-模拟器/` 6 张 1206×2622（iPhone 17 / 6.3"）；③**13 英寸 iPad 截图** `Auremira-ASC截屏-iPad13/` 6 张 **2064×2752**（iPad Pro 13" M4/M5，Apple 规定的 13 英寸 iPad 必需尺寸），均为 RGB 无 alpha、sRGB，六页：欢迎 / 仪式 / 揭牌+阅读 / 收藏架 / 分享卡片 / 设置。真实版由 Xcode 模拟器运行 App 截取，符合 2.3.3「展示使用中的真实界面」；App 支持 iPadOS（`TARGETED_DEVICE_FAMILY=1,2`）故 13 英寸 iPad 截图为**强制项** |
| 3 | 7 个内购的审核截图 | ✅ 已出 7 张 | `Auremira-ASC内购审核截图/` 每个 SKU 一张付费墙图（1206×2622，RGB 无 alpha、sRGB），由模拟器真实 App 弹出各灵物付费墙截取，含名称/描述/`Unlock · $X.XX` 可点按钮。上传后内购从 `MISSING_METADATA` 转 Ready to Submit |
| 4 | 三个页面托管 + URL 回填 | ⬜ 待上传 | 上传 `site/` 后把 Support / Privacy / Marketing URL 填进 ASC 与 `asc_metadata.json` |
| 5 | 占位符替换 | ⬜ 待填 | 版权里的 `[LEGAL NAME]`、审核联系人的 `[CONTACT NAME]/[PHONE]`（邮箱已填 `aurelight@163.com`） |
| 6 | 构建上传 | ✅ 已上传 VALID | v1.6：version 1.0.0 / build 1，48.1 MB，altool 上传成功；Apple 后台处理完成，processingState=**VALID**，构建 ID `20c3cca8-2202-4c72-b7ae-f07925586ebd`。待确认元数据/截图后在 ASC 手动提交审核 |
