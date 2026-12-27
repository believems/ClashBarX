#!/usr/bin/env python3
"""两层比对工具（VISUAL_ALIGN_PLAN §5.3/§5.4）。

属性级对入库基线（macOS 提取，属性值跨机器稳定）；盒级对 Windows 现场取数。
输入: --baseline-dir design-mockup/baseline  --proto-dir runs/prototype  --run-dir runs/<name>  --map tools/visual-map.json
输出: <run-dir>/diff.md 与 diff.json。同一提交同一数据态两次运行结果一致（纯函数式比对）。
"""
import argparse
import gzip
import json
import os
import re
import shutil
import sys

WEIGHTS = {"Thin": 100, "ExtraLight": 200, "Light": 300, "SemiLight": 350, "Normal": 400,
           "Medium": 500, "SemiBold": 600, "Bold": 700, "ExtraBold": 800, "Black": 900}
SVG_SHAPES = {"path", "circle", "ellipse", "rect", "line", "polyline", "polygon"}
GENERIC_FAMILIES = {"ui-monospace", "system-ui", "-apple-system", "sans-serif", "serif", "monospace"}
TOL_POS = 1.0
TOL_SIZE = 1.5
TOL_BOXATTR = 0.5
TOL_EXPLICIT = 1.0


def norm_color(v):
    """CSS/impl 颜色 → (r,g,b,a) 0-255 整数；None=透明/无。"""
    if v is None:
        return None
    v = str(v).strip()
    if v in ("transparent", "", "none", "null"):
        return (0, 0, 0, 0)
    if v.startswith("#"):
        h = v[1:]
        if len(h) == 6:
            return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
        if len(h) == 8:
            return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
        return None
    m = re.match(r"rgba?\(([^)]+)\)", v)
    if m:
        parts = [p.strip() for p in m.group(1).split(",")]
        r, g, b = (int(round(float(p))) for p in parts[:3])
        a = int(round(float(parts[3]) * 255)) if len(parts) > 3 else 255
        return (r, g, b, a)
    m = re.match(r"color\(srgb\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)(?:\s*/\s*([\d.]+))?\)", v)
    if m:
        r, g, b = (int(round(float(m.group(i)) * 255)) for i in (1, 2, 3))
        a = int(round(float(m.group(4)) * 255)) if m.group(4) else 255
        return (r, g, b, a)
    return None  # 渐变/图片等非纯色（impl 记类型名）


def px(v):
    if v is None:
        return None
    m = re.match(r"^(-?[\d.]+)px$", str(v).strip())
    return float(m.group(1)) if m else None


def first_family(v):
    if not v:
        return ""
    return str(v).split(",")[0].strip().strip('"').strip("'").lower()


def weight_num(v):
    if v is None:
        return None
    s = str(v)
    if s.isdigit():
        return int(s)
    return WEIGHTS.get(s)


def fmt_color(c):
    if c is None:
        return "-"
    if c[3] == 255:
        return "#%02X%02X%02X" % c[:3]
    return "#%02X%02X%02X%02X" % c


def load_json(path):
    op = gzip.open if path.endswith(".gz") else open
    with op(path, "rt", encoding="utf-8") as f:
        return json.load(f)


def proto_elements(data, key):
    s = data.get("surfaces", {}).get(key)
    if not s or "elements" not in s:
        return None, None, None
    return s["elements"], s.get("rootBox"), s.get("groups", [])


def resolve(e, groups):
    """元素记录经 g 序号取所属样式组的 font/box/layout（基线 S1 修复后的对应关系）。"""
    if e is None:
        return None
    g = groups[e["g"]] if e.get("g") is not None and e["g"] < len(groups) else {}
    out = dict(e)
    out["font"] = g.get("font", {})
    out["box"] = g.get("box", {})
    out["layout"] = g.get("layout", {})
    return out


