#!/usr/bin/env python3
"""出稿编辑质检（对应《Aurea-文案体系》§8 第 8–13 项里可脚本化的部分）。

1. 寄存器句长是否落在体系给定区间（blunt 8–14 / hushed 12–20 / bright 8–15）
2. 近似重复（词集合 Jaccard ≥ 0.6）——R06 只查完全相同，语义重复它查不出来
3. 过度指责（you always / you never / you always do this）
4. 疑问句（体系要求断言式陈述句）
5. 行动建议是否与同卡主文案高度重叠

用法：python3 tools/copy_authoring/audit.py
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from precheck import CONTENT, count_words, load_drafts, load_json, merge_copies  # noqa: E402

REGISTER_RANGE = {"blunt": (8, 14), "hushed": (12, 20), "bright": (8, 15)}
BLAME = re.compile(r"\byou always\b|\byou never\b", re.IGNORECASE)


def tokens(text: str) -> set[str]:
    return {w for w in re.findall(r"[a-z']+", text.lower()) if len(w) > 2}


def jaccard(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    return len(a & b) / len(a | b)


def main() -> int:
    doc = load_json(CONTENT / "copy_en.json")
    drafts = load_drafts()
    merged, _, _ = merge_copies(doc["copies"], drafts, "2026-12-14")
    active = [c for c in merged if c.get("status") == "active"]

    print("== 寄存器句长 ==")
    for register, (lo, hi) in REGISTER_RANGE.items():
        items = [c for c in active if c["register"] == register]
        counts = [count_words(c["text"]) for c in items]
        outliers = [
            (c["id"], count_words(c["text"]))
            for c in items
            if not lo <= count_words(c["text"]) <= hi
        ]
        print(
            f"  {register:7s} n={len(items):3d} 词数 {min(counts)}–{max(counts)}"
            f" 均值 {sum(counts)/len(counts):.1f} 区间外 {len(outliers)} 条"
        )
        for cid, n in outliers:
            print(f"      - {cid}: {n} 词")

    print("\n== 近似重复（Jaccard ≥ 0.6）==")
    pairs = []
    for i, a in enumerate(active):
        ta = tokens(a["text"])
        for b in active[i + 1 :]:
            score = jaccard(ta, tokens(b["text"]))
            if score >= 0.6:
                pairs.append((score, a["id"], b["id"]))
    if not pairs:
        print("  无")
    for score, a, b in sorted(pairs, reverse=True)[:20]:
        print(f"  {score:.2f}  {a}  ↔  {b}")

    print("\n== 过度指责 / 疑问句 ==")
    issues = 0
    for c in active:
        if BLAME.search(c["text"]):
            print(f"  [指责] {c['id']}: {c['text']}")
            issues += 1
        if "?" in c["text"]:
            print(f"  [疑问] {c['id']}: {c['text']}")
            issues += 1
        for action in c.get("actions", []):
            if BLAME.search(action) or "?" in action:
                print(f"  [行动建议] {c['id']}: {action}")
                issues += 1
    if issues == 0:
        print("  无")

    print("\n== 行动建议与同卡主文案重叠（Jaccard ≥ 0.7）==")
    overlap = 0
    for c in active:
        ta = tokens(c["text"])
        for action in c.get("actions", []):
            score = jaccard(ta, tokens(action))
            if score >= 0.7:
                print(f"  {score:.2f}  {c['id']}: {action}")
                overlap += 1
    if overlap == 0:
        print("  无")

    return 0


if __name__ == "__main__":
    sys.exit(main())
