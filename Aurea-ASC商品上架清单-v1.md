# Auremira（工程代号 Aurea）· App Store Connect 内购商品上架清单 v1

**日期**：2026-12-17
**用途**：在 App Store Connect 手工创建 7 个非消耗型内购商品时逐项照抄，并作为上架前核对清单。
**数据来源**：`aurea/tools/asc_products.json`（机器可读单一事实来源）、`aurea/assets/content/objects.json`、`aurea/tools/sku_manifest.json`。
**重要说明**：当前工程没有 ASC API 凭证、也没有 fastlane 配置，因此本清单不能自动创建商品；需由持证账号在网页或 App Store Connect App 手工录入。录入后把实际状态回填到本文第 5 节。
**命名变更（2026-12-17）**：`Aurea`、`Aureate`、`Auriel`、`Aurelight` 在 App Store Connect 均提示被占用，**最终 ASC App 记录名为 `Auremira`**（aurum 金 + mira 凝望；App 资源 ID `6848506109`，SKU `aurea-ios-001`），工程 4 处显示名已同步为 `Auremira`。Bundle ID `com.mingzheyang.aurea`、Product ID `aurea.object.*`、工程内 `Aurea*` 类名与文档名全部不变。

---

## 0. 前置条件（先确认，否则商品建了也提交不了）

| # | 项 | 要求 | 状态 |
|---|---|---|---|
| 0.1 | 付费协议 | Account Holder 已接受 Paid Apps Agreement（未完成则 App 只能是免费，内购无法提交） | ☐ |
| 0.2 | 税务与银行 | 美国区税务表格（W-8BEN 等非美国居民）与收款银行已通过审核 | ☐ |
| 0.3 | 角色权限 | 登录账号具备 Account Holder / Admin / App Manager，可建内购 | ☐ |
| 0.4 | App 记录 | **Auremira** 的 App 记录已创建（ASC id `6848506109`，SKU `aurea-ios-001`）；Bundle ID `com.mingzheyang.aurea` 与 `ios/Runner.xcodeproj` 一致 | ☑ |
| 0.5 | 沙盒账号 | 已建至少一个 Sandbox Tester（建议再备一个未成年人账号测 Ask to Buy） | ☐ |

> 价格背景：Apple 自 2023 年起取消数字价格档位（tier），改为 price point；下表直接给美元价格点，在 ASC 里按金额选即可，不用换算 tier。价格以美国区为准，其余 174 个 storefront 由 Apple 自动换算，本 App 首期只上美国区。

---

## 1. 商品总表（7 个，全部 Non-consumable / 非消耗型）

| 顺序 | Product ID（照抄，不可改） | 类型 | 价格点（USD） | 显示名（en-US） |
|---|---|---|---|---|
| 1 | `aurea.object.tide` | Non-consumable | $2.99 | Tide |
| 2 | `aurea.object.orbit` | Non-consumable | $2.99 | Orbit |
| 3 | `aurea.object.prism` | Non-consumable | $3.99 | Prism |
| 4 | `aurea.object.bloom` | Non-consumable | $3.99 | Bloom |
| 5 | `aurea.object.monolith` | Non-consumable | $4.99 | Monolith |
| 6 | `aurea.object.lattice` | Non-consumable | $4.99 | Lattice |
| 7 | `aurea.object.halo` | Non-consumable | $5.99 | Halo |

**不建商品**：Ember（`aurea.object.ember`）——免费引流款，`objects.json` 中 `sku: null`，`unlockType: free`。给它建内购会导致付费墙逻辑与文案不一致。

**ASC 建档状态（2026-12-17）**：7 个商品已通过 ASC API 全部创建成功（app id `6848506109`），类型 `NON_CONSUMABLE`，均已写入 en-US 名称/描述、美元价格点（2.99/3.99/4.99/5.99）、全 175 区域可用性。当前状态 `MISSING_METADATA`，只差**审核截图**（见 §3）。各商品 ASC 资源 ID 见 §7。

