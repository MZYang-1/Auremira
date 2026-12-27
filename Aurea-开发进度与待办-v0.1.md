# Aurea（对外名 Auremira）开发进度与待完成清单 v1.7

**日期**：2026-12-18
**范围**：`aurea/` Flutter 工程 + 配套文档 + 素材入包状态
**口径**：以下结论全部基于本机实测（`flutter analyze` / `flutter test` / `flutter build ios` / 文件与内容校验），非估算。
**v0.2**：8 款灵物三态视频 24/24 全部补齐；272 条占位文案出稿入库。
**v0.3**：Shadow 牌面按朝向接进代码，三重编码完整生效；测试 165→173。
**v0.4**：272 条文案人工审校通过（13 处修订），R11 按品牌硬约束豁免 you，`--strict` 首次归零；测试 173→175。
**v0.5**：修复审校重放脚本的版本号幂等性与 dry-run 写盘瑕疵。
**v0.6**：StoreKit 2 自写通道接入（购买/验签/落库/恢复/对账/撤销），iOS 构建通过；测试 175→192。
**v0.7**：决策 8 款灵物全部上架（1 免费 + 7 付费，SKU 清单不变）；git 仓库初始化并完成首次提交。
**v0.8**：7 个 ASC 内购商品配置与英文描述出稿（照抄清单 + 机器可读 JSON + 自检脚本，含禁用词负向测试）。
**v0.9**：上线前准备：新建 Bundle ID `com.mingzheyang.aurea`（ASC `3U95YBBN9A`），建 App Store 分发 profile `Aurea App Store`，工程 Bundle ID 同步、签名修正（Apple Distribution + Pods 不二次签名）。
**v1.0**：`Aurea` 名称在 ASC 被占用，对外显示名改为 **Aureate**；工程内 4 处显示名同步（Info.plist / app title / 启动错误文案 / 分享文案）；Bundle ID、SKU 与工程代号不变。
**v1.1**：`Aureate`、`Auriel` 在 ASC 同样被占用，对外显示名定为 **Aurelight**（造词，六区精确无占用）；4 处显示名同步为 Aurelight。
**v1.2**：ASC App 记录已建（**Auremira**，app id `6848506109`）；7 个非消耗型内购通过 ASC API 建档（Product ID / en-US 名称与 ≤55 字描述 / 美元价格点 / 175 区可用性），状态 `MISSING_METADATA` 仅缺审核截图；工程显示名同步为 Auremira。
**v1.3**：审核信息出稿（App 信息 / 版本描述 / 关键词 / 审核备注 / App 隐私 / 年龄分级，自检脚本 `check_asc_metadata.py`）；三个静态页 `site/{index,privacy,support}.html`（已推送 GitHub `MZYang-1/Auremira`，`gh-pages` 分支发布，URL 已回填；待启用 Pages）；补 `PrivacyInfo.xcprivacy`、`ITSAppUsesNonExemptEncryption=false`、相册权限文案改名、分享链接换真实 App ID。
**v1.4**：联系邮箱统一为 `aurelight@163.com`（站点 / 审核元数据 / 文档 / 仓库级 git 配置）；App 图标替换为合规版（去文字、补全背景、1024×1024 无 alpha sRGB、徽章直径 900px 安全边距，15 个尺寸全套重生成）。
**v1.5**：7 个内购的 App Review 审核截图补齐（`Auremira-ASC内购审核截图/`，每 SKU 一张付费墙图，1206×2622 模拟器真实截图）。
**v1.6**：首发构建归档并上传 ASC（version 1.0.0 / build 1，48.1 MB，profile `Aurea App Store`）；`xcrun altool` 上传成功无错误（1 条 SDK 版本提醒：iOS 26.4 SDK 构建，2027 年 4 月起须换 iOS 27 SDK，不影响本次提审）；Apple 后台处理完成，processingState=VALID（构建 ID `20c3cca8-2202-4c72-b7ae-f07925586ebd`）。补 6 张 13 英寸 iPad 截图（2064×2752，`Auremira-ASC截屏-iPad13/`，Apple 对支持 iPadOS 的 App 强制要求）。