def find_proto(elements, path, nth=1):
    hits = [e for e in elements if e.get("p") == path]
    return hits[nth - 1] if len(hits) >= nth else None


def find_impl(elements, locator):
    if locator is None:
        return None
    if "name" in locator:
        hits = [e for e in elements if e.get("id") == locator["name"]]
        return hits[0] if hits else None
    if "aid" in locator:
        hits = [e for e in elements if e.get("aid") == locator["aid"]]
        return hits[0] if hits else None
    if "type" in locator:
        want_classes = set((locator.get("classes") or "").split())
        hits = [e for e in elements
                if e.get("type") == locator["type"] and set((e.get("classes") or "").split()) == want_classes]
        # text 锚：同文案元素按出现序号定位，跨主题稳定（无关元素计数漂移不影响同文案相对顺序）
        if "text" in locator:
            wt = re.sub(r"\s+", " ", (locator["text"] or "").strip())
            thits = [e for e in hits if re.sub(r"\s+", " ", (e.get("text") or "").strip()) == wt]
            if thits:
                hits = thits
        # box 回退：活数据文案（速率/延迟）跨次取证会变致 text 锚失配；布局跨主题稳定，按盒最近取
        if "box" in locator and locator["box"] and len(hits) > 1:
            bb = locator["box"]
            return min(hits, key=lambda e: _box_dist(bb, e.get("b")))
        idx = locator.get("index", 1)
        return hits[idx - 1] if len(hits) >= idx else None
    return None


def _box_dist(a, b):
    if not a or not b:
        return 1e9
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) * 0.5 + abs(a[3] - b[3]) * 0.5


# 原型 CSS 声明 margin-left:auto 的类（index.html:342/356）：计算值随平台字体行盒浮动，
# 属盒级机器相关量，不进属性级比对与自检（自检不一致的 4 例全源于此，已查环境无问题）。
AUTO_MARGIN_LEFT_CLASSES = {"kbd", "sub-arrow"}


def auto_margin_left(path):
    if not path:
        return False
    last = path.split(" > ")[-1]
    classes = set(re.findall(r"\.([a-zA-Z0-9_-]+)", last.split("[")[0]))
    return bool(classes & AUTO_MARGIN_LEFT_CLASSES)


def coverage_required(e):
    if e.get("t"):
        return True
    box = e.get("box", {})
    bg = norm_color(box.get("backgroundColor"))
    if bg and bg[3] > 0:
        return True
    for side in ("Top", "Right", "Bottom", "Left"):
        if box.get(f"border{side}Style") not in (None, "none") and px(box.get(f"border{side}Width")):
            return True
    if e.get("p", "").split(".")[-1].split("[")[0] in SVG_SHAPES or e.get("p", "").split(" > ")[-1].split(".")[0] in SVG_SHAPES:
        return True
    return False


def state_tokens(s):
    if not s:
        return set()
    out = set()
    for tok in str(s).replace("=", " ").split():
        if tok in ("checked", "true", "selected", "disabled"):
            out.add(tok)
        elif tok in ("on", "active"):
            out.add("selected")
    out.discard("true")
    return out