**创建路径**：App Store Connect → Auremira → **In-App Purchases** → `+` → 选 **Non-consumable** → 逐项填 Product ID 与 Display Name → 保存后进入每个商品的 **App Store Localization** 填描述与审核截图 → 最后 **Pricing** 选美元价格点。

---

## 2. 商品描述（逐项照抄 · en-US）

**实测约束（2026-12-17）**：ASC 内购本地化 `description` 字段**硬上限 55 字符**（API 返回 `ENTITY_ERROR.ATTRIBUTE.INVALID.TOO_LONG`，上限 55）。早先的 150+ 字符长文案无法上架，已改用 ≤55 字符的短描述（`tools/asc_products.json` 的 `description`；长文案保留在 `descriptionLong` 仅备查）。

每条第一句来自 `objects.json` 已过审的视觉描述，后半句为"永久解锁"定位；全部避开 luck / fortune / will / predict / heal 等禁用词，不含任何功效暗示。

### 1. aurea.object.tide — Tide — $2.99（55 字符）
> A liquid sphere that never settles. Unlock it for good.

### 2. aurea.object.orbit — Orbit — $2.99（55 字符）
> Concentric rings and moving lights. Unlock it for good.

### 3. aurea.object.prism — Prism — $3.99（54 字符）
> A faceted prism that splits light. Unlock it for good.

### 4. aurea.object.bloom — Bloom — $3.99（54 字符）
> Petals that open with your breath. Unlock it for good.

### 5. aurea.object.monolith — Monolith — $4.99（54 字符）
> A dark slab lit only at the edges. Unlock it for good.

### 6. aurea.object.lattice — Lattice — $4.99（53 字符）
> A cubic lattice with light moving through. Unlock it.

### 7. aurea.object.halo — Halo — $5.99（54 字符）
> A ring of light and the dust inside it. Yours to keep.

**中文释义（仅备查，不提交）**：见 `aurea/tools/asc_products.json` 的 `descriptionZh` 字段。美国区 en-US 本地化只提交上面英文。

---

## 3. 审核截图（每个 SKU 至少 1 张）

**规格**：6.9-inch iPhone 竖屏 `1320×2868` 或 `1290×2796`，PNG/JPEG，sRGB，**无 alpha / 透明通道**（含透明通道会被 Apple 处理出瑕疵）。每个 SKU 建议 2 张：

| 图 | 内容 | 素材来源 |
|---|---|---|
| 图 1 | 付费墙：该灵物的预览 + 名称 + `Unlock · $X.XX` 按钮 | 真机截图（付费墙走 StoreKit 弹层前） |
| 图 2 | 解锁后：该灵物三态动画的 lit 帧 + 收藏架 CURRENT 标记 | 真机截图，或从 `assets/video/<id>_lit.mp4` 取帧 |

**红线**：截图里不得出现"转盘 / 幸运 / 预测 / 财运 / 风水 / 转运"等字样或符号；不得有倒计时、"仅此一次"、虚假限时价；状态栏保持干净（不要真实运营商与低电量）。

> **状态更新（2026-12-18）**：7 张审核截图已用 **iPhone 17 模拟器（iOS 26.4）运行正式版 App** 补齐，存于 `Auremira-ASC内购审核截图/`，每个 SKU 一张付费墙图（1206×2622，RGB 无 alpha、sRGB，名称/价格/可点 Unlock 按钮齐全）。每个内购商品的 App Review 截图**正好只能传一张**，本目录每个 SKU 的文件即对应一张，无需再截。上表"图 1/图 2"为早期建议，实际按 ASC 单图位取付费墙图即可。

---

## 4. 合规红线（审核高风险点）

