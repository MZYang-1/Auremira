#!/usr/bin/env python3
"""把草稿合并进 `assets/content/copy_en.json`。

规则：
- 只替换占位条目（notes 含 PLACEHOLDER）；已审样稿一律不动。
- 草稿缺失的占位条目保持原样，脚本会列出并以非零码退出。
- `contentVersion` 默认 +1（文案内容发生实质变化，A/B 聚合键需要区分前后两批），
  `--no-bump` 可关闭；`generatedAt` 更新为合并日期。

用法：
    python3 tools/copy_authoring/merge.py --dry-run
    python3 tools/copy_authoring/merge.py --date 2026-12-14
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from precheck import CONTENT, load_drafts, load_json, merge_copies  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--date", default="2026-12-14", help="出稿日期（写入 notes 与 generatedAt）")
    parser.add_argument("--dry-run", action="store_true", help="只报告，不写文件")
    parser.add_argument("--no-bump", action="store_true", help="不递增 contentVersion")
    args = parser.parse_args()

    path = CONTENT / "copy_en.json"
    doc = load_json(path)
    drafts = load_drafts()

    merged, used, skipped = merge_copies(doc["copies"], drafts, args.date)
    remaining = [
        c["id"] for c in merged if "PLACEHOLDER" in (c.get("notes") or "").upper()
    ]

    print(f"草稿卡牌 {len(drafts)} 张；填充 {len(used)} 条；剩余占位 {len(remaining)} 条")
    if skipped:
        print("未填充：")
        for item in skipped:
            print(f"  - {item}")
    if remaining:
        print("仍有占位，未写入：")
        for cid in remaining[:20]:
            print(f"  - {cid}")
        return 1

    old_version = doc.get("contentVersion")
    new_version = old_version if args.no_bump else old_version + 1
    doc["copies"] = merged
    doc["contentVersion"] = new_version
    doc["generatedAt"] = args.date

    if args.dry_run:
        print(f"[dry-run] contentVersion {old_version} → {new_version}；generatedAt → {args.date}")
        return 0

    path.write_text(
        json.dumps(doc, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"已写入 {path}")
    print(f"contentVersion {old_version} → {new_version}；generatedAt → {args.date}")
    print("下一步：dart run tools/check_content.dart --strict")
    return 0


if __name__ == "__main__":
    sys.exit(main())
