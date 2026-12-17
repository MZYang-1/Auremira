#!/usr/bin/env python3
"""从 48 张 Upright WebP 派生 Shadow 牌面（美术手册 v0.2 §5.4）。

派生三步（严格对齐 §5.4）：
  1. 色调：暖金 #E6C27A → 冷灰蓝 #8E9BB8，按原亮度等比映射，保留渐变质感；
  2. 擦断：在符号主体上擦除约 13% 宽度的一段，断口放在非对称位置（62% 处），
     只擦亮像素、保留背景噪点，避免整条纯色竖带；
  3. Shift 类额外整体水平偏移 15% 符号宽度，强化"未完成"感。

用法：
  python3 tools/derive_shadow_art.py                    # 全部 48 张
  python3 tools/derive_shadow_art.py --cards stillness release   # 仅样张
  python3 tools/derive_shadow_art.py --outdir /tmp/x    # 指定输出目录

依赖：Pillow, numpy（pip install pillow numpy）。
"""
import argparse
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARTS = os.path.join(ROOT, "assets", "card_art")
DECK = os.path.join(ROOT, "assets", "content", "deck.json")

SHADOW_RGB = np.array([142.0, 155.0, 184.0])  # #8E9BB8
BG_RGB = np.array([12, 12, 15], dtype=np.uint8)  # #0C0C0F
WARM_THRESHOLD = 15  # R - B > 15 视为暖色像素
BRIGHT_THRESHOLD = 60  # 亮度 > 60 视为符号（背景噪点约 20-30）
GOLD_REF_V = 230.0  # 金色典型亮度，映射到 SHADOW_RGB 满值
CUT_RATIO = 0.13  # 断口宽度占符号宽度
CUT_AT = 0.62  # 断口位置（非对称）
SHIFT_RATIO = 0.15  # Shift 类额外偏移占符号宽度


def derive(im: Image.Image, category: str) -> Image.Image:
    arr = np.array(im.convert("RGB")).astype(np.float32)

    # ---- 1. 色调：暖金 → 冷灰蓝（按亮度等比映射）----
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    v = arr.max(axis=2)
    warm = (r > b + WARM_THRESHOLD) & (v > BRIGHT_THRESHOLD)
    scale = np.clip(v / GOLD_REF_V, 0.3, 1.15)
    arr[warm] = SHADOW_RGB * scale[warm, None]

    # ---- 2. 找符号包围盒（用换色后的冷灰蓝像素）----
    r2, b2 = arr[:, :, 0], arr[:, :, 2]
    v2 = arr.max(axis=2)
    fg = (b2 > r2 + 5) & (v2 > BRIGHT_THRESHOLD)
    ys, xs = np.where(fg)
    if len(xs) == 0:
        return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    fw = x1 - x0 + 1

    # ---- 3. Shift 类整体偏移 15% ----
    if category == "shift":
        shift_px = int(round(fw * SHIFT_RATIO))
        arr = np.roll(arr, shift_px, axis=1)
        # 平移后露出的边缘用相邻列填充（延续噪点纹理），不要填纯色——
        # 纯色带在近黑底上会形成可见的竖条。
        if shift_px > 0:
            arr[:, :shift_px] = arr[:, shift_px : shift_px + 1]
        elif shift_px < 0:
            arr[:, shift_px:] = arr[:, shift_px - 1 : shift_px]
        # 重算包围盒
        r2, b2 = arr[:, :, 0], arr[:, :, 2]
        v2 = arr.max(axis=2)
        fg = (b2 > r2 + 5) & (v2 > BRIGHT_THRESHOLD)
        ys, xs = np.where(fg)
        x0, x1 = int(xs.min()), int(xs.max())
        y0, y1 = int(ys.min()), int(ys.max())
        fw = x1 - x0 + 1

    # ---- 4. 擦断：只在断口 x 处擦掉"一段连续线条"，不是整列 ----
    # 断口 x 范围内，逐行统计是否有符号像素；把连续有符号的行分组，
    # 只擦其中最长的一组（避免圆弧类符号上下各断一处）。
    cx = x0 + int(round(fw * CUT_AT))
    cw = max(6, int(round(fw * CUT_RATIO)))
    xa, xb = max(0, cx - cw // 2), min(arr.shape[1], cx + cw // 2)
    col_has = fg[y0 : y1 + 1, xa:xb].any(axis=1)

    # 找最长的连续 True 段
    best_start = best_len = cur_start = cur_len = -1
    for i, flag in enumerate(col_has):
        if flag:
            if cur_len == 0:
                cur_start = i
            cur_len += 1
            if cur_len > best_len:
                best_len, best_start = cur_len, cur_start
        else:
            cur_len = 0
    if best_len > 0:
        # 擦除范围上下各扩 2px，覆盖抗锯齿边缘；整段矩形抹成背景色
        ya = max(0, y0 + best_start - 2)
        yb = min(arr.shape[0], y0 + best_start + best_len + 2)
        arr[ya:yb, xa:xb] = BG_RGB

    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cards", nargs="*", help="仅处理指定牌 id（默认全部）")
    ap.add_argument(
        "--outdir",
        default=os.path.join(CARTS, "shadow"),
        help="WebP 输出目录（App 资源树；默认 assets/card_art/shadow）",
    )
    ap.add_argument(
        "--pngdir",
        default=os.path.join(ROOT, "..", "Aurea-Figma交付", "Shadow-PNG"),
        help="PNG 输出目录（Figma 交付；默认 Aurea-Figma交付/Shadow-PNG）",
    )
    args = ap.parse_args()

    deck = json.load(open(DECK, encoding="utf-8"))
    cards = deck["cards"]
    if args.cards:
        cards = [c for c in cards if c["id"] in args.cards]

    os.makedirs(args.outdir, exist_ok=True)
    os.makedirs(args.pngdir, exist_ok=True)
    print(f"派生 {len(cards)} 张 → WebP: {args.outdir} / PNG: {args.pngdir}")
    for c in cards:
        src = os.path.join(CARTS, f"{c['id']}.webp")
        if not os.path.exists(src):
            print(f"  [跳过] 缺源图 {c['id']}")
            continue
        im = Image.open(src)
        out = derive(im, c["category"])
        # WebP 进 App 资源树（<=120KB）；PNG 进 Figma 交付目录（不污染包体积）
        out.save(
            os.path.join(args.outdir, f"{c['id']}_shadow.webp"),
            "WEBP",
            quality=82,
            method=6,
        )
        out.save(
            os.path.join(args.pngdir, f"{c['id']}_shadow.png"),
            "PNG",
            optimize=True,
        )
        print(f"  ✓ {c['id']:<12} {c['category']:<9}")


if __name__ == "__main__":
    main()