def compare_entry(pe, ie, base_e, live_e, waive, proto_root_box):
    """返回差异行列表：(维度, 原型值, 实现值, 差值, 超差, 层)。"""
    rows = []
    waived = set(waive or [])

    def add(dim, pv, iv, delta, over, layer):
        rows.append({"dim": dim, "proto": pv, "impl": iv, "delta": delta, "over": over, "layer": layer})

    bf = (base_e or {}).get("font", {})
    bb = (base_e or {}).get("box", {})
    bl = (base_e or {}).get("layout", {})
    if_ = (ie or {}).get("font", {})
    ib = (ie or {}).get("box", {})
    il = (ie or {}).get("layout", {})

    if "attr" not in waived and ie is not None and base_e is not None:
        # 字号/字重/字体/颜色：零容差
        p_size, i_size = px(bf.get("fontSize")), if_.get("size")
        if p_size is not None and i_size is not None and abs(p_size - i_size) > 1e-6:
            add("font.size", p_size, i_size, round(i_size - p_size, 2), True, "attr")
        p_w, i_w = weight_num(bf.get("fontWeight")), weight_num(if_.get("weight"))
        if p_w is not None and i_w is not None and p_w != i_w:
            add("font.weight", p_w, i_w, i_w - p_w, True, "attr")
        p_fam, i_fam = first_family(bf.get("fontFamily")), first_family(if_.get("family"))
        # CSS 通用族（ui-monospace/system-ui 等）按定义随平台解析，不是作者指定族名，不做零容差比
        if p_fam and i_fam and p_fam != i_fam and p_fam not in GENERIC_FAMILIES:
            add("font.family", p_fam, i_fam, None, True, "attr")
        p_col, i_col = norm_color(bf.get("color")), norm_color(if_.get("color"))
        if p_col and i_col and p_col != i_col:
            add("font.color", fmt_color(p_col), fmt_color(i_col), None, True, "attr")
        # 行高：原型 normal=随字体（impl null 等价）；显式 px 零容差。
        # §13.6 行高口径：基线显式声明高（eh）且内容垂直居中的元素行高不单独判（避免成片假差异）。
        lh_judge = not (base_e or {}).get("eh")
        p_lh, i_lh = bf.get("lineHeight"), if_.get("lineHeight")
        p_lh_px = px(p_lh)
        if p_lh_px is not None:
            if i_lh is None or abs(i_lh - p_lh_px) > 1e-6:
                add("font.lineHeight", p_lh_px, i_lh, None, lh_judge, "attr")
        elif p_lh == "normal" and i_lh is not None:
            add("font.lineHeight", "normal", i_lh, None, lh_judge, "attr")
        # 圆角/边框/内外边距：±0.5
        p_rad = [px(bb.get(f"border{k}Radius")) for k in ("TopLeft", "TopRight", "BottomRight", "BottomLeft")]
        i_rad = ib.get("radius") or [0, 0, 0, 0]
        for i, k in enumerate(("tl", "tr", "br", "bl")):
            if p_rad[i] is not None and abs(p_rad[i] - i_rad[i]) > TOL_BOXATTR:
                add(f"radius.{k}", p_rad[i], i_rad[i], round(i_rad[i] - p_rad[i], 2), True, "attr")
        p_border = bb.get("borderTopWidth")
        if p_border is not None:
            i_border = ib.get("border")
            i_widths = [0, 0, 0, 0]
            i_bcol = None
            if i_border:
                if isinstance(i_border[0], list):
                    i_widths = i_border[0]
                else:
                    i_widths = [i_border[0]] * 4
                i_bcol = norm_color(i_border[1])
            # impl border/pad/margin 一律 Avalonia Thickness 序 [Left,Top,Right,Bottom]
            for idx, side in ((1, "Top"), (2, "Right"), (3, "Bottom"), (0, "Left")):
                pw = px(bb.get(f"border{side}Width")) or 0
                style = bb.get(f"border{side}Style")
                if style in (None, "none"):
                    pw = 0
                if abs(pw - i_widths[idx]) > TOL_BOXATTR:
                    add(f"border.{side.lower()}", pw, i_widths[idx], round(i_widths[idx] - pw, 2), True, "attr")
                pc = norm_color(bb.get(f"border{side}Color")) if pw > 0 else None
                if pc and pc[3] > 0 and i_bcol != pc:
                    add(f"border.{side.lower()}.color", fmt_color(pc), fmt_color(i_bcol), None, True, "attr")
        for css_side, idx in (("Top", 1), ("Right", 2), ("Bottom", 3), ("Left", 0)):
            pp = px(bl.get(f"padding{css_side}"))
            ip = (il.get("pad") or [0, 0, 0, 0])[idx]
            if pp is not None and abs(pp - ip) > TOL_BOXATTR:
                add(f"pad.{css_side.lower()}", pp, ip, round(ip - pp, 2), True, "attr")
            if css_side == "Left" and pe is not None and auto_margin_left(pe.get("p")):
                continue
            pm = px(bl.get(f"margin{css_side}"))
            im = (il.get("margin") or [0, 0, 0, 0])[idx]
            if pm is not None and abs(pm - im) > TOL_BOXATTR:
                add(f"margin.{css_side.lower()}", pm, im, round(im - pm, 2), True, "attr")
        # 显式宽高 ±1（百分比不做数值比对）
        for axis, key in (("w", "ew"), ("h", "eh")):
            pv = (base_e or {}).get(key)
            pv_px = px(pv)
            if pv_px is not None:
                iv = ((ie or {}).get("size") or {}).get(axis)
                if iv is None or abs(pv_px - iv) > TOL_EXPLICIT:
                    add(f"explicit.{axis}", pv_px, iv, None if iv is None else round(iv - pv_px, 2), True, "attr")

    if "box" not in waived and ie is not None and live_e is not None:
        pb = list(live_e.get("b") or [0, 0, 0, 0])
        ibox = ie.get("b") or [0, 0, 0, 0]
        if proto_root_box:
            pb = [pb[0] - proto_root_box[0], pb[1] - proto_root_box[1], pb[2], pb[3]]
        for idx, (dim, tol) in enumerate((("x", TOL_POS), ("y", TOL_POS), ("w", TOL_SIZE), ("h", TOL_SIZE))):
            # 显式声明的尺寸走属性级（±1），盒级不重复判
            if dim in ("w", "h") and base_e is not None and px(base_e.get("e" + dim)) is not None:
                continue
            d = ibox[idx] - pb[idx]
            if abs(d) > tol:
                add(f"box.{dim}", pb[idx], ibox[idx], round(d, 2), True, "box")

    if "text" not in waived and pe is not None and ie is not None:
        pt = (pe.get("t") or "").strip()
        it = (ie.get("text") or "").strip()
        if pt != it:
            add("text", pt, it, None, True, "text")

    if "state" not in waived and pe is not None and ie is not None:
        ps, is_ = state_tokens(pe.get("s")), state_tokens(ie.get("state"))
        if ps != is_:
            add("state", " ".join(sorted(ps)) or "-", " ".join(sorted(is_)) or "-", None, True, "state")
    return rows


