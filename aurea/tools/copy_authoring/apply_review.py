#!/usr/bin/env python3
"""应用人工审校修订（2026-12-17）。

逐条列出「原文 → 改后」+ 理由，精确匹配后才写入，避免批量误伤。
同时更新：
- copy_en.json：text / actions / notes / contentVersion / generatedAt
- drafts/*.json：保持出稿源与入库一致

用法：
    python3 tools/copy_authoring/apply_review.py --dry-run
    python3 tools/copy_authoring/apply_review.py
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from precheck import CONTENT, DRAFTS, load_json  # noqa: E402

REVIEW_DATE = "2026-12-17"
OLD_NOTE = "AI 英文出稿 v1（2026-12-14）· 待人工审校"
NEW_NOTE = "AI 英文出稿 v1（2026-12-14）· 人工审校 v1（2026-12-17）通过"

# id -> (原文, 改后, 审校理由)
TEXT_REVISIONS: dict[str, tuple[str, str, str]] = {
    "release.shadow.hushed": (
        "Moving on is claimed, and the checking continues. That is not failure. It is a habit with a long tail.",
        "Saying you have moved on does not stop the checking. That is not failure. It is a habit with a long tail.",
        "「Moving on is claimed」被动语态生硬、施动者不清；改为主动分词结构。",
    ),
    "forgive.shadow.hushed": (
        "Scheduled forgiveness has not taken. Maybe the wound wants attention, not forgiveness.",
        "Scheduled forgiveness has not taken hold. Maybe the wound wants attention, not forgiveness.",
        "「has not taken」缺补语；take hold 才是完整搭配。",
    ),
    "speak.upright.hushed": (
        "Simple sentence, made complicated. Simple would have cost you something, and that is why.",
        "Simple sentence, made complicated. The plain version would have cost you something, and that is why you avoided it.",
        "「Simple」名词化生硬；「and that is why」悬空无补足，补出 avoided it。",
    ),
    "anchor.upright.blunt": (
        "Steady one, and nobody asks how you are.",
        "The steady one, and nobody asks how you are.",
        "「Steady one」缺定冠词；补 The 使名词短语完整。",
    ),
    "anchor.shadow.hushed": (
        "So good at holding on that nobody has learned to hold you. That is a cost, and it is invisible from outside.",
        "So good at holding on that nobody has learned to hold you. That is a cost, and it is invisible from the outside.",
        "「from outside」缺定冠词；改为 from the outside。",
    ),
    "tether.upright.hushed": (
        "Being connected is not the same as being held, though the two feel identical from inside.",
        "Being connected is not the same as being held, though the two feel identical from the inside.",
        "同上，from the inside 为地道搭配。",
    ),
    "room.shadow.hushed": (
        "So good at making room that you have forgotten you are allowed to take up some.",
        "So good at making room that you have forgotten you are allowed to take up some space.",
        "「take up some」缺宾语；补 space 使语义落地。",
    ),
    "break.upright.blunt": (
        "It broke, and you are still standing. That is the whole news.",
        "It broke, and you are still standing. That is the whole story.",
        "「the whole news」非地道搭配；that is the whole story 为固定说法。",
    ),
    "ground.shadow.blunt": (
        "Stability, or a year without moving. Hard to tell from inside.",
        "Stability, or a year without moving. Hard to tell from the inside.",
        "同 from the inside，补定冠词。",
    ),
    "clarity.upright.hushed": (
        "Doubt has been decorating an answer that arrived a while ago. It asks something of you, and that is why you hesitate.",
        "Doubt has been decorating an answer that arrived a while ago. The answer asks something of you, and that is why you hesitate.",
        "「It」指代不明（doubt 还是 answer）；改为 The answer 消除歧义。",
    ),
}

# cardId -> (原行动建议, 改后, 理由)；该卡 6 条 copy 共用同一组 actions
ACTION_REVISIONS: dict[str, tuple[str, str, str]] = {
    "ask": (
        "Ask one person for one specific thing.",
        "Tell one person exactly what you need from them.",
        "与 reach 卡行动建议几乎重复，且与本卡主文案「ask for one specific thing」雷同；改写区分。",
    ),
    "mirror": (
        "Notice whose approval you were actually chasing.",
        "Notice what you judge in them, and ask where you learned it.",
        "与 glow 卡「Notice whose approval…」重复；本条改回 mirror 的投射主题。",
    ),
    "wait": (
        "Give it a date. If nothing has moved by then, move yourself.",
        "Write the date down, where you can see it.",
        "与本卡 shadow.bright 主文案「If nothing has moved…move yourself」近乎复述；改为独立动作。",
    ),
}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    path = CONTENT / "copy_en.json"
    doc = load_json(path)
    copies = {c["id"]: c for c in doc["copies"]}

    changes: list[str] = []

    # 主文案：精确匹配原文
    for cid, (old, new, why) in TEXT_REVISIONS.items():
        c = copies.get(cid)
        if c is None:
            print(f"ERROR 缺少条目 {cid}")
            return 1
        if c["text"] == new:
            continue  # 幂等：已应用
        if c["text"] != old:
            print(f"ERROR {cid} 原文不匹配\n  期望: {old}\n  实际: {c['text']}")
            return 1
        c["text"] = new
        changes.append(f"[text] {cid}\n  - {old}\n  + {new}\n  · {why}")

    # 行动建议：按 cardId 更新全部 6 条 copy
    text_count = len(changes)  # 主文案变更已先于行动建议记入 changes
    action_count = 0
    for card_id, (old, new, why) in ACTION_REVISIONS.items():
        matched = 0
        changed = False
        for c in doc["copies"]:
            if c["cardId"] != card_id:
                continue
            if new in c["actions"]:
                matched += 1
                continue
            if old not in c["actions"]:
                print(f"ERROR {c['id']} 行动建议原文不匹配")
                return 1
            c["actions"] = [new if a == old else a for a in c["actions"]]
            matched += 1
            changed = True
        if matched != 6:
            print(f"ERROR {card_id} 匹配到 {matched} 条 copy（应为 6）")
            return 1
        if changed:
            action_count += 1
            changes.append(f"[action] {card_id}（6 条共用）\n  - {old}\n  + {new}\n  · {why}")

    # notes：仅新稿，标为审校通过
    note_count = 0
    for c in doc["copies"]:
        if c.get("notes") == OLD_NOTE:
            c["notes"] = NEW_NOTE
            note_count += 1

    # 仅当文案实质变化时才 bump contentVersion（A/B 聚合键需区分前后两批）
    old_ver = doc.get("contentVersion")
    has_change = bool(changes) or note_count > 0
    if has_change:
        new_ver = old_ver + 1
        doc["contentVersion"] = new_ver
        doc["generatedAt"] = REVIEW_DATE
    else:
        new_ver = old_ver

    print(
        f"审校修订 {text_count} 条主文案 + {action_count} 条行动建议；"
        f"notes 更新 {note_count} 条"
    )
    if has_change:
        print(f"contentVersion {old_ver} → {new_ver}；generatedAt → {REVIEW_DATE}")
    else:
        print(f"无实质变更；contentVersion 保持 {old_ver}，generatedAt 保持 {doc.get('generatedAt')}")
    print()
    for c in changes:
        print(c)

    if args.dry_run:
        print("\n[dry-run] 未写入文件")
        return 0

    # 同步草稿源（dry-run 不落盘）
    for cid, (old, new, _) in TEXT_REVISIONS.items():
        card_id, orientation, register = cid.split(".")
        cat = None
        for p in DRAFTS.glob("*.json"):
            d = load_json(p)
            if card_id in d.get("cards", {}):
                cat = p
                break
        if cat is None:
            print(f"WARN 草稿源未找到 {card_id}")
            continue
        d = load_json(cat)
        slot = d["cards"][card_id]["texts"][orientation]
        if slot[register] == old or slot[register] == new:
            slot[register] = new
            cat.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    for card_id, (old, new, _) in ACTION_REVISIONS.items():
        for p in DRAFTS.glob("*.json"):
            d = load_json(p)
            if card_id not in d.get("cards", {}):
                continue
            acts = d["cards"][card_id]["actions"]
            d["cards"][card_id]["actions"] = [new if a == old else a for a in acts]
            p.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"\n已写入 {path} 与 drafts/*.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
