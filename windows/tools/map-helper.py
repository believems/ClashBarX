#!/usr/bin/env python3
"""visual-map.json 编制辅助：并排列出原型路径与实现元素，供人工映射。

用法: python -I map-helper.py --surface page-proxy [--theme light] [--proto-dir runs/prototype] [--run-dir runs/before]
"""
import argparse
import json
import os
import sys

sys.stdout.reconfigure(encoding="utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--surface", required=True)
    ap.add_argument("--theme", default="light")
    ap.add_argument("--proto-dir", default="visual-align-assets/runs/prototype")
    ap.add_argument("--run-dir", default="visual-align-assets/runs/before")
    args = ap.parse_args()

    live = json.load(open(os.path.join(args.proto_dir, f"styles.{args.theme}.json"), encoding="utf-8"))
    ps = live["surfaces"].get(args.surface)
    print(f"=== PROTO {args.surface} rootBox={ps.get('rootBox') if ps else None}")
    if ps:
        for i, e in enumerate(ps["elements"]):
            g = ps.get("groups", [])[e["g"]] if e.get("g") is not None else {}
            f = g.get("font", {})
            print(f'[{i:3}] {e.get("p")}  t={e.get("t")!r} s={e.get("s")} b={e.get("b")} '
                  f'fs={f.get("fontSize")} fw={f.get("fontWeight")} col={f.get("color")}')
    impl_path = os.path.join(args.run_dir, "dump", f"{args.theme}.json")
    if not os.path.isfile(impl_path):
        print(f"(impl dump missing: {impl_path})")
        return
    impl = json.load(open(impl_path, encoding="utf-8"))
    ie = impl.get("surfaces", {}).get(args.surface)
    print(f"=== IMPL {args.surface}")
    if not ie:
        print("(surface missing)")
        return
    for i, e in enumerate(ie.get("elements", [])):
        f = e.get("font") or {}
        print(f'[{i:3}] id={e.get("id")} aid={e.get("aid")} type={e.get("type")} cls={e.get("classes")} '
              f't={e.get("text")!r} b={e.get("b")} size={e.get("size")} '
              f'fs={f.get("size")} fw={f.get("weight")} col={f.get("color")} state={e.get("state")}')


if __name__ == "__main__":
    main()