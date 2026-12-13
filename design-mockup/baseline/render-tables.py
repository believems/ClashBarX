#!/usr/bin/env python3
"""把 prototype-styles.{light,dark}..json 渲染成人读的标注表 PROTOTYPE_STYLE_BASELINE.md。

用法（在本目录）：python3 -I render-tables.py
浅深两套按「标签+类+字号字重+布局」合并成一行，颜色列给出 浅/深 两值。
先自检：每个元素记录的所属组序号必须指向与它自身「标签.类」一致的组，不一致即报错退出——
逐元素比对靠这个对应关系取样式，错了会满盘假差异。
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "PROTOTYPE_STYLE_BASELINE.md")
ORDER = ["titlebar", "tabs", "infobar-guard", "statusbar", "page-proxy", "page-rules", "page-conn", "page-logs",
         "page-net", "page-settings", "flyout-nodes", "flyout-hist", "menu-tray", "menu-tray-tun", "menu-tray-copy",
         "menu-node", "menu-copycmd", "menu-sub", "menu-conn", "menu-log", "menu-machine", "menu-app",
         "modal-about", "modal-merge"]
TITLES = {
    "titlebar": "标题栏", "tabs": "页签栏", "infobar-guard": "守护提示条（主窗级浮条）", "statusbar": "状态栏",
    "page-proxy": "代理页", "page-rules": "规则页", "page-conn": "连接页", "page-logs": "日志页",
    "page-net": "网络页", "page-settings": "设置页", "flyout-nodes": "快速面板·节点页签",
    "flyout-hist": "快速面板·历史页签", "menu-tray": "托盘菜单", "menu-tray-tun": "托盘菜单 › TUN 子菜单",
    "menu-tray-copy": "托盘菜单 › 复制代理命令子菜单", "menu-node": "节点行右键", "menu-copycmd": "复制命令按钮菜单",
    "menu-sub": "订阅行右键（网络页）", "menu-conn": "连接行右键", "menu-log": "日志行右键",
    "menu-machine": "标题栏·机器目标菜单", "menu-app": "标题栏·应用菜单", "modal-about": "关于弹层",
    "modal-merge": "个性化合并规则弹层",
}


def hexc(v):
    """rgb()/rgba() → #RRGGBB / #RRGGBBaa；transparent → 透。"""
    if not v or v == "transparent":
        return "透" if v == "transparent" else "-"
    if v.startswith("rgb"):
        parts = v[v.index("(") + 1:v.index(")")].split(",")
        r, g, b = (int(float(x)) for x in parts[:3])
        s = "#{:02X}{:02X}{:02X}".format(r, g, b)
        if len(parts) > 3 and float(parts[3]) < 1:
            s += "{:02X}".format(round(float(parts[3]) * 255))
        return s
    return v


def box(v, sep=" "):
    """'0px 12px 0px 12px' → '0 12'；四边同值给单值。"""
    if not v or v == "normal" or v == "auto":
        return "-"
    xs = [x.replace("px", "") for x in v.split()]
    if len(xs) == 4 and xs[0] == xs[1] == xs[2] == xs[3]:
        return xs[0]
    if len(xs) == 4 and xs[1] == xs[3]:
        xs = [xs[0], xs[1], xs[2]]
    return sep.join(xs)


def num(v):
    return v.replace("px", "") if isinstance(v, str) else v


def radius(g):
    b = g["box"]
    cs = [b["borderTopLeftRadius"], b["borderTopRightRadius"], b["borderBottomRightRadius"], b["borderBottomLeftRadius"]]
    if all(c == "0px" for c in cs):
        return "-"
    if len(set(cs)) == 1:
        return num(cs[0])
    return " ".join(num(c) for c in cs)


def border(g):
    """逐边给出有边的边（下 1 solid #E5E5E5）；四边相同时只写一次。"""
    b = g["box"]
    parts = []
    for name, side in (("上", "Top"), ("右", "Right"), ("下", "Bottom"), ("左", "Left")):
        if b["border" + side + "Style"] != "none" and b["border" + side + "Width"] != "0px":
            parts.append((name, "{} {} {}".format(num(b["border" + side + "Width"]), b["border" + side + "Style"],
                                                  hexc(b["border" + side + "Color"]))))
    if not parts:
        return "-"
    if len(parts) == 4 and len(set(x[1] for x in parts)) == 1:
        return parts[0][1]
    return "；".join(name + " " + text for name, text in parts)


