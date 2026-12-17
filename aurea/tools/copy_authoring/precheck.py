#!/usr/bin/env python3
"""文案出稿预检台。

复刻 `tools/checker/content_checker.dart` 的硬规则与软规则，用于出稿阶段快速迭代：

- R04 行动建议 3 条互异、不得等于主文案
- R06 主文案全局唯一、copyId 唯一
- R07 主文案 4–25 词、行动建议 3–20 词
- R08 主文案 ≤140 字符、行动建议 ≤90 字符、不得换行
- R09 禁感叹号 / emoji / 全大写句子
- R10 禁用词（tools/wordlists/*.txt，词边界、不区分大小写、带 allowlist）
- R11 开头词（按类别、排序后前 10 条内不得重复）
- R12 类别词数标准差 ≥3、四类句型齐全
- R24 占位内容清零

用法：
    python3 tools/copy_authoring/precheck.py            # 预检草稿（不写文件）
    python3 tools/copy_authoring/precheck.py --stats    # 额外输出分布统计

合并入库用 `merge.py`（本脚本只读，不改 copy_en.json）。
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "assets" / "content"
WORDLISTS = ROOT / "tools" / "wordlists"
DRAFTS = Path(__file__).resolve().parent / "drafts"

ORIENTATIONS = ("shadow", "upright")
REGISTERS = ("blunt", "bright", "hushed")

# ---------------------------------------------------------------- 规则实现


def count_words(text: str) -> int:
    trimmed = text.strip()
    if not trimmed:
        return 0
    return sum(1 for w in re.split(r"\s+", trimmed) if re.search(r"[A-Za-z0-9]", w))


def first_word(text: str) -> str:
    trimmed = text.strip()
    if not trimmed:
        return ""
    return re.split(r"\s+", trimmed)[0].lower()


def sentence_type(text: str) -> str:
    lower = text.lower()
    if re.search(r"\b(if|when|unless|until|once)\b", lower):
        return "conditional"
    if re.search(r"\b(but|though|although|instead|yet|while)\b", lower):
        return "contrast"
    if re.search(r"\b(not|never|no|nothing|neither|without|don't|do not)\b", lower):
        return "negation"
    return "statement"


def std_dev(values: list[int]) -> float:
    if len(values) < 2:
        return 0.0
    mean = sum(values) / len(values)
    return math.sqrt(sum((v - mean) ** 2 for v in values) / len(values))


class Banned:
    def __init__(self) -> None:
        self.by_category: dict[str, list[str]] = {}
        self.allow: set[str] = set()
        for name, filename in {
            "predict": "banned_predict.txt",
            "promise": "banned_promise.txt",
            "clinical": "banned_clinical.txt",
            "divination": "banned_divination.txt",
            "religion": "banned_religion.txt",
            "pressure": "banned_pressure.txt",
        }.items():
            path = WORDLISTS / filename
            self.by_category[name] = [
                line.strip()
                for line in path.read_text(encoding="utf-8").splitlines()
                if line.strip() and not line.strip().startswith("#")
            ]
        allow_path = WORDLISTS / "allowlist.txt"
        if allow_path.exists():
            for line in allow_path.read_text(encoding="utf-8").splitlines():
                line = line.strip()
                if line and not line.startswith("#"):
                    self.allow.add(line.split("|")[0].strip().lower())

    def scan(self, text: str) -> list[str]:
        hits: list[str] = []
        for category, words in self.by_category.items():
            for word in words:
                if word.lower() in self.allow:
                    continue
                if re.search(rf"\b{re.escape(word)}\b", text, flags=re.IGNORECASE):
                    hits.append(f'"{word}" ({category})')
        return hits


def punctuation_problems(text: str) -> list[str]:
    problems: list[str] = []
    if "!" in text:
        problems.append("含感叹号")
    if re.search(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\uFE0F]", text):
        problems.append("含 emoji")
    for sentence in re.split(r"[.!?]", text):
        letters = re.sub(r"[^A-Za-z]", "", sentence)
        if len(letters) >= 3 and letters == letters.upper():
            problems.append(f"含全大写句子：{sentence.strip()}")
            break
    return problems


# ---------------------------------------------------------------- 数据装载


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def load_drafts() -> dict[str, dict]:
    cards: dict[str, dict] = {}
    if not DRAFTS.exists():
        return cards
    for path in sorted(DRAFTS.glob("*.json")):
        data = load_json(path)
        for card_id, entry in data.get("cards", {}).items():
            if card_id in cards:
                raise SystemExit(f"草稿重复定义卡牌：{card_id}（{path.name}）")
            cards[card_id] = entry
    return cards


def merge_copies(copies: list[dict], drafts: dict[str, dict], date: str):
    """只填占位条目；已审样稿（notes 无 PLACEHOLDER）一律不动。"""
    used: set[str] = set()
    skipped: list[str] = []
    merged = json.loads(json.dumps(copies))
    for copy in merged:
        cid = copy["id"]
        is_placeholder = "PLACEHOLDER" in (copy.get("notes") or "").upper()
        card = drafts.get(copy["cardId"])
        if card is None:
            if is_placeholder:
                skipped.append(f"{cid}（草稿缺卡牌）")
            continue
        text = card.get("texts", {}).get(copy["orientation"], {}).get(copy["register"])
        if text is None:
            if is_placeholder:
                skipped.append(f"{cid}（草稿缺该寄存器）")
            continue
        if not is_placeholder:
            # 已审样稿或已入库新稿：草稿一概不覆盖，属预期行为，不算待处理项。
            continue
        used.add(cid)
        copy["text"] = text
        copy["actions"] = list(card["actions"])
        copy["notes"] = f"AI 英文出稿 v1（{date}）· 待人工审校"
    return merged, used, skipped


# ---------------------------------------------------------------- 检查


def check(merged: list[dict], cards: dict[str, dict], banned: Banned):
    blocks: list[tuple[str, str, str]] = []
    warns: list[tuple[str, str, str]] = []

    def block(rule: str, cid: str, detail: str) -> None:
        blocks.append((rule, cid, detail))

    def warn(rule: str, cid: str, detail: str) -> None:
        warns.append((rule, cid, detail))

    # R06 唯一性
    text_owner: dict[str, str] = {}
    id_count: dict[str, int] = {}
    for c in merged:
        id_count[c["id"]] = id_count.get(c["id"], 0) + 1
        normalized = c["text"].strip().lower()
        existing = text_owner.get(normalized)
        if existing and existing != c["id"]:
            block("R06", c["id"], f"文案与 {existing} 完全相同")
        else:
            text_owner[normalized] = c["id"]
    for cid, count in id_count.items():
        if count > 1:
            block("R06", cid, f"copyId 重复 {count} 次")

    for c in merged:
        cid = c["id"]
        text = c["text"]
        actions = c.get("actions") or []

        # R04
        if len(actions) != 3:
            block("R04", cid, f"行动建议 {len(actions)} 条（必须 3 条）")
        else:
            normalized = [a.strip().lower() for a in actions]
            if len(set(normalized)) != 3:
                block("R04", cid, "3 条行动建议必须互不相同")
            if text.strip().lower() in normalized:
                block("R04", cid, "行动建议不得与主文案相同")

        # R07 / R08 主文案
        words = count_words(text)
        if not 4 <= words <= 25:
            block("R07", cid, f"主文案 {words} 词（允许 4–25）")
        if len(text) > 140:
            block("R08", cid, f"主文案 {len(text)} 字符（上限 140）")
        if re.search(r"[\n\r]", text):
            block("R08", cid, "主文案含换行")
        for problem in punctuation_problems(text):
            block("R09", cid, f"主文案{problem}")
        for hit in banned.scan(text):
            block("R10", cid, f"主文案命中 {hit}")

        # R07 / R08 行动建议
        for action in actions:
            awords = count_words(action)
            if not 3 <= awords <= 20:
                block("R07", cid, f"行动建议 {awords} 词（允许 3–20）：{action}")
            if len(action) > 90:
                block("R08", cid, f"行动建议 {len(action)} 字符（上限 90）：{action}")
            if re.search(r"[\n\r]", action):
                block("R08", cid, f"行动建议含换行：{action}")
            for problem in punctuation_problems(action):
                block("R09", cid, f"行动建议{problem}：{action}")
            for hit in banned.scan(action):
                block("R10", cid, f"行动建议命中 {hit}：{action}")

    # R11 / R12（按类别，active，排序后）
    active = [c for c in merged if c.get("status") == "active"]
    by_category: dict[str, list[dict]] = {}
    for c in active:
        card = cards.get(c["cardId"])
        if card is None:
            continue
        by_category.setdefault(card["category"], []).append(c)

    stats: dict[str, dict] = {}
    for category, items in by_category.items():
        items.sort(key=lambda c: c["id"])
        r11_hits = 0
        for i, c in enumerate(items):
            fw = first_word(c["text"])
            if not fw:
                continue
            # 第二人称是品牌硬约束（《文案体系》§4），豁免 you 开头。
            if fw == "you":
                continue
            start = max(0, i - 10)
            used = sum(1 for j in range(start, i) if first_word(items[j]["text"]) == fw)
            if used:
                r11_hits += 1
                warn("R11", c["id"], f'开头词 "{fw}" 在本类别前 10 条中出现 {used} 次')
        counts = [count_words(c["text"]) for c in items]
        sd = std_dev(counts)
        if sd < 3:
            warn("R12", category, f"词数标准差 {sd:.2f}（要求 ≥3）")
        types: dict[str, int] = {}
        for c in items:
            t = sentence_type(c["text"])
            types[t] = types.get(t, 0) + 1
        for t in ("statement", "negation", "conditional", "contrast"):
            if types.get(t, 0) == 0:
                warn("R12", category, f"缺少句型：{t}")
        stats[category] = {
            "n": len(items),
            "words_min": min(counts),
            "words_max": max(counts),
            "words_mean": round(sum(counts) / len(counts), 1),
            "std": round(sd, 2),
            "types": types,
            "r11": r11_hits,
            "you_openers": sum(1 for c in items if first_word(c["text"]) == "you"),
        }

    # R24
    placeholders = [c["id"] for c in merged if "PLACEHOLDER" in (c.get("notes") or "").upper()]
    if placeholders:
        warn("R24", "-", f"{len(placeholders)} 条仍是占位（示例：{', '.join(placeholders[:5])}）")

    return blocks, warns, stats, placeholders


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--stats", action="store_true", help="输出分布统计")
    parser.add_argument("--date", default="2026-12-14", help="写入 notes 的出稿日期")
    args = parser.parse_args()

    deck = load_json(CONTENT / "deck.json")
    cards = {c["id"]: c for c in deck["cards"]}
    copy_doc = load_json(CONTENT / "copy_en.json")
    drafts = load_drafts()
    banned = Banned()

    merged, used, skipped = merge_copies(copy_doc["copies"], drafts, args.date)
    blocks, warns, stats, placeholders = check(merged, cards, banned)

    print(f"草稿卡牌：{len(drafts)} 张；本次填充：{len(used)} 条；仍为占位：{len(placeholders)} 条")
    if skipped:
        print("\n未填充（需处理）：")
        for item in skipped:
            print(f"  - {item}")

    if args.stats:
        print("\n类别分布：")
        for category, s in sorted(stats.items()):
            print(
                f"  {category:9s} n={s['n']:3d} 词数 {s['words_min']}–{s['words_max']}"
                f" 均值 {s['words_mean']} 标准差 {s['std']}"
                f" 句型 {s['types']} R11={s['r11']} you开头={s['you_openers']}"
            )

    if blocks:
        print(f"\nBLOCK {len(blocks)} 条：")
        for rule, cid, detail in blocks:
            print(f"  [{rule}] {cid}: {detail}")
    if warns:
        print(f"\nWARN {len(warns)} 条：")
        for rule, cid, detail in warns:
            print(f"  [{rule}] {cid}: {detail}")

    if not blocks and not warns:
        print("\n全部规则通过（预检口径与 content_checker 对齐）。")
    return 1 if blocks else 0


if __name__ == "__main__":
    sys.exit(main())