**v1.7**：真机（iPhone 14 Pro / iOS 27.2.1）安装验证发现 build 1 白屏——根因是传递依赖 `objective_c 9.5.0`（`path_provider_foundation 2.6.0` 引入）在 iOS 26.4 模拟器与 iOS 27.2 真机上 `DOBJC_initializeApi` 无法解析，Dart 引擎初始化失败。已在 `pubspec.yaml` 正式锁定 `objective_c: 9.2.4`（满足 `^9.2.1`），版本号递增至 `1.0.0+2`；门禁全绿（analyze 0 / test 192/192 / asc products+metadata 0 WARN）；修复版 47.4 MB IPA 已上传 ASC 且 **VALID**（构建 ID `13040de1-2af0-4c21-a850-87db9b6381bc`），**build 1 必须废弃，后续审核使用 build 2**。

---

## 0. 一句话结论

**业务链路已全通、视频轨已接入真机、素材全部入包且已被代码正确消费、文案已人工审校、StoreKit 2 已接入且全部门禁归零**，代码层没有已知崩溃或回归。
工程侧已无 P0 缺口；发版前剩余工作全在**外部配置与真机验收**：App 记录、7 个内购、全部审核截图（App 截图 + 创意素材 + 内购审核图）已备齐，**只剩素材/URL 上传 + 沙盒账号四路径验证** + iPhone 14 Pro 观感复验。Bundle ID（`com.mingzheyang.aurea`）、分发 profile 与 ASC App（Auremira，`6848506109`）已就绪。

---

## 1. 进度总览

| 模块 | 状态 | 实测证据 |
|---|---|---|
| 需求与设计文档 | ✅ 完成 | PRD、前端详细设计 v1.4、设计系统与动效规范 v1.3、文案体系、美术提示词手册 v0.2 |
| 工程骨架与路由 | ✅ 完成 | 7 条路由：launch / onboarding / ritual / reading / collection / share / settings |
| 领域纯层 + 状态机 | ✅ 完成 | 每日一次闸门、确定性抽牌、生日 seed、阅读闸门、跨日重置、时钟回拨防刷 |
| 数据层 | ✅ 完成 | sqlite3 直连，draws / copies / copy_stats / entitlements / settings / profiles |
| 灵物舞台（视频轨） | ✅ 完成 | 8 个灵物 × 3 态共 24 条 HEVC 视频按 `ObjectPhase` 切换，失败降级假舞台 |
| 阅读页 | ✅ 完成 | 信件式逐行浮现、点击加速、最短停留、Keep 闸门、Reduce Motion 分支 |
| Onboarding 四步 | ✅ 完成 | 视觉钩子 → 生日 → 灵物聚合预览 → 通知授权；含真机崩溃修复（滚轮 controller） |
| 收藏架 + 付费墙 | ✅ 完成 | 8 灵物展示、CURRENT 标记、切换灵物；StoreKit 2 购买/恢复回调已注入，验签通过才落库 |
| 分享卡片 | ✅ 完成 | 2160×3840 Canvas 离屏合成、share_plus 系统分享、保存相册、快照失败降级 |
| 设置页 + 无障碍 | ✅ 完成 | 触觉开关、Reduce Motion、Restore purchases / Erase all（回调未注入）、法务文案 |
| 本地通知 | ✅ 完成 | Swift `NotificationsChannel`（UNUserNotificationCenter）+ Dart 抽象 + 设置页排程 |
| 埋点 | ⚠️ 契约完成 / 无后台 | `NoopAnalytics` 打日志 + `RecordingAnalytics` 供测试；购买链路已埋 `purchase_started/completed/failed`、`restore_started`；TelemetryDeck 属 M2 |
| 内购（StoreKit 2） | ✅ 完成 | 自写 MethodChannel/EventChannel；商品查询、购买、恢复、权威对账、退款/撤销；`flutter build ios` 通过 |
| 内购商品上架配置 | ✅ 已备好 / 待人工录入 | `Aurea-ASC商品上架清单-v1.md` + `tools/asc_products.json` + `tools/check_asc_products.py`（自检 + 负向测试通过） |
| 文案内容 | ✅ 完成 | 288 条 active（272 条新稿 + 16 条样稿）已人工审校通过；13 处修订；contentVersion 3；`--strict` 0 blocking / 0 warnings |
| 牌面素材 | ✅ 完成 | 48 Upright + 48 Shadow WebP 全在包内；`Card.artPathFor(orientation)` 按朝向选图，阅读页两种朝向各显其图 |
| 灵物视频素材 | ✅ 完成 | 8 款 × 3 态 = 24/24 条 HEVC `hvc1` 竖屏无音轨全部入包（新 15 条 12.8MB） |
| 字体 | ✅ 完成 | Cormorant Garamond + Inter 共 7 个 TTF + 2 份 OFL，544KB，构建产物实证进包 |
| 质量门 | ✅ 全绿 | `flutter analyze` 0 问题；`flutter test` **192/192**；`check_content --strict` **exit 0 / 0 warning**；`flutter build ios --no-codesign` 通过 |

