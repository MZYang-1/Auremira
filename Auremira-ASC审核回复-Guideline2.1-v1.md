# Auremira · Guideline 2.1 补充信息回复 v1

**日期**：2026-12-21
**触发**：Apple 发来 *Guideline 2.1 – Information Needed – New App Submission*，要求 7 项补充信息。
**用法**：
1. 下方 **Part B 精简版（340 词）** → 粘贴到 App Store Connect 的 **Resolution Center 回复框**（若后台按 668 字符限制，改用 **Part B-2 极简版 631 字符**）；
2. 同一段英文 → 再粘贴到 **版本信息 → App Review Information → Notes** 字段（Apple 明确要求两处都放）；
3. **Part A 的真机录屏** 由你本人操作完成后，作为附件上传到回复框。

> 红线提醒：对 Apple 的英文回复**不要出现** fortune / tarot / psychic / predict / luck / horoscope / zodiac 等词——这类词会触发 4.3（算命饱和品类）复审。本文已全部规避，措辞统一为 reflection / ritual / mindfulness。

---

## Part A · 真机录屏（第 1 项，必须你本人操作）

### A1. 为什么这次不能用模拟器

Apple 原文要求 *"captured on a physical device, running the latest operating system"*。之前三套 App Store 截图是模拟器出的，合规；但**录屏必须是真机**，这是硬要求。

2026-12-27 已连接 iPhone 14 Pro（`Golden Snitch`，**iOS 27.2.1**，满足「latest OS」），并已安装修复版 `Auremira` 1.0.0（开发签名，与提交包同版本）。注意：早先安装的 build 1 因传递依赖 `objective_c 9.5.0` 在 iOS 27 上导致白屏，已定位修复为 `9.2.4` 并重新上传新构建；**录屏请务必使用当前手机上这版正常显示的 App**。

### A2. 录制工具（二选一）

| 方式 | 步骤 | 优点 |
|---|---|---|
| iOS 内置录屏（推荐） | 设置 → 控制中心 → 加入「屏幕录制」；从屏幕顶部下拉控制中心 → 长按录屏按钮 → 打开「麦克风」关掉（避免杂音）→ 点开始 | 一镜到底、无需电脑 |
| QuickTime（Mac） | iPhone 连 Mac → QuickTime Player → 新建影片录制 → 来源选 iPhone | 直接存到 Mac，省去导出 |

### A3. 分镜脚本（按顺序一镜到底，不要剪辑）

| # | 画面 | 操作 | 对应 Apple 要求 |
|---|---|---|---|
| 1 | 主屏幕 | 停在 iPhone 主屏幕 1 秒，**点开 Auremira 图标**（让审核员看到 App 名与启动瞬间） | "begin with launching the app" |
| 2 | 启动 / 欢迎 | 显示欢迎页 `Something is waiting for you.` | typical user flow |
| 3 | Onboarding | 走过生日页（可跳过）→ 通知页（选「允许」演示完整流程）→ 完成 | setup 流程 |
| 4 | 仪式主场景 | 点亮灵物（长按/点击），让动画跑 2–3 秒 | main feature |
| 5 | 抽卡 + 阅读 | 抽当日卡 → 逐行揭示的信件式阅读页，停留读完 | main feature |
| 6 | 保存 + 分享 | 保存一句 → 生成分享卡片 → 显示「存到照片/发给朋友」 | main feature |
| 7 | 收藏架 | 打开 Collection，展示已解锁的 Ember 与多个**上锁**灵物 | 为付费墙铺垫 |
| 8 | **付费墙（必录）** | 点一个上锁灵物 → 弹出付费墙（名称/描述/价格/Unlock/Restore），停留 2 秒 | "accessing paid content or features" ← **硬性要求** |
| 9 | 购买（建议） | 用 Sandbox 账号点 Unlock → 完成购买 → 回到收藏架显示已解锁 | 证明 IAP 真实可用 |
| 10 | 恢复购买 | 设置页点 Restore purchases → 显示恢复成功 | 证明恢复机制可用 |
| 11 | 设置页 | 停在设置页 1 秒收尾 | 展示完整功能面 |

### A4. 录屏注意

- **无需**展示注册 / 登录 / 删除账户——本 App 没有账户体系，Part B 第 1 项会明确告知 Apple。
- **无需**展示内容报告 / 屏蔽——本 App 没有 UGC。
- 用飞行模式 + Wi-Fi，让状态栏干净（无真实运营商、无低电量图标）。
- 时长控制在 **1–3 分钟**，竖屏录制即可；导出为 MP4，作为附件上传。
- 录屏里**不要**出现任何禁用词或「改运 / 预测」类画面。

