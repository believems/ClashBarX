#!/usr/bin/env python3
"""visual-map.json 候选生成器（人工复核后并入）。

对每个需覆盖的原型元素，在实现 dump 里按 类型兼容 + 文本 + 盒位置 打分找最佳对应，
输出候选映射（name 优先，否则 type+classes+index）。不自动写 visual-map.json——
生成候选供人工复核，禁止硬映射（方案 §5.2 覆盖率铁律）。

用法: python -I build-map.py --surface page-proxy [--run-dir runs/before] [--theme light] [--out candidates.json]
"""
import argparse
import json
import os
import sys

sys.stdout.reconfigure(encoding="utf-8")

TYPE_COMPAT = {
    "button": ["Button", "ToggleButton", "RadioButton", "MenuItem", "ListBoxItem"],
    "span": ["TextBlock", "Border", "ContentControl", "StackPanel", "Panel", "InlineCollection"],
    "div": ["Border", "StackPanel", "Panel", "Grid", "DockPanel", "ContentControl", "ItemsControl",
            "ListBox", "ScrollViewer", "TabControl", "ContentPresenter"],
    "select": ["ComboBox"],
    "input": ["TextBox"],
    "i": ["Border", "ProgressBar", "Rectangle", "Path"],
    "label": ["StackPanel", "TextBlock", "CheckBox", "RadioButton"],
    "table": ["Grid", "ItemsControl", "ListBox", "DataGrid"],
    "tr": ["ListBoxItem", "ContentPresenter", "Border", "Grid", "DockPanel"],
    "td": ["TextBlock", "Border", "StackPanel", "ContentPresenter"],
    "th": ["TextBlock", "Border", "StackPanel"],
    "svg": ["Path", "TextBlock", "Canvas", "Panel"],
    "path": ["Path"],
    "rect": ["Rectangle", "Border"],
    "circle": ["Ellipse", "Border"],
    "line": ["Line", "Border", "Rectangle"],
    "textarea": ["TextBox"],
    "a": ["Button", "TextBlock"],
    "p": ["TextBlock", "StackPanel"],
    "h1": ["TextBlock"], "h2": ["TextBlock"], "h3": ["TextBlock"], "h4": ["TextBlock"],
    "ul": ["ItemsControl", "ListBox", "StackPanel"],
    "li": ["ListBoxItem", "ContentPresenter", "Border", "StackPanel"],
}


def proto_tag(path):
    if not path:
        return ""
    last = path.split(" > ")[-1]
    return last.split(".")[0].split("[")[0]


def proto_classes(path):
    if not path:
        return set()
    last = path.split(" > ")[-1].split("[")[0]
    import re
    return set(re.findall(r"\.([a-zA-Z0-9_-]+)", last))


def box_dist(a, b):
    if not a or not b:
        return 1e9
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) * 0.5 + abs(a[3] - b[3]) * 0.5


def coverage_required(e, groups):
    if e.get("t"):
        return True
    g = groups[e["g"]] if e.get("g") is not None and e["g"] < len(groups) else {}
    box = g.get("box", {})
    bg = box.get("backgroundColor")
    if bg and bg not in ("transparent", "rgba(0, 0, 0, 0)"):
        return True
    for side in ("Top", "Right", "Bottom", "Left"):
        if box.get(f"border{side}Style") not in (None, "none") and box.get(f"border{side}Width") not in (None, "0px"):
            return True
    tag = proto_tag(e.get("p", ""))
    if tag in ("svg", "path", "rect", "circle", "line", "polyline", "polygon"):
        return True
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--surface", required=True)
    ap.add_argument("--theme", default="light")
    ap.add_argument("--run-dir", default="visual-align-assets/runs/before")
    ap.add_argument("--proto-dir", default="visual-align-assets/runs/prototype")
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    live = json.load(open(os.path.join(args.proto_dir, f"styles.{args.theme}.json"), encoding="utf-8"))
    impl = json.load(open(os.path.join(args.run_dir, "dump", f"{args.theme}.json"), encoding="utf-8"))
    ps = live["surfaces"].get(args.surface)
    ie = impl.get("surfaces", {}).get(args.surface)
    if not ps or not ie:
        print("surface missing on one side")
        return
    groups = ps.get("groups", [])
    ies = ie["elements"]

    # type+classes 序号预计算
    seq = {}
    for e in ies:
        key = (e.get("type"), e.get("classes") or "")
        seq[key] = seq.get(key, 0) + 1
        e["_idx"] = seq[key]

    entries = []
    for pe in ps["elements"]:
        p = pe.get("p", "")
        if not coverage_required(pe, groups):
            continue
        tag = proto_tag(p)
        pcls = proto_classes(p)
        compat = TYPE_COMPAT.get(tag, [])
        pt = (pe.get("t") or "").strip()
        pb = pe.get("b")
        best, best_score = None, -1e9
        for e in ies:
            typ = e.get("type")
            if compat and typ not in compat:
                continue
            score = 0.0
            it = (e.get("text") or "").strip()
            if pt and it:
                if pt == it:
                    score += 120
                elif pt in it or it in pt:
                    score += 40
                else:
                    score -= 60
            elif pt and not it:
                score -= 30
            icls = set((e.get("classes") or "").split())
            score += 12 * len(pcls & icls)
            # 类语义近似（pill/card/seg/row 等词根）
            for c in pcls:
                for ic in icls:
                    if c != ic and (c in ic or ic in c):
                        score += 4
            d = box_dist(pb, e.get("b"))
            score -= min(d, 400) * 0.35
            if e.get("id"):
                score += 3
            if score > best_score:
                best, best_score = e, score
        if best is None:
            entries.append({"proto": p, "impl": None, "note": "NO CANDIDATE"})
            continue
        loc = {"name": best["id"]} if best.get("id") else \
            {"type": best["type"], "classes": best.get("classes") or "", "index": best["_idx"]}
        entries.append({
            "proto": p, "impl": loc, "score": round(best_score, 1),
            "impl_text": best.get("text"), "impl_b": best.get("b"), "proto_b": pb, "proto_t": pt,
        })

    out = json.dumps({"surface": args.surface, "entries": entries}, ensure_ascii=False, indent=1)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(out)
        print(f"wrote {args.out}: {len(entries)} entries")
    else:
        print(out)


if __name__ == "__main__":
    main()