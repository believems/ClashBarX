#!/usr/bin/env python3
"""取证保真自检（§13.4 E3/E4，§14.3 D-E3 复审口径）：
E3① 整页面 rootBox 高 ≥ 独立参照：同一份 dump 里对应普通面（page-*）元素最低缘折算到窗口坐标
    （page-* 元素最低缘 + 该面 rootBox 原点 y；win-*-full 原点为 0）。不再拿被截断 dump 自身元素自证。
E3② 实现截图高 = rootBox 高 × 倍率（容差 2px）；
E4 弹层原型截图宽 = 基线显式宽（modal-about 440 / modal-merge 560，× 倍率）。
违例打印 FAIL 并非零退出；全过打印 PASS。"""
import argparse
import json
import os
import sys
from PIL import Image, ImageChops

FULL_PAGES = ["win-proxy-full", "win-net-full", "win-settings-full"]
# E3① 独立参照：整页面 → 同 dump 对应普通面（元素最低缘 + 该面 rootBox 原点 y = 窗口坐标最低缘）
FULL_TO_NORMAL = {
    "win-proxy-full": "page-proxy",
    "win-net-full": "page-net",
    "win-settings-full": "page-settings",
}
MODAL_WIDTH = {"modal-about": 440, "modal-merge": 560}


def black_stats(path):
    """E1 自检：纯黑像素（RGB 各 ≤8）占比 + 是否存在 ≥4×4 纯黑块（4×4 网格 BOX 降采样命中）。"""
    im = Image.open(path).convert("RGB")
    r, g, b = im.split()
    thr = lambda v: 255 if v <= 8 else 0
    mask = ImageChops.multiply(ImageChops.multiply(r.point(thr), g.point(thr)), b.point(thr))
    total = mask.width * mask.height
    ratio = mask.histogram()[255] / total if total else 0.0
    small = mask.resize((max(1, mask.width // 4), max(1, mask.height // 4)), Image.BOX)
    has_block = small.getextrema()[1] == 255
    return ratio, has_block


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--run-dir", required=True)
    ap.add_argument("--impl-shots", required=True)
    ap.add_argument("--proto-dir", required=True)
    ap.add_argument("--scale", type=float, default=1.0)
    args = ap.parse_args()
    fails = []
    for theme in ("light", "dark"):
        dp = os.path.join(args.run_dir, "dump", f"{theme}.json")
        if not os.path.isfile(dp):
            dp += ".gz"
            import gzip
            with gzip.open(dp, "rt", encoding="utf-8") as f:
                dump = json.load(f)
        else:
            with open(dp, encoding="utf-8") as f:
                dump = json.load(f)
        surfaces = dump.get("surfaces", {})
        # E1（§14.3 D-E1）：两面主题每个面实现侧截图纯黑占比 ≤0.01% 且无 ≥4×4 纯黑连通块
        shot_dir = os.path.join(args.impl_shots, theme)
        if os.path.isdir(shot_dir):
            for fn in sorted(os.listdir(shot_dir)):
                if not fn.endswith(".png"):
                    continue
                ratio, has_block = black_stats(os.path.join(shot_dir, fn))
                if ratio > 0.0001:
                    fails.append(f"E1 {theme}/{fn}: 纯黑占比 {ratio:.4%} > 0.01%")
                if has_block:
                    fails.append(f"E1 {theme}/{fn}: 存在 ≥4×4 纯黑连通块")
        for key in FULL_PAGES:
            s = surfaces.get(key)
            if not s:
                continue
            rb = s.get("rootBox", [0, 0, 0, 0])
            # E3① 独立参照：取同 dump 普通面元素最低缘 + 其 rootBox 原点 y（折算窗口坐标）
            normal = surfaces.get(FULL_TO_NORMAL[key])
            if normal:
                nrb = normal.get("rootBox", [0, 0, 0, 0])
                n_bottom = max((e["b"][1] + e["b"][3] for e in normal.get("elements", []) if e.get("b")), default=0)
                # §5.1：元素坐标相对该面原点；page-* 原点=MainWindow（dump 实证首元素 b.y==rootBox.y），
                # 故 n_bottom 已是窗口坐标，不再加 rootBox 原点 y（原公式重复计 153，参照虚高）。
                # win-*-full rootBox 原点 0（窗框自相对），与窗口坐标差 1px 框缘，由采集余量覆盖。
                ref_bottom = n_bottom
                if rb[3] < ref_bottom - 0.5:
                    fails.append(
                        f"E3① {theme}/{key}: rootBox h={rb[3]} < 独立参照 {ref_bottom}"
                        f"（{FULL_TO_NORMAL[key]} 元素最低缘，窗口坐标；原点 y {nrb[1]} 已含）"
                    )
            else:
                fails.append(f"E3① {theme}/{key}: 缺独立参照面 {FULL_TO_NORMAL[key]}")
            shot = os.path.join(args.impl_shots, theme, f"{key}.png")
            if os.path.isfile(shot):
                ph = Image.open(shot).height
                want = rb[3] * args.scale
                if abs(ph - want) > 2:
                    fails.append(f"E3② {theme}/{key}: 截图高 {ph} != rootBox×倍率 {want}")
        for key, w in MODAL_WIDTH.items():
            shot = os.path.join(args.proto_dir, theme, f"{key}.png")
            if os.path.isfile(shot):
                pw = Image.open(shot).width
                want = w * args.scale
                if abs(pw - want) > 2:
                    fails.append(f"E4 {theme}/{key}: 原型截图宽 {pw} != 基线显式宽×倍率 {want}")
    if fails:
        print("FIDELITY FAIL:")
        for f in fails:
            print("  " + f)
        sys.exit(1)
    print("fidelity-check: PASS (E3①②/E4)")


if __name__ == "__main__":
    main()