def static_xaml_check(src_dir):
    """§13.6① 静态检查：横向 StackPanel 直接子级含无 Width 的裸 Panel（R1 占位失效）即报错；
    TextBlock 把 Geo 路径串当文字渲染（R4）即报错。返回违规列表（空=通过）。"""
    import xml.etree.ElementTree as ET
    violations = []
    for root_dir, _, files in os.walk(src_dir):
        for fn in files:
            if not fn.endswith(".axaml"):
                continue
            path = os.path.join(root_dir, fn)
            try:
                tree = ET.parse(path)
            except ET.ParseError:
                continue
            for el in tree.iter():
                if "}" in el.tag:
                    el.tag = el.tag.split("}", 1)[1]
            for el in tree.iter():
                if el.tag == "StackPanel" and el.get("Orientation") == "Horizontal":
                    for child in el:
                        if child.tag == "Panel" and child.get("Width") is None and len(child) == 0:
                            violations.append(f"{fn}: 横向 StackPanel 含裸 <Panel/> 占位（R1）")
                if el.tag == "TextBlock":
                    t = el.get("Text", "") or ""
                    if "x:Static" in t and "Geo." in t:
                        violations.append(f"{fn}: TextBlock 把 Geo 路径串当文字（R4）")
    return violations


def check_diff_consistency(run_dir):
    """TL-112 自检断言：diff.md 总计 == diff.json(.gz) stats（单一权威来源跨产物一致），不等 FAIL。
    可独立 --check-only 调用，对已入库产物复核（故意造不一致须 FAIL）。"""
    md_path = os.path.join(run_dir, "diff.md")
    gz_path = os.path.join(run_dir, "diff.json.gz")
    jp = os.path.join(run_dir, "diff.json")
    if os.path.isfile(gz_path):
        with gzip.open(gz_path, "rt", encoding="utf-8") as f:
            stats = json.load(f)["stats"]
    elif os.path.isfile(jp):
        with open(jp, encoding="utf-8") as f:
            stats = json.load(f)["stats"]
    else:
        print("DIFF-CONSISTENCY FAIL: no diff.json/.gz")
        return 1
    with open(md_path, encoding="utf-8") as f:
        m = re.search(r"## 总计：超差 (\d+)；未覆盖 (\d+)；原型孤儿 (\d+)；实现孤儿 (\d+)", f.read())
    if not m:
        print("DIFF-CONSISTENCY FAIL: md total line missing")
        return 1
    md_vals = tuple(int(x) for x in m.groups())
    js_vals = (stats["overTolerance"], stats["uncovered"], stats["orphanProto"], stats["orphanImpl"])
    if md_vals != js_vals:
        print(f"DIFF-CONSISTENCY FAIL: md={md_vals} json={js_vals}")
        return 1
    print(f"diff-consistency: PASS (md==json stats over={js_vals[0]})")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--baseline-dir", default=None)
    ap.add_argument("--proto-dir", default=None)
    ap.add_argument("--run-dir", required=True)
    ap.add_argument("--map", default=None)
    ap.add_argument("--src-dir", default=None)
    ap.add_argument("--check-only", action="store_true")
    args = ap.parse_args()

    if args.check_only:
        sys.exit(check_diff_consistency(args.run_dir))
    if not (args.baseline_dir and args.proto_dir and args.map):
        ap.error("--baseline-dir/--proto-dir/--map required unless --check-only")

    static_violations = static_xaml_check(args.src_dir) if args.src_dir else []

    vmap = load_json(args.map)
    report = {"surfaces": {}, "selfCheck": {}, "stats": {}}
    md = ["# 视觉比对差异表（两层：属性级对入库基线 / 盒级对 Windows 现场取数）", ""]
    total_over = 0
    total_uncovered = 0
    total_orphan_proto = 0
    total_orphan_impl = 0
    systematic = []

    for theme in ("light", "dark"):
        base_path = os.path.join(args.baseline_dir, f"prototype-styles.{theme}.json")
        live_path = os.path.join(args.proto_dir, f"styles.{theme}.json")
        impl_path = os.path.join(args.run_dir, "dump", f"{theme}.json")
        if not os.path.isfile(impl_path) and os.path.isfile(impl_path + ".gz"):
            impl_path += ".gz"   # §4.4 gzip 入库后明文已删，回退 .gz（与 fidelity-check 同口径）
        if not os.path.isfile(impl_path):
            md.append(f"## {theme}: 实现侧 dump 缺失（{impl_path}）")
            continue
        base = load_json(base_path)
        live = load_json(live_path) if os.path.isfile(live_path) else {"surfaces": {}}
        impl = load_json(impl_path)

        # 自检：现场取数与入库基线的属性值必须一致
        mism = 0
        for key, bs in base.get("surfaces", {}).items():
            ls = live.get("surfaces", {}).get(key)
            if not ls or "elements" not in bs:
                continue
            bgroups, lgroups = bs.get("groups", []), ls.get("groups", [])
            l_by_p = {}
            for e in ls.get("elements", []):
                l_by_p.setdefault(e.get("p"), []).append(resolve(e, lgroups))
            for e in bs.get("elements", []):
                re_ = resolve(e, bgroups)
                cands = l_by_p.get(e.get("p"), [])
                skip_ml = auto_margin_left(e.get("p"))

                def layout_eq(a, b):
                    if not skip_ml:
                        return a == b
                    a2 = {k: v for k, v in (a or {}).items() if k != "marginLeft"}
                    b2 = {k: v for k, v in (b or {}).items() if k != "marginLeft"}
                    return a2 == b2

                match = next((c for c in cands if c.get("font") == re_.get("font")
                              and c.get("box") == re_.get("box") and layout_eq(c.get("layout"), re_.get("layout"))
                              and c.get("ew") == re_.get("ew") and c.get("eh") == re_.get("eh")), None)
                if match is None:
                    mism += 1
        report["selfCheck"][theme] = {"attributeMismatches": mism}
        md.append(f"## 主题 {theme}")
        md.append("")
        md.append(f"自检（现场取数 vs 入库基线属性值）：不一致元素 {mism} 个" + ("（⚠ 取数环境有问题，先查环境）" if mism else "（一致）"))
        md.append("")

        for key, smap in vmap.get("surfaces", {}).items():
            bes, _, bgroups = proto_elements(base, key)
            les, _, lgroups = proto_elements(live, key)
            ie_data = impl.get("surfaces", {}).get(key)
            if bes is None:
                continue
            ies = ie_data.get("elements", []) if ie_data else []
            entries = smap.get("map", [])
            proto_root_box = None
            if smap.get("protoRoot"):
                pr = find_proto(bes, smap["protoRoot"])
                if pr:
                    proto_root_box = pr.get("b")
            rows_all = []
            mapped_proto = set()
            mapped_impl = set()
            uncovered = []
            orphan_proto = []
            waivers = []
            for en in entries:
                pe = find_proto(bes, en["proto"], en.get("nth", 1))
                le = find_proto(les, en["proto"], en.get("nth", 1)) if les else None
                if pe is not None:
                    mapped_proto.add(id(pe))
                ie = find_impl(ies, en.get("impl"))
                if ie is not None:
                    mapped_impl.add(id(ie))
                if en.get("waive") and "all" in en["waive"]:
                    waivers.append({"proto": en["proto"], "why": en.get("why", "")})
                    continue
                if pe is None:
                    rows_all.append({"proto": en["proto"], "dim": "existence", "proto": "(基线无此路径)",
                                     "impl": "", "delta": None, "over": True, "layer": "map"})
                    continue
                if ie is None:
                    orphan_proto.append(en["proto"])
                    rows_all.append({"proto": en["proto"], "dim": "existence", "proto": "有",
                                     "impl": "无", "delta": None, "over": True, "layer": "map"})
                    continue
                rows = compare_entry(pe, ie, resolve(pe, bgroups), le, en.get("waive"), proto_root_box)
                for r in rows:
                    r["proto_path"] = en["proto"]
                    r["impl_id"] = ie.get("id") or ie.get("type")
                    if en.get("waive"):
                        r["waive"] = en["waive"]
                        r["why"] = en.get("why", "")
                rows_all.extend(rows)

            # 覆盖率：基线可见元素必须映射或豁免
            for e in bes:
                if id(e) in mapped_proto:
                    continue
                if coverage_required(resolve(e, bgroups)):
                    uncovered.append(e.get("p"))
            # 实现侧孤儿（有文本/可见背景边框的未映射控件）
            orphan_impl = {}
            for e in ies:
                if id(e) in mapped_impl:
                    continue
                has_text = bool(e.get("text"))
                bg = norm_color((e.get("box") or {}).get("bg"))
                has_bg = bg is not None and bg[3] > 0
                has_border = bool((e.get("box") or {}).get("border"))
                if has_text or has_bg or has_border:
                    gk = f'{e.get("type")}.{e.get("classes") or "-"}'
                    orphan_impl.setdefault(gk, []).append(e.get("id") or e.get("text") or "")

            # 去噪（§13 差异表读法更正）：同一原型元素同时映射到容器与其内文本时，内文本天然无
            # 圆角/边框/内边距，属映射噪声。每个原型路径只保留超差维度最少的实现匹配。
            from collections import defaultdict
            by_proto = defaultdict(lambda: defaultdict(list))
            for r in rows_all:
                pp = r.get("proto_path") or r.get("proto", "")
                by_proto[pp][r.get("impl_id", "")].append(r)
            denoised = []
            for pp, matches in by_proto.items():
                if len(matches) <= 1:
                    for rs in matches.values():
                        denoised.extend(rs)
                else:
                    best = min(matches.values(), key=lambda rs: sum(1 for r in rs if r.get("over")))
                    denoised.extend(best)
            rows_all = denoised

            over = [r for r in rows_all if r["over"]]
            # 属性级零容差（§13.6③ / §14.3 E7）：按差异表实际维度名统计（font.size/weight/color/family/lineHeight）；
            # 行高已在 add 处按 §13.6 口径对显式高元素置 over=False，故此处天然排除；豁免行不计。
            attr_zero = [r for r in over if r.get("layer") == "attr"
                         and r.get("dim") in ("font.size", "font.weight", "font.color", "font.family", "font.lineHeight")
                         and not r.get("waive")]
            report.setdefault("attrZeroTolerance", {}).setdefault(theme, {})[key] = len(attr_zero)
            total_over += len(over)
            total_uncovered += len(uncovered)
            total_orphan_proto += len(orphan_proto)
            total_orphan_impl += sum(len(v) for v in orphan_impl.values())
            report["surfaces"].setdefault(theme, {})[key] = {
                "rows": rows_all, "uncovered": uncovered, "orphanProto": orphan_proto,
                "orphanImpl": orphan_impl, "waivers": waivers,
            }
            md.append(f"### {theme} / {key}")
            md.append("")
            md.append(f"映射 {len(entries)} 条；超差 {len(over)}；未覆盖基线元素 {len(uncovered)}；"
                      f"孤儿（原型有实现无）{len(orphan_proto)}；孤儿（实现有原型无，按类型组）{len(orphan_impl)} 组 {sum(len(v) for v in orphan_impl.values())} 个；豁免 {len(waivers)} 条")
            if over:
                md.append("")
                md.append("| 原型路径 | 维度 | 原型值 | 实现值 | 差值 | 层 |")
                md.append("|---|---|---|---|---|---|")
                for r in over[:200]:
                    md.append(f'| {r.get("proto_path", r.get("proto", ""))} | {r["dim"]} | {r["proto"]} | {r["impl"]} | {r["delta"] if r["delta"] is not None else ""} | {r["layer"]} |')
            if uncovered:
                md.append("")
                md.append("未覆盖基线元素：" + ", ".join(uncovered[:60]))
            if orphan_proto:
                md.append("")
                md.append("原型有实现无：" + ", ".join(orphan_proto[:60]))
            if orphan_impl:
                md.append("")
                md.append("实现有原型无（类型.类 → 数）：" + ", ".join(f"{k}×{len(v)}" for k, v in list(orphan_impl.items())[:40]))
            if waivers:
                md.append("")
                for w in waivers:
                    md.append(f'- 豁免 `{w["proto"]}`：{w["why"]}')
            md.append("")

            # 系统性偏差（§14.3 E8 复审口径）：组键 =（面, 原型侧规范化路径, 维度），实例只取映射对；
            # 不再用实现侧 (type,classes) 作组键（会把映射到不同原型目标的配对混进同组）。
            # 判定仍 §5.3：同组 ≥3 且 ≥80% 同向偏离 ≥1。
            groups = {}
            for en in entries:
                ie = find_impl(ies, en.get("impl"))
                le = find_proto(les, en["proto"], en.get("nth", 1)) if les else None
                if ie is None or le is None or "box" in (en.get("waive") or []):
                    continue
                pb = le.get("b") or [0, 0, 0, 0]
                if proto_root_box:
                    pb = [pb[0] - proto_root_box[0], pb[1] - proto_root_box[1], pb[2], pb[3]]
                ib = ie.get("b") or [0, 0, 0, 0]
                for dim_i, dim in enumerate(("x", "y", "w", "h")):
                    gk = (en["proto"], dim)
                    groups.setdefault(gk, []).append(ib[dim_i] - pb[dim_i])
            for (proto_path, dim), deltas in groups.items():
                if len(deltas) < 3:
                    continue
                pos = sum(1 for d in deltas if d >= 1)
                neg = sum(1 for d in deltas if d <= -1)
                if pos >= 0.8 * len(deltas) or neg >= 0.8 * len(deltas):
                    systematic.append({"theme": theme, "surface": key, "proto": proto_path,
                                       "dim": dim, "n": len(deltas),
                                       "direction": "+" if pos >= neg else "-",
                                       "avg": round(sum(deltas) / len(deltas), 2)})
        md.append("")

    attr_zero_total = sum(sum(s.values()) for s in report.get("attrZeroTolerance", {}).values())
    report["stats"] = {"overTolerance": total_over, "uncovered": total_uncovered,
                       "orphanProto": total_orphan_proto, "orphanImpl": total_orphan_impl,
                       "attrZeroTolerance": attr_zero_total,
                       "systematicGroups": systematic}
    report["staticCheck"] = {"violations": static_violations}
    md.append("## 静态检查（§13.6①：横向 StackPanel 裸 Panel / Geo 路径当文字）")
    md.append("")
    md.append("\n".join(f"- {v}" for v in static_violations) if static_violations else "通过（0 违规）")
    md.append("")
    md.append("## 系统性偏差组（面×原型路径×维度，≥3 实例且 ≥80% 同向偏离 ≥1；§14.3 E8）")
    md.append("")
    if systematic:
        md.append("| 主题 | 面 | 原型路径 | 维度 | 实例数 | 方向 | 平均差 |")
        md.append("|---|---|---|---|---|---|---|")
        for s in systematic:
            md.append(f'| {s["theme"]} | {s["surface"]} | {s["proto"]} | {s["dim"]} | {s["n"]} | {s["direction"]} | {s["avg"]} |')
    else:
        md.append("无")
    md.append("")
    # TL-112 单一权威来源：md 总计直接读 json stats，不再自行累加（杜绝 md/json 双源漂移）
    st = report["stats"]
    md.append(f"## 总计：超差 {st['overTolerance']}；未覆盖 {st['uncovered']}；原型孤儿 {st['orphanProto']}；实现孤儿 {st['orphanImpl']}")

    md_path = os.path.join(args.run_dir, "diff.md")
    json_path = os.path.join(args.run_dir, "diff.json")
    with open(md_path, "w", encoding="utf-8") as f:
        f.write("\n".join(md))
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)
    # TL-112 原子入库：gz 与 md 同运行产出并删明文，杜绝跨运行 md/gz 失同步（3172 vs 3162 根因）
    with open(json_path, "rb") as fi, gzip.open(json_path + ".gz", "wb", compresslevel=9) as fo:
        shutil.copyfileobj(fi, fo)
    os.remove(json_path)
    if check_diff_consistency(args.run_dir):
        sys.exit(1)
    print(f"diff done: over={total_over} uncovered={total_uncovered} orphanProto={total_orphan_proto} orphanImpl={total_orphan_impl} attrZero={attr_zero_total} systematic={len(systematic)}")
    for theme, sc in report["selfCheck"].items():
        if sc["attributeMismatches"]:
            print(f"SELF-CHECK FAIL {theme}: {sc['attributeMismatches']} attribute mismatches (取数环境问题)")
    if static_violations:
        print(f"STATIC-CHECK FAIL: {len(static_violations)} violations (R1/R4)")
        for v in static_violations:
            print(f"  {v}")
    elif args.src_dir:
        print("static-check: PASS (0 violations)")


if __name__ == "__main__":
    main()