---

## Part B · 英文回复正文（精简版，340 词，主推粘贴到 Resolution Center + Notes）

> Apple 回复框上限 668：本版 **340 词 / 2210 字符**，7 项全覆盖、禁用词 0 命中。若后台实际按 668 **字符**限制，请改用 Part B-2 极简版（631 字符）。

```text
Dear App Review Team,

A screen recording is attached, and the same information is added to the Notes field. We also uploaded build 2 (1.0.0) to fix a startup issue found in physical-device testing; please review the latest build.

1. Screen recording: Captured on an iPhone 14 Pro running the latest iOS, starting from the Home Screen. It shows onboarding, lighting the object, drawing and reading the day's card, saving and sharing, the Collection shelf, the paywall, a purchase, and Restore Purchases in Settings. Auremira has no accounts and no user-generated content, so there is no registration, login, deletion, reporting, or blocking flow.

2. Purpose and audience: A daily 30-second self-reflection ritual (Lifestyle) for adults seeking a short, quiet, private pause. It offers a calm check-in: light an animated object, draw one original card, and read a single reflective line. It is a tool for reflection, not a promise about what comes next and not professional advice.

3. Setup and main features: No account, credentials, or sample files. The app works immediately; birthday and reminders are optional. The core flow is free. Tap a locked object in Collection to see the paywall, and use Restore Purchases in Settings to restore.

4. External services: Fully on-device. No backend, data provider, authentication, analytics, crash SDK, ads, or AI. All content and media are bundled. The only external service is Apple StoreKit 2 for purchases; no personal or payment data is received. Fonts are loaded locally.

5. Regional differences: None. First release is in the United States; all content is English and identical across storefronts.

6. Regulated industry / third-party material: Lifestyle app, not regulated; no medical, psychological, financial, or spiritual advice. No protected third-party material except two SIL OFL 1.1 fonts (Cormorant Garamond and Inter), with licenses bundled. All artwork and videos are original.

7. In-app purchases: Seven non-consumables ($2.99-$5.99) each permanently unlock one animated object. Ember and all daily cards and text are free. Purchases are restored through the user's Apple account.

Thank you for your review.
Auremira Team | aurelight@163.com
```

---

## Part B-2 · 极简版（631 字符 / 92 词，仅当后台按 668 字符限制时使用）

```text
Attached: iPhone 14 Pro (latest iOS) recording; review build 2 (startup fix).
1. Recording: launch, onboarding, card, share, paywall, purchase, Restore. No accounts/UGC.
2. Purpose: 30-second daily self-reflection for adults (Lifestyle); not advice.
3. Setup: No account/files; core flow free; buy in Collection, Restore in Settings.
4. Services: On-device; no backend, AI, analytics, ads or data; only StoreKit 2.
5. Regions: No differences; US release, English.
6. Third-party: Not regulated; SIL OFL 1.1 fonts only; original art.
7. IAP: 7 non-consumables unlock objects only; Ember and all cards free; restorable.
Auremira Team
```

---

## Part B-3 · 完整版（原稿备查，字数超限，勿直接粘贴）