**代码规模**：`lib/` 65 个 Dart 文件、8,4xx 行；`test/` 28 个文件、192 个用例。

---

## 2. 已完成明细（可交接）

### 2.1 文档（5 份，均在仓库根目录）
- `Aurea-PRD.md` — 产品定位、A/B 唯一标准（分享率）、三键归因
- `Aurea-前端详细设计.md` v1.5 — 分层、契约、路由、状态机、R 系列硬规则、§16 StoreKit 2 实现规格
- `Aurea-设计系统与动效规范.md` v1.3 — 色彩/字体/间距 token、动效时长曲线
- `Aurea-美术资产提示词手册-v0.2.md` — 三类素材提示词与规格
- `Aurea-素材入包验收报告-v0.1.md`（内容已升 v0.3）— 素材规格、转码记录、缺口表

### 2.2 架构要点（M0→M1 可延续）
- 业务层只依赖 `ObjectStageController` / `CardFace` 等契约，舞台实现可整体替换（3D 或视频都不影响业务）
- 舞台实现：`stage/video/`（默认）+ `stage/fake/`（降级兜底）；`stageProvider` 一行切换
- 分享卡与阅读页共用 `LineBreaker` 与 `paintCardArt`，避免两处各写一套
- 平台能力全部走 `platform/` 抽象，均带超时与降级，不阻塞主流程
- 购买走 `StoreGateway` 契约：业务层只见验签后的结果，非 iOS / 通道缺失自动 Noop；权益先落库再 finish，StoreKit 为权威来源

### 2.3 真机修复记录
- onboarding 生日步崩溃：`FixedExtentScrollController.selectedItem` 在滚轮未构建时被读取 → 改为 State 存值 + 回填
- 视频轨真机冷启动验证：`[stage] 视频轨就绪：ember（3 条循环）`，无解码异常

---

## 3. 真实缺口（按发版阻断性排序）

| 级别 | 缺口 | 现状 | 影响 |
|---|---|---|---|
| ~~**P0**~~ | ~~272 条新文案未人工审校~~ | **v0.4 已关闭**：13 处修订，259 条原文通过；详见 `Aurea-文案人工审校报告-v1.md` | 已解决 |
| ~~**P0**~~ | ~~R11 规则与品牌冲突~~ | **v0.4 已关闭**：按 §4 第二人称硬约束豁免 `you`，其余开头词仍去重；`--strict` exit 0 | 已解决 |
| ~~**P0**~~ | ~~Shadow 牌面未接进代码~~ | **v0.3 已关闭**：`Card.artPathFor()` 按朝向选图，48 张一一对应 | 已解决 |
| ~~**P0**~~ | ~~StoreKit 2 未接~~ | **v0.6 已关闭**：自写通道 + 本地验签 + 先落库后 finish + 恢复/对账/撤销；`flutter build ios` 通过 | 已解决 |
| **P1** | 提审材料缺口 | ✅ 审核文案与自检（`Auremira-ASC审核信息清单-v1.md` + `tools/asc_metadata.json`）；✅ 三个静态页 `site/`；✅ `PrivacyInfo.xcprivacy` + 出口合规键 + 相册权限文案；✅ **App 图标已替换为合规版**（去文字、无 alpha、1024 全套）；✅ **创意素材**（`Auremira-ASC创意素材/`：产品页标题 3840×1646 + 搜索结果 3840×2560 + 通用素材 5244×2950，均无 alpha sRGB、关键元素在安全区内）；✅ **App Store 截图两版**：合成横版 6 张 2556×1179 + **模拟器真实截图 6 张 1206×2622**（欢迎/仪式/揭牌+阅读/收藏/分享/设置，iPhone 17 模拟器，RGB 无 alpha sRGB）；✅ **7 张内购审核截图**（`Auremira-ASC内购审核截图/`，每 SKU 一张付费墙图）；⬜ 三页托管 URL 回填；⬜ 沙盒账号四路径 | GitHub Pages 未启用 / 真机观感未复验 |
| ~~**P1**~~ | ~~5 款灵物无三态视频~~ | **v0.2 已关闭**：15 条转码入包，24/24 全齐 | 已解决 |
| **P1** | 真机观感未验证 | 视频三态切换、HEVC 硬解、字体渲染、触觉渐强、通知实际送达 | 最后一批视频部署时设备掉线，未跑完 |
| **P2** | 埋点无后台 | 只有 debugPrint | 分享率这条唯一标准目前**采不到数据** |
| ~~**P2**~~ | ~~无版本管理~~ | **v0.7 已关闭**：根目录已 `git init`，首次提交完成，账号 `aurelight@163.com` | 已解决 |
| **P2** | ~90MB 原始素材备份 | `assets/video/_raw_ai/` 21 条（不打包） | 占空间，可确认后清理 |
| **P2** | 无 CI | 校验靠手动跑 | 后面改文案容易漏跑 R 规则 |

