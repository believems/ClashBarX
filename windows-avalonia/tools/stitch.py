#!/usr/bin/env python3
"""并排图拼接：左原型右实现，同倍率，顶部对齐，8px 中性灰分隔。缺实现图用深灰占位。"""
import argparse
import os
from PIL import Image


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--left", required=True)
    ap.add_argument("--right", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    left = Image.open(args.left).convert("RGB")
    if os.path.isfile(args.right):
        right = Image.open(args.right).convert("RGB")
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