def pair(a, b):
    a, b = hexc(a), hexc(b)
    return a if a == b else "{} / {}".format(a, b)


def key_of(g):
    """浅深合并键：布局与字体度量（颜色、背景、边框色、阴影除外）。"""
    f, b, l = g["font"], g["box"], g["layout"]
    return json.dumps([g["tag"], g["classes"], f["fontSize"], f["fontWeight"], f["lineHeight"], f["letterSpacing"], l],
                      ensure_ascii=False, sort_keys=True)


def explicit(e):
    """作者显式声明的宽 / 高（W40 × H20）；没有声明则内容撑出，记 —。"""
    parts = []
    if "ew" in e:
        parts.append("W" + str(num(e["ew"])))
    if "eh" in e:
        parts.append("H" + str(num(e["eh"])))
    return " × ".join(parts) or "—"


def firsts(surface):
    out = {}
    for i, e in enumerate(surface.get("elements", [])):
        out.setdefault(e["g"], (e, i))
    return out


def verify(doc, name):
    """自检：elements[].g 必须是元素自身所属组的序号（面根元素应为 0）。"""
    bad = []
    for key, s in doc["surfaces"].items():
        groups = s["groups"]
        for e in s["elements"]:
            g = groups[e["g"]]
            if not e["p"]:
                if e["g"] != 0:
                    bad.append((key, "面根", e["g"], "0"))
                continue
            want = g["tag"] + ("." + g["classes"].replace(" ", ".") if g["classes"] else "")
            tail = e["p"].split(" > ")[-1].split("[")[0]
            if tail != want:
                bad.append((key, e["p"][-40:], e["g"], want))
    if bad:
        raise SystemExit("{}：{} 个元素的 g 与自身「标签.类」不符（如 {}），基线数据不可用，请重跑 node extract.mjs".format(
            name, len(bad), bad[0]))
    return sum(len(s["elements"]) for s in doc["surfaces"].values())


