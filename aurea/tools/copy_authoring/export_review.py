#!/usr/bin/env python3
"""导出人工审校版 Markdown（按牌分组，含张力、寄存器、词数、行动建议）。

用法：python3 tools/copy_authoring/export_review.py [输出路径]
默认输出到仓库上一级：../Aurea-文案出稿-v1-审校版.md
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from precheck import CONTENT, count_words, load_drafts, load_json  # noqa: E402

SAMPLE_NOTE = "样稿"


def main() -> int:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[3] / "Aurea-文案出稿-v1-审校版.md"
    deck = load_json(CONTENT / "deck.json")
    doc = load_json(CONTENT / "copy_en.json")
    drafts = load_drafts()
    copies = {c["id"]: c for c in doc["copies"]}

    lines: list[str] = []
    lines.append("# Aurea 文案出稿 v1 · 审校版\n")
    lines.append(f"**日期**：{doc.get('generatedAt')}　**contentVersion**：{doc.get('contentVersion')}")
    lines.append("**范围**：288 条 active 文案（272 条本轮新出稿 + 16 条已审样稿）")
    lines.append("**用法**：逐条审校；改完直接改 `assets/content/copy_en.json`，或改 `tools/copy_authoring/drafts/*.json` 后重跑 `merge.py`。")
    lines.append("**标记**：标「样稿」的 16 条是《文案体系 v0.1》§5 已审样稿，本轮未改动。\n")

    total_new = 0
    for card in deck["cards"]:
        cid = card["id"]
        draft = drafts.get(cid, {})
        lines.append(f"\n---\n\n## {card['name']}（`{cid}` · {card['category']}）\n")
        tension = draft.get("tension")
        if tension:
            lines.append(f"**核心张力**：{tension}\n")
        lines.append("| 朝向 | 寄存器 | 文案 | 词数 | 来源 |")
        lines.append("|---|---|---|---|---|")
        for orientation in ("upright", "shadow"):
            for register in ("blunt", "hushed", "bright"):
                key = f"{cid}.{orientation}.{register}"
                copy = copies.get(key)
                if not copy:
                    continue
                source = SAMPLE_NOTE if SAMPLE_NOTE in (copy.get("notes") or "") else "新稿"
                if source == "新稿":
                    total_new += 1
                lines.append(
                    f"| {orientation} | {register} | {copy['text']} | {count_words(copy['text'])} | {source} |"
                )
        actions = copies[f"{cid}.upright.blunt"]["actions"]
        lines.append("\n**行动建议**（本卡 6 条共用）")
        for action in actions:
            lines.append(f"- {action}")

    lines.append(f"\n---\n\n**合计**：新稿 {total_new} 条，样稿 {288 - total_new} 条。")
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"已写入 {out}（新稿 {total_new} 条）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
