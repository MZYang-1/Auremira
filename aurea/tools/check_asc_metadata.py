#!/usr/bin/env python3
"""核对 App Store 审核信息（asc_metadata.json）：长度上限 + 禁用词 + 关键词规范。

只读脚本：不写任何文件。用途见 Auremira-ASC审核信息清单-v1.md §7。

检查项：
  1. 字段长度不超过 ASC 上限（name/subtitle 30、promotional 170、description 4000、keywords 100）
  2. 所有对外文案不含 tools/wordlists/ 下禁用词（整词匹配，allowlist 豁免）
  3. keywords：逗号分隔、无空格、无重复、不重复 App 名/副标题里的词、全小写 ASCII
  4. 描述包含反思工具定位句，且含 "reflection" 定位
  5. 必填 URL 非空（supportUrl / privacyPolicyUrl），否则 warning
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
META = ROOT / "tools" / "asc_metadata.json"
WORDLISTS = ROOT / "tools" / "wordlists"
ALLOWLIST = WORDLISTS / "allowlist.txt"

errors: list[str] = []
warnings: list[str] = []


def load(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        errors.append(f"读取 {path.name} 失败：{exc}")
        return None


def check() -> int:
    meta = load(META)
    if meta is None:
        return 1

    limits = meta.get("limits", {})
    info = meta.get("appInfo", {})
    ver = meta.get("version", {})
    review = meta.get("review", {})

    fields = {
        "appName": info.get("appName", ""),
        "subtitle": info.get("subtitle", ""),
        "promotionalText": ver.get("promotionalText", ""),
        "description": ver.get("description", ""),
        "keywords": ver.get("keywords", ""),
        "whatsNew": ver.get("whatsNew", ""),
        "reviewNotes": review.get("notes", ""),
    }

    # 1. 长度
    for key, text in fields.items():
        if key == "reviewNotes":
            continue
        limit = limits.get(key)
        if limit is not None and len(text) > limit:
            errors.append(f"{key} 长度 {len(text)} 超过上限 {limit}")
        if limit is not None:
            print(f"  {key:16s} {len(text):4d} / {limit}")

    # 2. 禁用词
    allow = set()
    if ALLOWLIST.exists():
        allow = {line.strip().lower() for line in ALLOWLIST.read_text(encoding="utf-8").splitlines() if line.strip()}
    banned: list[tuple[str, str]] = []
    for f in sorted(WORDLISTS.glob("banned_*.txt")):
        for line in f.read_text(encoding="utf-8").splitlines():
            term = line.strip().lower()
            if term and term not in allow:
                banned.append((f.name, term))

    for key, text in fields.items():
        low = text.lower()
        if any(ord(ch) > 127 for ch in text) and key in ("appName", "subtitle", "keywords", "promotionalText"):
            errors.append(f"{key} 含非 ASCII 字符（en-US 字段不得混入中文）")
        for name, phrase in banned:
            if re.search(r"(?<![a-z])" + re.escape(phrase) + r"(?![a-z])", low):
                errors.append(f"{key} 命中禁用词 [{name}]: {phrase!r}")

    # 3. keywords 规范
    kw = fields["keywords"]
    if any(ch == " " for ch in kw):
        errors.append("keywords 不得含空格（Apple 按逗号分隔，空格浪费字符）")
    terms = [t for t in kw.split(",") if t]
    if len(terms) != len(set(terms)):
        errors.append("keywords 有重复词")
    name_words = set(re.findall(r"[a-z]+", (fields["appName"] + " " + fields["subtitle"]).lower()))
    for t in terms:
        if t != t.lower():
            errors.append(f"keywords 词 {t!r} 含大写（应小写）")
        for w in re.findall(r"[a-z]+", t.lower()):
            if w in name_words:
                errors.append(f"keywords 词 {t!r} 与 App 名/副标题重复（{w!r}），浪费字符")

    # 4. 定位句
    desc = fields["description"].lower()
    if "tool for reflection" not in desc:
        errors.append("description 缺少反思工具定位句（tool for reflection）")
    if "not a substitute for professional advice" not in desc:
        warnings.append("description 缺少免责声明句（not a substitute for professional advice）")

    # 5. URL
    for k in ("supportUrl", "privacyPolicyUrl"):
        if not ver.get(k):
            warnings.append(f"version.{k} 为空（提审必填，待托管方式确定后回填）")
        elif not str(ver.get(k)).startswith("https://"):
            errors.append(f"version.{k} 不是 https 链接")

    return 0 if not errors else 1


if __name__ == "__main__":
    code = check()
    for w in warnings:
        print(f"WARN  {w}")
    for e in errors:
        print(f"ERROR {e}")
    if errors:
        print(f"\n失败：{len(errors)} 项错误")
        sys.exit(1)
    print(f"\n通过：长度上限内、无禁用词、keywords 合规（{len(warnings)} 警告）")
    sys.exit(0)