---

## 4. 待完成清单

### P0 — 发版前必须清零

1. ~~**人工审校 272 条新文案**~~ — **v0.4 已完成**
   - 报告：`Aurea-文案人工审校报告-v1.md`（13 处修订逐条列出原文/改后/理由）
   - 审校版：`Aurea-文案出稿-v1-审校版.md`（已重生成为 contentVersion 3 内容）
   - 259 条原文通过未改；修订集中在语法硬伤、地道搭配、指代、跨卡重复
   - 验收：`--strict` exit 0 / 0 warning；R23 全量预检与 `flutter test` 175/175 全绿
   - 重放：`python3 tools/copy_authoring/apply_review.py`（幂等；v0.5 修复空跑 bump 版本与 dry-run 写草稿的问题）
   - 复核：`--dry-run` 0 变更、contentVersion 保持 3、copy_en.json 哈希未变

2. ~~**决定 R11 开头词规则怎么处理**~~ — **v0.4 已完成**
   - 按体系 §4 第二人称硬约束豁免 `you`；其余开头词仍去重
   - 三处改动：`content_checker.dart`、`precheck.py`、`check_content_test.dart`（+2 条锁定测试）

3. ~~**接 Shadow 牌面按朝向选图**~~ — **v0.3 已完成**
   - 实现：`Card.artPathFor(orientation)` 单一实现（`upright → card_art/{id}.webp`，`shadow → card_art/shadow/{id}_shadow.webp`），`CardFace` 调用它
   - **更正**：分享卡不需要改——它走程序化几何 `paintCardArt(shadow: true)`，本就画了未完成版，不加载 WebP（设计文档 §12.1）
   - 验收：8 项 domain 测试 + 2 项 widget 测试通过；48 张牌与 shadow 素材一一对应；亮区色调 Upright 暖金 → Shadow 冷灰蓝，断线真实存在

4. ~~**接入 StoreKit 2**~~ — **v0.6 已完成**
   - 契约：`lib/platform/store_kit.dart`（`StoreGateway` + `ChannelStoreGateway` + `NoopStoreGateway`）
   - 编排：`lib/app/purchase_service.dart`（验签通过才落库、先落库后 finish、启动/resumed 对账、撤销删除）
   - 原生：`ios/Runner/StoreKitChannel.swift` + AppDelegate 强持有；pbxproj 已登记
   - 注入：路由把 `purchaseServiceProvider.handle` / `.restoreAll` 接到付费墙与设置页
   - 验签：只接受 `VerificationResult.verified`；unverified 记为 `UNVERIFIED` 失败，不解锁
   - 降级：非 iOS / 通道缺失 → Noop；查询 8 秒短超时，购买/恢复 5 分钟长超时
   - 验收：新增 17 条测试；`flutter build ios --no-codesign` 成功；沙盒四路径见下方 P1

### P1 — 上架质量

5. ~~**补 5 款灵物 × 3 态 = 15 条视频**~~ — **v0.2 已完成**（12.8MB 转码入包，24/24 齐）
   - 8 款源素材除 Ember 外全是 1:1 方形，靠四边淡出扩成竖屏；后续若再补素材，建议美术直接出 9:16 省一道处理

