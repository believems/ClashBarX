#!/usr/bin/env python3
"""并排图拼接：左原型右实现，同倍率，顶部对齐，8px 中性灰分隔。缺实现图用深灰占位。
E1/E2（§13.4）：实现侧离屏渲染只含控件根、底为透明——按主题窗口底色 alpha 合成，
不再 convert("RGB") 丢 alpha（否则浅底成黑、半透明底成实色）。合成后自检透明占比。"""
import argparse
import os
from PIL import Image


def parse_hex(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--left", required=True)
    ap.add_argument("--right", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--right-bg", default="#FFFFFF")
    args = ap.parse_args()

    left = Image.open(args.left).convert("RGB")
    if os.path.isfile(args.right):
        rim = Image.open(args.right).convert("RGBA")
        bg = Image.new("RGBA", rim.size, parse_hex(args.right_bg) + (255,))
        right = Image.alpha_composite(bg, rim).convert("RGB")
        alpha = rim.getchannel("A")
        transparent = sum(1 for p in alpha.getdata() if p == 0)
        frac = transparent / max(1, rim.width * rim.height)
        # 自检：实现侧不得有 alpha=0 的大片区域（>50% 透明视为渲染异常）
        print(f"stitch {os.path.basename(args.out)}: impl transparent frac={frac:.3f} "
              + ("WARN large transparent region" if frac > 0.5 else "ok"))
    else:
        right = Image.new("RGB", (left.width, left.height), (48, 48, 48))
    gap = 8
    canvas = Image.new("RGB", (left.width + gap + right.width, max(left.height, right.height)), (128, 128, 128))
    canvas.paste(left, (0, 0))
    canvas.paste(right, (left.width + gap, 0))
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    canvas.save(args.out)


if __name__ == "__main__":
    main()