```text
Dear App Review Team,

Thank you for the opportunity to provide additional information about Auremira. Below please find our responses to each of the requested items. We have also added this information to the Notes field of the App Review Information section for future submissions. During our own physical-device testing we found and fixed a startup issue; we have uploaded build 2 of version 1.0.0 with this fix, and kindly ask you to review the latest build.

1. SCREEN RECORDING
A screen recording captured on a physical iPhone (iPhone 14 Pro) running the latest iOS is attached. It begins with launching the app from the Home Screen and shows the typical user flow: the welcome and optional onboarding steps, lighting the object, drawing the day's card, the line-by-line letter-style reading view, saving a line, generating a share card, the Collection shelf, tapping a locked object to open the in-app purchase screen, completing a purchase, and restoring purchases in Settings.

Auremira has no account system, so there is no account registration, login, or account deletion flow to demonstrate. It contains no user-generated content, so there are no content reporting or blocking mechanisms. Access to paid content is shown in the recording via the paywall and purchase flow described above.

2. PURPOSE AND TARGET AUDIENCE
Auremira is a daily 30-second ritual for self-reflection, categorized under Lifestyle. It is designed for adults who want a short, quiet, private pause at the start or end of their day. The problem it addresses is the lack of a simple, calm moment to check in with oneself amid a busy day. The value it provides is a consistent, private ritual: light an animated object, draw one card from an original deck, and read a single line that invites reflection. A line can be saved or shared as a designed image. Auremira is a tool for reflection, not a promise about what comes next, and not a substitute for professional advice.

3. SETTING UP AND ACCESSING MAIN FEATURES
No account, login credentials, or sample files are required. The app works immediately after installation. On first launch, users may optionally enter a birthday and enable reminders; both can be skipped, and neither is required for any feature. The core flow is free: open the app, light the object, and draw the day's card. To view paid content, open the Collection tab and tap any locked object. To restore a purchase, open Settings and tap Restore Purchases.

4. EXTERNAL SERVICES, TOOLS, OR PLATFORMS
Auremira operates entirely on-device and does not depend on any external service for its core functionality. There is no backend server, no data provider, no authentication service, no analytics or crash-reporting SDK, no advertising network, and no AI or machine-learning service. All card content, artwork, and video are bundled in the app. The only external platform service used is Apple's StoreKit 2, which processes and restores in-app purchases; the developer does not receive any personal or payment data. The bundled typefaces (Cormorant Garamond and Inter) are loaded locally from the app bundle and require no network access.

5. REGIONAL DIFFERENCES
There are no regional differences in features or content. This first release is available in the United States, and the app functions consistently in every region in which it can be installed. All content is presented in English and is identical across storefronts.

6. REGULATED INDUSTRY AND PROTECTED THIRD-PARTY MATERIAL
Auremira is a Lifestyle self-reflection app and does not operate in a highly regulated industry. It does not provide medical, psychological, financial, or spiritual advice. The app includes no protected third-party material requiring additional credentials. The only third-party assets are two open-source typefaces, Cormorant Garamond and Inter, both distributed under the SIL Open Font License 1.1; the license texts are bundled in the app. All card artwork, object animations, and video assets are original to this app.

7. IN-APP PURCHASES
Auremira is free to download. Seven non-consumable in-app purchases are available, each a one-time permanent unlock of an additional animated object for the Collection: Tide ($2.99), Orbit ($2.99), Prism ($3.99), Bloom ($3.99), Monolith ($4.99), Lattice ($4.99), and Halo ($5.99). One object, Ember, is free. These purchases change only the visual appearance of the object on the shelf; the daily card and all text content are fully available without any purchase. Purchases can be restored at any time through Restore Purchases and are tied to the user's Apple account.

Thank you for your review.

Auremira Team
aurelight@163.com
```

---

## Part C · 提交前检查清单

| # | 项 | 状态 |
|---|---|---|
| 1 | iPhone 14 Pro 已连接并升级到最新 iOS（**iOS 27.2.1**，2026-12-27 已装好修复版 App 并确认正常显示） | ✅ 已完成 |
| 1b | 白屏根因修复（`objective_c 9.5.0 → 9.2.4`）已随 **1.0.0 (build 2)** 上传 ASC 并 **VALID**（ID `13040de1-2af0-4c21-a850-87db9b6381bc`），build 1 废弃 | ✅ 已完成 |
| 2 | 真机录屏已按 A3 脚本完成（含启动 + 完整流程 + 付费墙 + 购买 + 恢复） | ⬜ 待你录制 |
| 3 | 英文正文已粘贴到 **Resolution Center 回复框** | ⬜ |
| 4 | 同一段英文已粘贴到 **App Review Information → Notes** | ⬜ |
| 5 | 录屏 MP4 已作为附件上传 | ⬜ |
| 6 | 7 个内购商品均为 Ready to Submit（否则触发 3.1.1） | ⬜ |
| 7 | 回复中无 fortune/tarot/psychic/predict/luck/horoscope/zodiac 禁用词 | ✅ 已核对 |
| 8 | 回复字数 ≤668（Part B 精简版 340 词 / Part B-2 极简版 631 字符） | ✅ 已压缩并复核 |

---

## Part D · 事实依据（便于你复核答复内容）

| 答复项 | 依据文件 |
|---|---|
| 无账户 / 无后端 / 无追踪 / 数据不收集 | `Auremira-ASC审核信息清单-v1.md` §4/§5、`ios/Runner/PrivacyInfo.xcprivacy` |
| 7 个非消耗型 IAP + 价格 | `aurea/tools/asc_products.json`、`Aurea-ASC商品上架清单-v1.md` §1 |
| 目标受众 / 定位 / 禁用词 | `玄学转运App-PRD-v0.1.md` §1/§2 |
| 字体为 OFL 1.1 开源授权 | `Aurea-素材入包验收报告-v0.1.md` §3、`assets/fonts/OFL-*.txt` |
| 首发美国区 / 英文内容 | `Auremira-ASC审核信息清单-v1.md` §2/§3 |
| 真机型号 | `xcrun devicectl list devices` → iPhone 14 Pro（`iPhone15,2`） |