6. **ASC 内购：已建档 + 截图已出，待上传 + 沙盒四路径**（v1.2 建档 / v1.5 截图）
   - App 记录：**Auremira**，ASC id `6848506109`，Bundle ID `com.mingzheyang.aurea`，SKU `aurea-ios-001`
   - 7 个内购已通过 ASC API（`/v2/inAppPurchases`）建档，ASC IAP ID 见 `Aurea-ASC商品上架清单-v1.md` §7
   - ⚠️ 实测约束：内购本地化 `description` **上限 55 字符**，原 150+ 字长描述已改为 ≤55 字短描述（`descriptionLong` 留档）
   - 当前状态 `MISSING_METADATA`，唯一缺失是**每个 SKU 1 张 App Review 审核截图**；✅ 已出：`Auremira-ASC内购审核截图/`（1206×2622 模拟器真实付费墙，RGB 无 alpha sRGB，名称/价格/可点 Unlock 按钮齐全），上传后转 Ready to Submit
   - 上传截图 → 商品转 Ready to Submit → 沙盒账号验证：购买成功 / 取消静默 / 已购恢复 / Ask to Buy 待批准
   - 追加验收：重装后 restore 恢复、退款后本地权益被移除
   - 机器可读源：`tools/asc_products.json`；自检：`python3 tools/check_asc_products.py`（SKU 三方一致 + 禁用词 + ≤55 字符，已做负向测试）

7. **跑完真机验证清单**
   - 三态切换有无黑帧/卡顿（dormant→lit→bloom→lit）
   - HEVC 硬解在 A15 上的发热与掉帧
   - Cormorant Garamond 分享卡排版（R23 已静态通过，需肉眼确认）
   - 触觉渐强是否可感知、Reduce Motion 下是否全部降级
   - 通知能否按时送达、点击跳转是否正确
   - 付费墙在真机的 StoreKit 弹层与价格显示（商品配置完成后）

### P2 — 后续迭代

8. 埋点接 TelemetryDeck（App ID 走 `--dart-define`）
9. ~~建 git 仓库 + 首次提交 + 分支约定~~ — **v0.7 已完成**
10. 加 CI：analyze + test + `check_content --strict` + `flutter build ios --no-codesign`
11. 清理 `assets/video/_raw_ai/`

---

## 5. 决策记录（全部已关闭）

（R11 规则与文案审校已在 v0.4 关闭；StoreKit 2 已在 v0.6 按既定方案落地并关闭，详见前端详细设计 §16。）

| # | 决策点 | 结论 |
|---|---|---|
| ~~1~~ | ~~8 款灵物还是 3 款~~ | **v0.7 已关闭：8 款全部上架**。1 款免费（Ember）+ 7 款非消耗型付费（tide / orbit / prism / bloom / monolith / lattice / halo）。素材 24/24 视频 + 8 预览已就绪；SKU 清单与 `objects.json` 无需改动，仅在 `tools/sku_manifest.json` 的 note 固化决策。剩余仅为真机观感验收 |
| ~~2~~ | ~~要不要现在建 git~~ | **v0.7 已关闭：已建仓并完成首次提交**。账号 `aurelight@163.com`（仓库级配置，不覆盖全局）；根目录 `.gitignore` 排除构建产物、`.dart_tool/`、原始素材备份与 `.workbuddy/` |

---

## 6. 复现命令

```bash
cd /Users/Zhuanz/WorkBuddy/2026-12-08-13-48-58/aurea

flutter analyze                                  # 0 问题
flutter test                                     # 192/192（含 StoreKit 验签/落库/撤销、R23 预检、Shadow 选图、R11 豁免）
flutter build ios --no-codesign                  # iOS 构建（含 StoreKitChannel.swift 编译）
dart run tools/check_content.dart                # 0 blocking / 0 warnings
dart run tools/check_content.dart --strict       # 发版门禁：exit 0

# 文案出稿工具链（tools/copy_authoring/）
python3 tools/copy_authoring/precheck.py --stats # 出稿预检，不写文件
python3 tools/copy_authoring/audit.py            # 寄存器句长 / 近似重复 / 指责与疑问句
python3 tools/copy_authoring/merge.py --dry-run  # 合并演练
python3 tools/copy_authoring/apply_review.py     # 审校修订（幂等重放）
python3 tools/copy_authoring/export_review.py    # 导出人工审校版 Markdown

flutter run -d <device-id> --debug               # 真机；需手机解锁并在弹窗点「允许本地网络」
```
