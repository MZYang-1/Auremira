#!/usr/bin/env python3
"""核对 ASC 内购配置与工程内 SKU/对象的一致性，并对商品描述做禁用词检查。

只读脚本：不写任何文件。用途见 Aurea-ASC商品上架清单-v1.md §6。

检查项：
  1. asc_products.json 的 Product ID 集合 == sku_manifest.json 的 skus
  2. 每个 Product ID 在 objects.json 中存在，且 unlockType=paid、sku 一致
  3. 每个 Product ID 与 objects.json 的显示名、价格点一致
  4. displayName / priceUSD / objectId / sortOrder 与 objects.json 对齐
  5. 英文描述不含 tools/wordlists/ 下任何禁用词组（整词匹配，allowlist 豁免）
  6. 英文描述为纯 ASCII 可见字符（en-US 本地化不得混入中文）
  7. 英文描述 ≤ 55 字符（ASC 内购本地化 description 字段硬上限，2026-12-17 实测）
  8. 英文描述含解锁定位（unlock / yours to keep），防止被改成功效话术
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASC = ROOT / "tools" / "asc_products.json"
OBJECTS = ROOT / "assets" / "content" / "objects.json"
MANIFEST = ROOT / "tools" / "sku_manifest.json"
WORDLISTS = ROOT / "tools" / "wordlists"
ALLOWLIST = WORDLISTS / "allowlist.txt"

errors: list[str] = []
warnings: list[str] = []


def load(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001 - 脚本要给清晰原因
        errors.append(f"读取 {path.name} 失败：{exc}")
        return None


def check() -> int:
    asc = load(ASC)
    objects_doc = load(OBJECTS)
    manifest = load(MANIFEST)
    if asc is None or objects_doc is None or manifest is None:
        return 1

    products = asc.get("products", [])
    by_id = {p.get("productId"): p for p in products}
    obj_by_sku = {o.get("sku"): o for o in objects_doc.get("objects", []) if o.get("sku")}
    manifest_skus = set(manifest.get("skus", []))

    # 1. 三方 SKU 集合一致
    asc_ids = set(by_id)
    if asc_ids != manifest_skus:
        errors.append(f"ASC 与 sku_manifest 不一致：仅 ASC={sorted(asc_ids - manifest_skus)}，仅 manifest={sorted(manifest_skus - asc_ids)}")
    if asc_ids != set(obj_by_sku):
        errors.append(f"ASC 与 objects.json 付费 SKU 不一致：仅 ASC={sorted(asc_ids - set(obj_by_sku))}，仅 objects={sorted(set(obj_by_sku) - asc_ids)}")

    # 2-4. 逐项对齐
    for pid in sorted(asc_ids):
        p = by_id[pid]
        o = obj_by_sku.get(pid)
        if o is None:
            continue
        if o.get("unlockType") != "paid":
            errors.append(f"{pid}: objects.json unlockType={o.get('unlockType')!r}，付费商品应为 paid")
        if p.get("objectId") != o.get("id"):
            errors.append(f"{pid}: objectId={p.get('objectId')!r} 与 objects.json id={o.get('id')!r} 不一致")
        if p.get("displayName") != o.get("name"):
            errors.append(f"{pid}: displayName={p.get('displayName')!r} 与 objects.json name={o.get('name')!r} 不一致")
        if p.get("priceUSD") != o.get("priceTier", "").replace("$", ""):
            errors.append(
                f"{p.get('priceUSD')} 与 {p.get('productId')}价格不一致："
                f"objects.json={o.get('priceTier')}"
            )
        if p.get("sortOrder") != o.get("sortOrder"):
            errors.append(f"{p.get('productId')} 排序不一致：ASC={p.get('sortOrder')} / objects={o.get('sortOrder')}")

    # 5. 描述禁用词检查
    allow = set()
    if ALLOWLIST.exists():
        allow = {line.strip().lower() for line in ALLOWLIST.read_text(encoding="utf-8").splitlines() if line.strip()}

    banned: list[tuple[str, str]] = []
    for f in sorted(WORDLISTS.glob("banned_*.txt")):
        for line in f.read_text(encoding="utf-8").splitlines():
            term = line.strip().lower()
            if term and term not in allow:
                banned.append((f.name, term))

    for p in products:
        pid = p.get("productId", "<unknown>")
        text = p.get("description", "")
        low = text.lower()
        # en-US 本地化必须是纯 ASCII 可见字符
        if any(ord(ch) > 127 for ch in text):
            errors.append(f"{pid} 英文描述含非 ASCII 字符（中文不得提交 en-US）")
        for name, phrase in banned:
            if re.search(r"(?<![a-z])" + re.escape(phrase) + r"(?![a-z])", low):
                errors.append(f"{pid} 描述命中禁用词 [{name}]: {phrase!r}")
        # ASC 内购本地化 description 硬上限 55 字符
        if len(text) > 55:
            errors.append(f"{pid} 描述 {len(text)} 字符，超过 ASC 上限 55")
        # 解锁定位必须存在（防止有人改成功效话术）
        if "unlock" not in low and "yours to keep" not in low:
            warnings.append(f"{pid} 描述缺少解锁定位（unlock / yours to keep），请确认是否为有意的改写")

    return 0 if not errors else 1


if __name__ == "__main__":
    code = check()
    product_count = len(json.loads(ASC.read_text(encoding="utf-8")).get("products", []))
    print(f"asc_products：{product_count} 个商品")
    for w in warnings:
        print(f"WARN  {w}")
    for e in errors:
        print(f"ERROR {e}")
    if errors:
        print(f"\n失败：{len(errors)} 项错误")
        sys.exit(1)
    print(f"通过：SKU 三方一致、显示名/价格对齐、描述 ≤55 字符且过禁用词（{len(warnings)} 警告）")
    sys.exit(0)