def render(surf_l, surf_d):
    groups_l = surf_l["groups"]
    dark = {}
    for g in surf_d.get("groups", []):
        dark.setdefault(key_of(g), g)
    fl = firsts(surf_l)
    lines = ["| # | 元素 | 数量 | 首实例 x,y · 宽×高 | 显式尺寸 | 文本样例 | 字号/字重/行高 | 文字色 浅/深 | 背景 浅/深 | 圆角 | 边框 | 内边距 |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for gi, g in enumerate(groups_l):
        d = dark.get(key_of(g), {})
        e = fl.get(gi, ({}, None))[0]
        if e:
            x, y, w, h = e["b"]
            geo = "{},{} · {}×{}".format(int(x) if x == int(x) else x, int(y) if y == int(y) else y,
                                        int(w) if w == int(w) else w, int(h) if h == int(h) else h)
            path = e.get("p", "")
            fixed = explicit(e)
        else:
            geo, path, fixed = "-", "", "—"
        tail = path.split(" > ")[-1] if path else g["tag"] + ("." + g["classes"] if g["classes"] else "")
        f, b = g["font"], g["box"]
        df, db = d.get("font", {}), d.get("box", {})
        txt = (g.get("sample") or "").replace("|", "\\|")
        lines.append("| {} | `{}` | {} | {} | {} | {} | {}/{} {} | {} | {} | {} | {} | {} |".format(
            gi + 1, tail, g["n"], geo, fixed, txt, num(f["fontSize"]), f["fontWeight"],
            box(f["lineHeight"]) if f["lineHeight"] != "normal" else "-",
            pair(f["color"], df.get("color", f["color"])),
            pair(b["backgroundColor"], db.get("backgroundColor", b["backgroundColor"])),
            radius(g), border(g),
            box(" ".join([g["layout"]["paddingTop"], g["layout"]["paddingRight"], g["layout"]["paddingBottom"], g["layout"]["paddingLeft"]]))))
    return lines


def main():
    L = json.load(open(os.path.join(HERE, "prototype-styles.light.json"), encoding="utf-8"))
    D = json.load(open(os.path.join(HERE, "prototype-styles.dark.json"), encoding="utf-8"))
    vl, vd = L["meta"]["vars"], D["meta"]["vars"]
    n_l, n_d = verify(L, "浅色"), verify(D, "深色")
    md = ["# 原型样式标注表（视觉基线·人读版）", "",
          "- 数据源：`prototype-styles.light.json` / `prototype-styles.dark.json`，由 `extract-styles.js` 从 "
          "`design-mockup/index.html` 的计算样式导出；本文件由 `render-tables.py` 生成，**不要手改**。",
          "- 口径：CSS 逻辑像素，与显示缩放无关；位置为面内坐标（原点见各节）。",
          "- 颜色列「浅 / 深」两值相同只给一个；「透」= 透明，「-」= 无。",
          "- 同一样式组的多个实例合并成一行（「数量」列），位置与尺寸取第一个实例。",
          "- **哪些数能跨机器用**：字号/字重/行高/颜色/内边距/圆角/边框与「显式尺寸」列的值是作者写死的，"
          "与机器无关；「宽×高」里没有显式声明的部分（「显式尺寸」列为 —）由文本行盒撑出，"
          "**随平台字体与浏览器版本浮动**（同一原型换一个 Chrome 版本，1032 个元素里 491 个纵坐标相差最多 3.5px、"
          "258 个高度相差最多 6px）。本表在 macOS 上提取，这类尺寸只供阅读定位；与实现逐元素比盒尺寸时，"
          "用目标机器现场提取的数据（`index.html?extract=<保存端>`）。",
          "- 「显式尺寸」里写成百分比的（如 W100%、W62%）是相对尺寸：数值本身不比，按盒级的位置与尺寸比。",
          "- 自检通过：浅色 {} 个、深色 {} 个元素的「所属样式组」对应关系全部一致。".format(n_l, n_d), "",
          "## 设计令牌", "", "| 变量 | 浅色 | 深色 |", "|---|---|---|"]
    for k in sorted(vl):
        md.append("| `{}` | `{}` | `{}` |".format(k, vl[k], vd.get(k, "-")))
    total = 0
    for key in ORDER:
        sl, sd = L["surfaces"].get(key), D["surfaces"].get(key)
        if not sl:
            continue
        n = sl.get("count", len(sl.get("elements", [])))
        total += n
        root = sl["rootBox"]
        md += ["", "## {}（`{}`）".format(TITLES.get(key, key), key), "",
               "根选择器 `{}`，坐标原点 `{}`，根盒 x={}, y={}, {}×{}；{} 个元素 / {} 个样式组。".format(
                   sl["selector"], sl["origin"], root[0], root[1], int(root[2]), int(root[3]), n, len(sl["groups"])), ""]
        md += render(sl, sd or {"groups": []})
    md += ["", "## 交互态规则（默认态未渲染，按样式表规则对照）", "",
           "声明为原型作者书写原文（保留简写）；解析值为把 `var()` 按本主题令牌替换后的结果。"
           "依赖元素局部变量的（如标签的 `--pc`）保持原样，其真实取值见各面默认态数据。", "",
           "| 选择器 | 声明 | 解析值（浅色） | 解析值（深色） |", "|---|---|---|---|"]
    interactive = (":hover", ":active", ":focus", ":disabled", ":checked", ".selected", ".danger", ".disabled")
    for r, rd in zip(L["meta"]["cssRules"], D["meta"]["cssRules"]):
        sel = r.get("selector", "")
        if "note" in r or not any(s in sel for s in interactive):
            continue

        def join(dct):
            return "; ".join("{}: {}".format(k, v) for k, v in dct.items()).replace("|", "\\|")

        md.append("| `{}` | `{}` | `{}` | `{}` |".format(
            sel.replace("|", "\\|"), join(r.get("decl", {})), join(r.get("resolved", {})), join(rd.get("resolved", {}))))
    md += ["", "## 图标定义（`<symbol>`，16×16 线稿 stroke 1.4）", "", "| id | 图形 |", "|---|---|"]
    for sym in L["meta"]["symbols"]:
        shapes = []
        for it in sym["items"]:
            a = " ".join('{}="{}"'.format(k, v) for k, v in it.items() if k != "tag")
            shapes.append("<{} {}>".format(it["tag"], a).strip())
        md.append("| `{}` | `{}` |".format(sym["id"], " ".join(shapes).replace("|", "\\|")))
    open(OUT, "w", encoding="utf-8").write("\n".join(md) + "\n")
    print("写出", os.path.basename(OUT), "行数", len(md), "元素合计", total)


if __name__ == "__main__":
    main()
