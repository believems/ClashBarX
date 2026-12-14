#!/usr/bin/env python3
"""取证保真自检（§13.4 E3/E4）：
E3① 整页面 rootBox 高 ≥ 该面元素最低缘；E3② 实现截图高 = rootBox 高 × 倍率（容差 2px）；
E4 弹层原型截图宽 = 基线显式宽（modal-about 440 / modal-merge 560，× 倍率）。
违例打印 FAIL 并非零退出；全过打印 PASS。"""
import argparse
import json
import os
import sys
from PIL import Image

FULL_PAGES = ["win-proxy-full", "win-net-full", "win-settings-full"]
MODAL_WIDTH = {"modal-about": 440, "modal-merge": 560}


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
        for key in FULL_PAGES:
            s = surfaces.get(key)
            if not s:
                continue
            rb = s.get("rootBox", [0, 0, 0, 0])
            max_bottom = max((e["b"][1] + e["b"][3] for e in s.get("elements", []) if e.get("b")), default=0)
            if rb[3] < max_bottom - 0.5:
                fails.append(f"E3① {theme}/{key}: rootBox h={rb[3]} < 元素最低缘 {max_bottom}")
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