| 风险 | 做法 | 依据 |
|---|---|---|
| 被判"付费改运" | 商品描述只讲视觉与内容；销售话术为"解锁外观与内容"；不做任何功效暗示 | `Aurea-PRD.md` §风险、`Aurea-前端详细设计.md` §16.4 |
| 诱导性设计 | 付费墙不做倒计时、不做"仅此一次" | 同上 |
| 隐私 | 内购由 Apple 处理，App 无服务器、不收集账户/位置/通讯录/IDFA；隐私政策见 `assets/content/legal_en.json` | 隐私政策文案 |
| 条款一致性 | 商品条款与 App 内 `terms` 一致：不构成医疗/心理/财务/灵性建议，不承诺结果 | `legal_en.json` |
| SKU 与代码一致 | Product ID 必须与 `sku_manifest.json`、`objects.json` 完全一致，错一个字符即 `PRODUCT_NOT_FOUND` | R22 校验规则 |

---

## 5. 录入后核对清单（每建完一个勾一个）

- [x] Product ID 与总表逐字符一致（2026-12-17 ASC API 建档，productId 原样写入）
- [x] 类型选 Non-consumable（`inAppPurchaseType: NON_CONSUMABLE`）
- [x] Display Name 与总表一致
- [x] en-US 描述已写入（≤55 字符短描述，无中文字符）
- [x] 价格点选对美元金额（baseTerritory=USA，2.99 / 3.99 / 4.99 / 5.99）
- [x] 可用性：175 个区域全部勾选，`availableInNewTerritories: true`
- [x] 审核截图 1 张/SKU（✅ 2026-12-18 已出，见 `Auremira-ASC内购审核截图/`，符合第 3 节红线）
- [ ] Reviewed 状态为 Ready to Submit（ASC 内购状态）
- [ ] 沙盒账号实测：购买成功 → 取消静默 → 已购恢复 → Ask to Buy 待批准
- [ ] 重装后 Restore 能恢复；退款后本地权益被移除（对应 `removeEntitlement`）

---

## 6. 复现与自检命令

```bash
cd /Users/Zhuanz/WorkBuddy/2026-12-08-13-48-58/aurea

# 核对三份配置一致 + 描述过禁用词（只读，不写文件）
python3 tools/check_asc_products.py

# 既有门禁
dart run tools/check_content.dart --strict     # 0 blocking / 0 warnings
python3 tools/copy_authoring/precheck.py        # 全部规则通过
```

---

## 7. 当前状态

| 项 | 状态 |
|---|---|
| 商品配置清单与描述 | ✅ 完成（本文 + `tools/asc_products.json`） |
| 禁用词、SKU 一致性与 ≤55 字符自检 | ✅ 见 `tools/check_asc_products.py`（含超长负向测试） |
| Bundle ID `com.mingzheyang.aurea` | ✅ 已建（ASC `3U95YBBN9A`，已带 In-App Purchase 能力） |
| ASC App 记录 | ✅ 已建：**Auremira**，App id `6848506109`，SKU `aurea-ios-001` |
| ASC 7 个内购商品 | ✅ 已通过 API 建档（下表），状态 `MISSING_METADATA` |
| 审核截图 | ✅ 已出 7 张（模拟器真实付费墙，每 SKU 一张，1206×2622 无 alpha sRGB），待上传 ASC |
| 沙盒四路径 | ⬜ 商品转 Ready to Submit 后验证 |

**ASC 内购资源 ID（2026-12-17）**

| Product ID | 显示名 | 价格 | ASC IAP ID |
|---|---|---|---|
| `aurea.object.tide` | Tide | $2.99 | `6848507950` |
| `aurea.object.orbit` | Orbit | $2.99 | `6848508230` |
| `aurea.object.prism` | Prism | $3.99 | `6848508345` |
| `aurea.object.bloom` | Bloom | $3.99 | `6848508347` |
| `aurea.object.monolith` | Monolith | $4.99 | `6848508091` |
| `aurea.object.lattice` | Lattice | $4.99 | `6848508332` |
| `aurea.object.halo` | Halo | $5.99 | `6848508356` |
