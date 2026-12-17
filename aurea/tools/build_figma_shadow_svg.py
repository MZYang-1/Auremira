#!/usr/bin/env python3
"""把 48 张 Shadow 位图打包成 Figma 可导入的 SVG（48 个画板网格）。

Figma 的 .fig 是专有二进制格式、无写入 API，无法由代码直接生成。
但 Figma 支持导入 SVG：本脚本生成的 SVG 含 48 个带名称的画板（<g id>），
每个画板嵌入一张 Shadow PNG（base64）。在 Figma 中
  File → Import → 选择本 SVG
即可得到 48 个画板，每张图是可继续编辑的位图图层，画板名为牌 id。

用法：python3 tools/build_figma_shadow_svg.py [--out Aurea-Shadow-48.svg]
"""
import argparse
import base64
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHADOW = os.path.join(ROOT, "..", "Aurea-Figma交付", "Shadow-PNG")
DECK = os.path.join(ROOT, "assets", "content", "deck.json")

CARD_W, CARD_H = 780, 1170
GAP = 60
LABEL_H = 90
COLS = 6
PAD = 80


def esc(s: str) -> str:
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "..", "Aurea-Shadow-48.svg"))
    args = ap.parse_args()

    deck = json.load(open(DECK, encoding="utf-8"))
    cards = deck["cards"]
    n = len(cards)
    rows = (n + COLS - 1) // COLS

    total_w = PAD * 2 + COLS * CARD_W + (COLS - 1) * GAP
    total_h = PAD * 2 + rows * (CARD_H + LABEL_H) + (rows - 1) * GAP

    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" '
        f'xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{total_w}" height="{total_h}" viewBox="0 0 {total_w} {total_h}">',
        "  <title>Aurea — 48 Shadow Card Faces</title>",
        f'  <rect width="{total_w}" height="{total_h}" fill="#050506"/>',
    ]

    for i, c in enumerate(cards):
        col, row = i % COLS, i // COLS
        x = PAD + col * (CARD_W + GAP)
        y = PAD + row * (CARD_H + LABEL_H + GAP)
        png = os.path.join(SHADOW, f"{c['id']}_shadow.png")
        with open(png, "rb") as f:
            b64 = base64.b64encode(f.read()).decode("ascii")
        label = f"{c['name']} · {c['category']} · SHADOW"
        parts.append(
            f'  <g id="shadow_{c["id"]}" data-label="{esc(label)}">\n'
            f'    <image x="{x}" y="{y}" width="{CARD_W}" height="{CARD_H}" '
            f'xlink:href="data:image/png;base64,{b64}"/>\n'
            f'    <text x="{x}" y="{y + CARD_H + 44}" fill="#8E9BB8" '
            f'font-family="Inter, sans-serif" font-size="30" letter-spacing="2">{esc(label)}</text>\n'
            f'  </g>'
        )

    parts.append("</svg>")
    out = os.path.abspath(args.out)
    with open(out, "w", encoding="utf-8") as f:
        f.write("\n".join(parts))
    print(f"已生成 {out}")
    print(f"48 个画板 / {COLS} 列 × {rows} 行 / 画布 {total_w}×{total_h}")
    print(f"体积 {os.path.getsize(out)/1024/1024:.1f} MB")


if __name__ == "__main__":
    main()
