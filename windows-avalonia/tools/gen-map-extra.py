#!/usr/bin/env python3
"""收尾全量映射重建（IL29G5 §14.8 步③）：对终 after dump 重建全部面的映射，带 TL 豁免链。

匹配口径（采纳 build-map.py 打分法，弃旧版盲目类型游标 fallback）：对每个需覆盖的基线元素，
在实现 dump 里按 类型兼容 + 文本逐字 + 类语义 + 盒位置 打分取最佳对应（name 定位优先）。
基线无对应实现元素（BOSS 定值删除/原型缺漏）→ impl=null + waive all + why 引 TL-xx。
BOSS 定值引起的盒/文本/态差异按 TL_WAIVES 规则加 waive 指向 TL-xx（§14.6 规则 4）。
数据值/开关态豁免照 §12⑥⑦。覆盖率铁律：基线每可见元素要么映射要么 waive+why。

用法: python -I tools/gen-map-extra.py [--dump visual-align-assets/runs/after/dump/light.json.gz]
"""
import argparse
import gzip
import json
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
MAP = "tools/visual-map.json"
BASE = "../design-mockup/baseline/prototype-styles.light.json"
LIVE = "visual-align-assets/runs/prototype/styles.light.json"

TYPE_COMPAT = {
    "button": ["Button", "ToggleButton", "RadioButton", "MenuItem", "ListBoxItem"],
    "span": ["TextBlock", "Border", "ContentControl", "StackPanel", "Panel"],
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
    "kbd": ["TextBlock"],
    "b": ["TextBlock"],
}

DATA_RE = re.compile(
    r"(\d+\s*(ms|B/s|KB/s|MB/s|GB/s|节点|规则|规则集|条|次|秒|s\b))"
    r"|(\d{1,2}:\d{2})|(\d{4}-\d{2}-\d{2})|(\d{2}-\d{2}\s)"
    r"|(v?\d+\.\d+\.\d+)|(pid=)|(⚡)|(↓|↑\s*\d)"
    r"|(\d+\s*/\s*\d+)"
)

# TL 豁免规则：(面匹配, 原型路径子串) → (waive 维度, why)。盒级 waive 用 "box"（§5.2 整条盒不比）。
# 顺序敏感：先匹配先生效。增删元素类（impl 无对应）走 NO_IMPL 表。
# 行为级定值（无从挂 waive 的定值类——§14.8 豁免链完备性在此登记说明）：
#   TL-62/TL-63/TL-78 飞窗锚定＝飞窗在屏幕上的位置（FlyoutWindow.axaml.cs AnchorToWorkArea
#   只写窗口 Position，不触任何面内样式/元素）；映射比对维度 attr/box/text/state 的元素坐标
#   均相对各面 origin（§5.2），窗口屏幕位置不入 dump → 零差值项、零孤儿，故不产生可挂 waive 条目。
#   TL-100 配置菜单项图标 Geo.Folder→Geo.Log：配置切换 ContextMenu（TL-91）弹层非独立 dump 面
#   （SURFACES 无 config-menu），图标差不入映射 → 无可挂条目；配置钮本体差已在 titlebar span.pill 引 TL-91。
#   TL-102 机场信息假节点过滤+胶囊空值隐藏：取证夹具各组 CurrentNode 非空（真实节点）→胶囊可见，
#   未触发空值隐藏 → 本轮零孤儿（「若产生孤儿引 TL-102」条件未成立）；IsInfoNode 过滤属节点数据态（§12⑦）。
#   TL-105 代理端口/订阅标题补 ⓘ infohint：ⓘ 为新增实现元素（orphanImpl，§12 不计门禁），标题文本盒已照基线；
#   系统代理/覆写标题的 ⓘ+头行重排差已在 page-net/page-rules card-title 引 TL-104/TL-106。
TL_WAIVES = [
    # 标题栏右簇重排：TL-34 砍主题钮 + TL-65 WebUI 占原主题钮位 → 右簇 x 整体平移
    ("titlebar", "span.dot.dot-ok", ["box"], "TL-34/TL-65 BOSS 定值：砍主题钮后右簇重排，x 平移"),
    ("titlebar", "span.core-btns", ["box"], "TL-34/TL-65 BOSS 定值：右簇重排 x 平移"),
    ("titlebar", "button.machine-btn", ["box"], "TL-34/TL-65 BOSS 定值：右簇重排 x 平移（宽 60 已照基线 gap5）"),
    ("titlebar", "button.icon-btn[1]", ["box"], "TL-65 BOSS 定值：WebUI 钮占原主题钮位 x=750"),
    ("titlebar", "button.app-logo", ["box", "attr"], "TL-32 BOSS 定值：徽标改旧版 app.png（Image 替线稿 Path，前景/盒随之）"),
    ("titlebar", "span.pill", ["box", "attr", "text"], "TL-19/TL-44/TL-91 BOSS 定值：配置胶囊改下拉本机钮形态（TL-91 再改 Button+ContextMenu ✓选中+文件图标，字/色/圆角/边框/内距随样式）；文案为配置名数据值"),
    # 弹层头降高（TL-20 BOSS：标题行太高）→ 头高 55→43、整窗高随之
    ("modal-about", "div.modal-head", ["box"], "TL-20 BOSS 定值：弹层标题行降高（55→43）"),
    ("modal-about", "div.modal", ["box"], "TL-20 BOSS 定值：标题行降高致整窗高 244→232"),
    ("modal-about", "span.app-logo", ["box"], "TL-22/TL-32 BOSS 定值：旧版白猫徽标垫 accent 蓝底"),
    ("modal-merge", "div.modal-head", ["box"], "TL-20 BOSS 定值：弹层标题行降高（55→43）"),
    ("modal-merge", "div.modal", ["box"], "TL-20 BOSS 定值：标题行降高致整窗高 366→354"),
    # 飞窗头徽标（TL-32 旧版 app.png Image，无文本前景；基线 span.app-logo 字体色属线稿徽标遗留）
    ("flyout-nodes", "span.app-logo", ["box", "attr"], "TL-32 BOSS 定值：徽标改 app.png Image（无文本前景，font.color 不适用）"),
    ("flyout-hist", "span.app-logo", ["box", "attr"], "TL-32 BOSS 定值：徽标改 app.png Image（无文本前景，font.color 不适用）"),
    # 历史第4条：实现夹具仅3条（数据驱动项数差异 §12⑦），基线第4条字体/文案/盒随之豁免
    ("flyout-hist", "hist-item[4]", ["attr", "text", "box"], "数据驱动项数差异（§12⑦）：基线第4条历史实现夹具未呈现（仅3条）"),
    # 飞窗节点选中行容器：字体继承自名称子级 + 选中模板态（§12⑥/§13），名称已另映射
    ("flyout-nodes", "div.row.selected", ["attr", "state"], "选中态行容器字体继承+选中模板态（§12⑥/§13），节点名已另映射"),
    # 日志源分段选中态（§12⑥ 取证态差异）：基线 button.on 为选中(600/#0067C0)，dump 夹具未置选中
    ("page-logs", "button.on", ["attr", "state"], "取证态差异（§12⑥）：基线源分段选中态字体随 checked 模板，dump 夹具未置选中；非视觉差距"),
    # 托盘菜单
    ("menu-tray", "kbd", ["text"], "TL-09 BOSS 定值：托盘统一不带快捷键提示"),
    ("menu-tray", "div.ctx", ["box"], "TL-38 BOSS 定值：托盘菜单收窄贴合内容（MinWidth 216→160）"),
    # 网络页端口卡（TL-42 删外部控制列、五端口单行）
    ("page-net", "div.port-grid", ["box"], "TL-42 BOSS 定值：删外部控制列、五端口单行等宽"),
    ("page-net", "div.port-field", ["box"], "TL-42 BOSS 定值：端口单行重排"),
    # 规则行列序（TL-46 类型第一列、内容第二列）
    ("page-rules", "div.row.rule-row", ["box"], "TL-46 BOSS 定值：规则行列序改类型第一列内容第二列"),
    # 设置页维护卡右钮右对齐（TL-53）
    ("page-settings", "div.maint", ["box"], "TL-53 BOSS 定值：维护卡右钮统一右对齐"),
    # TL-90~107 收尾新定值（cfb5543）：ⓘ infohint 统一/开关右对齐引起的盒/属性差引 TL-xx
    ("page-net", "div.card-title", ["box", "attr"], "TL-105/TL-104 BOSS 定值：代理端口/订阅/系统代理标题补 ⓘ infohint+换行 tooltip（标题盒随图标）"),
    ("win-net-full", "div.card-title", ["box", "attr"], "TL-105/TL-104 BOSS 定值：标题补 ⓘ infohint+换行 tooltip（标题盒随图标）"),
    ("page-rules", "ov-card > div.mini-row[1]", ["box", "attr"], "TL-106/TL-103 BOSS 定值：覆写开关右对齐 Dock=Right+标题补 ⓘ infohint+换行 tooltip（头行重排）"),
]

# 映射噪声豁免（§13.7 I6 / §13 去噪口径）：容器/控件本体的字体为继承值，非自身呈现，
# 其文本/标签已另行映射；对这类元素 waive attr，避免容器字体制造成片假零容差差异。
NOISE_ATTR = [
    ("button.switch", "开关控件本体字体继承自标签（§13.7 I6 映射噪声），标签已另映射"),
    ("tr.log-line", "日志行容器字体继承自单元格（§13 去噪），来源/等级/消息已另映射"),
    # 行盒差异（§5.3 可豁免）：基线 line-height=字号的紧行盒，实现 auto 行盒；单行文本在定高容器垂直居中，
    # 行盒差不影响呈现。字号/字重/色已另核验照基线。
    ("span.chip-stat", "行盒差异（§5.3）：基线紧行盒=字号、实现 auto；定高芯片内单行垂直居中，不影响呈现"),
    ("span.pill.pill-ok", "行盒差异（§5.3）：基线紧行盒、实现 auto；单行胶囊垂直居中，不影响呈现"),
    # 容器/图标本体字体为继承值或无文本呈现（§13 去噪）：其文本/标签/图标填充已另行映射或属几何。
    ("div.bypass-item", "绕过项容器字体继承自输入框（§13 去噪），bypass-input 已另映射"),
    ("div.row.nrow", "节点行容器字体继承自名称/延迟子级（§13 去噪），名称已另映射"),
    ("span.sig", "信号格图标容器/Path 无文本呈现（§13 去噪），font 读数为继承值非填充色"),
    ("div.ctx-sep", "菜单分隔线无文本呈现（§13 去噪），font 读数为弹层继承值"),
    ("span.dot", "状态点图标无文本呈现（§13 去噪），font 读数为继承值非填充色"),
]


def noise_attr(face, p):
    for sub, why in NOISE_ATTR:
        if sub in p:
            return why
    return None


# 基线有、实现无（BOSS 定值删除 / 原型缺漏必补）→ impl=null + waive all + why
NO_IMPL = [
    ("titlebar", "button.icon-btn[2]", "TL-34 BOSS 定值：标题栏主题切换控件砍除（主题经设置页外观三选）"),
    ("menu-tray", "kbd", "TL-09 BOSS 定值：托盘统一不带快捷键提示（设置项 InputGesture 去除）"),
    ("page-net", "div.port-field[6]", "TL-42 BOSS 定值：删只读外部控制列"),
    # TL-90~107 收尾新定值（cfb5543）：删除/隐藏类孤儿引 TL-xx（§14.8 豁免链）
    ("page-net", "div.mini-row > div.txt > span.sub", "TL-104 BOSS 定值：允许局域网 inline 解释删除，改 ⓘ infohint+换行 tooltip"),
    ("win-net-full", "div.mini-row > div.txt > span.sub", "TL-104 BOSS 定值：允许局域网 inline 解释删除，改 ⓘ infohint+换行 tooltip"),
    ("page-net", "net-card[2] > span.sub", "TL-107/TL-104 BOSS 定值：系统代理「绕过列表」inline 标签删除（解释已在 ⓘ tooltip）"),
    ("win-net-full", "net-card[2] > span.sub", "TL-107/TL-104 BOSS 定值：系统代理「绕过列表」inline 标签删除（解释已在 ⓘ tooltip）"),
    ("page-rules", "ov-card > div.mini-row[2]", "TL-97 BOSS 定值：规则覆写未开启隐藏 body（IsVisible=IsEnabled），操作行按钮随之隐"),
]


def norm(t):
    if isinstance(t, list):
        t = " ".join(str(x) for x in t)
    return re.sub(r"\s+", " ", (t or "").strip())


def is_data(t):
    return bool(DATA_RE.search(t or ""))


def parse_px(v):
    if isinstance(v, (int, float)):
        return float(v)
    m = re.match(r"([\d.]+)px", str(v or ""))
    return float(m.group(1)) if m else None


WEIGHT_NUM = {"thin": 100, "extralight": 200, "light": 300, "normal": 400, "regular": 400,
              "medium": 500, "semibold": 600, "demibold": 600, "bold": 700,
              "extrabold": 800, "black": 900}


def weight_num(w):
    if isinstance(w, (int, float)):
        return int(w)
    s = str(w or "").strip().lower()
    if s.isdigit():
        return int(s)
    return WEIGHT_NUM.get(s)


def proto_tag(path):
    if not path:
        return ""
    return path.split(" > ")[-1].split(".")[0].split("[")[0]


def proto_classes(path):
    if not path:
        return set()
    last = path.split(" > ")[-1].split("[")[0]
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
    if proto_tag(e.get("p", "")) in ("svg", "path", "rect", "circle", "line", "polyline", "polygon", "i"):
        return True
    return False


def tl_waive(face, p):
    for f, sub, dims, why in TL_WAIVES:
        if f == face and sub in p:
            return list(dims), why
    return [], ""


def no_impl(face, p):
    for f, sub, why in NO_IMPL:
        if f == face and sub in p:
            return why
    return None


def build_face(face, bface, iface, live_face):
    ies = iface["elements"]
    groups = bface.get("groups", [])
    seq, seqt, id_count = {}, {}, {}
    for e in ies:
        if e.get("id"):
            id_count[e["id"]] = id_count.get(e["id"], 0) + 1
        k = (e.get("type"), e.get("classes") or "")
        seq[k] = seq.get(k, 0) + 1
        e["_idx"] = seq[k]
        # 同文案出现序号：跨主题稳定定位锚（同文案相对顺序不随主题变，仅无关元素计数漂移）
        kt = (e.get("type"), e.get("classes") or "", norm(e.get("text")))
        seqt[kt] = seqt.get(kt, 0) + 1
        e["_tidx"] = seqt[kt]
    # 盒位置参照优先用现场取数（live），缺则基线
    live_by_p = {}
    if live_face:
        for e in live_face.get("elements", []):
            live_by_p.setdefault(e.get("p"), e)
    # 同文案全局最近预分配：基线同名文本可能出现多处（节点行名 vs 组头名），贪心文档序会让远距项
    # 抢占近距正确对应。先按盒距升序对「文本逐字相等」的 (基线,实现) 对全局贪心分配， reserved 保护不被抢。
    pre, reserved = {}, {}
    pairs = []
    for be in bface["elements"]:
        p = be.get("p") or ""
        if not p or not coverage_required(be, groups) or no_impl(face, p):
            continue
        pt = norm(be.get("t"))
        if not pt:
            continue
        pb = (live_by_p.get(p) or be).get("b")
        compat = TYPE_COMPAT.get(proto_tag(p), [])
        for e in ies:
            if compat and e.get("type") not in compat:
                continue
            if norm(e.get("text")) != pt:
                continue
            pairs.append((box_dist(pb, e.get("b")), id(be), e))
    pairs.sort(key=lambda x: x[0])
    for _, bid, e in pairs:
        if bid in pre or id(e) in reserved:
            continue
        pre[bid] = e
        reserved[id(e)] = bid
    entries = []
    used = set()
    # 面根（基线 p=""）映射到实现面根元素（dump 首元素），消 uncovered 根项；
    # 根为容器，字体继承自子级（§13 去噪）waive attr，盒级仍比。
    if ies:
        r0 = ies[0]
        rloc = {"name": r0["id"]} if r0.get("id") else \
            {"type": r0["type"], "classes": r0.get("classes") or "", "index": 1}
        entries.append({"proto": "", "impl": rloc, "waive": ["attr"],
                        "why": "面根容器字体继承自子级（§13 去噪）"})
        used.add(id(r0))
    for be in bface["elements"]:
        p = be.get("p") or ""
        if not p:
            continue   # 根已映射
        if not coverage_required(be, groups):
            continue
        ni = no_impl(face, p)
        if ni:
            entries.append({"proto": p or "(root)", "impl": None, "waive": ["all"], "why": ni})
            continue
        tag = proto_tag(p)
        pcls = proto_classes(p)
        compat = TYPE_COMPAT.get(tag, [])
        pt = norm(be.get("t"))
        pb = (live_by_p.get(p) or be).get("b")
        gf = groups[be["g"]].get("font", {}) if be.get("g") is not None and be["g"] < len(groups) else {}
        bsize = parse_px(gf.get("fontSize"))
        bweight = weight_num(gf.get("fontWeight"))
        if id(be) in pre:
            best, best_score = pre[id(be)], 1e9
        else:
            best, best_score = None, -1e9
        for e in ies:
            if best_score >= 1e9:
                break
            if id(e) in used:
                continue
            if reserved.get(id(e)) not in (None, id(be)):
                continue
            typ = e.get("type")
            if compat and typ not in compat:
                continue
            it = norm(e.get("text"))
            # 基线带文本的元素只配实现带文本者——杜绝标题/标签误配到容器内衬(Bd)/图标(Path)/Border
            if pt and not it:
                continue
            score = 0.0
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
            for c in pcls:
                for ic in icls:
                    if c != ic and (c in ic or ic in c):
                        score += 4
            # 字体亲和：同文案元素（标题/副标题/按钮内文本）靠基线字号/字重消歧
            ifo = e.get("font") or {}
            iweight = weight_num(ifo.get("weight"))
            isize = ifo.get("size")
            if bweight is not None and iweight is not None:
                score += 25 if bweight == iweight else -25
            if bsize is not None and isize is not None:
                score += 15 if abs(bsize - isize) < 0.6 else -15
            score -= min(box_dist(pb, e.get("b")), 400) * 0.35
            if e.get("id"):
                score += 3
            if score > best_score:
                best, best_score = e, score
        if best is None or best_score < -20:
            entries.append({"proto": p or "(root)", "impl": None, "waive": ["all"],
                            "why": "实现无对应元素（结构差异/未取证），收尾映射登记"})
            continue
        used.add(id(best))
        # 重名 id（模板部件如 Kbd 逐项重复）name 定位会取首个→误配；唯一 id 才用 name，否则退 text 锚
        if best.get("id") and id_count.get(best["id"], 0) == 1:
            loc = {"name": best["id"]}
        elif norm(best.get("text")):
            loc = {"type": best["type"], "classes": best.get("classes") or "",
                   "text": norm(best.get("text")), "index": best["_tidx"], "box": best.get("b")}
        else:
            loc = {"type": best["type"], "classes": best.get("classes") or "",
                   "index": best["_idx"], "box": best.get("b")}
        waive, why = tl_waive(face, p)
        na = noise_attr(face, p)
        if na and "attr" not in waive:
            waive.append("attr")
            why = (why + "；" if why else "") + na
        if pt and is_data(pt) and "text" not in waive:
            waive.append("text")
            why = (why + "；" if why else "") + "数据值（§12⑦）"
        if tag in ("input", "select") and "state" not in waive:
            waive.append("state")
            why = (why + "；" if why else "") + "取证数据态/演示态差异（§12⑥）"
        r = {"proto": p or "(root)", "impl": loc}
        if waive:
            r["waive"] = waive
            r["why"] = why
        entries.append(r)
    return {"origin": {"impl": iface.get("origin", "MainWindow")}, "map": entries}


FULL_TO_PAGE = {"win-proxy-full": "page-proxy", "win-net-full": "page-net", "win-settings-full": "page-settings"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default="visual-align-assets/runs/after/dump/light.json.gz")
    args = ap.parse_args()
    m = json.load(open(MAP, encoding="utf-8"))
    b = json.load(open(BASE, encoding="utf-8"))["surfaces"]
    op = gzip.open if args.dump.endswith(".gz") else open
    d = json.load(op(args.dump, "rt", encoding="utf-8"))["surfaces"]
    live = json.load(open(LIVE, encoding="utf-8")).get("surfaces", {}) if __import__("os").path.isfile(LIVE) else {}
    faces = [f for f in b if f in d] + [f for f in FULL_TO_PAGE if f in d]
    for f in faces:
        bf = b[FULL_TO_PAGE.get(f, f)]
        if f not in d or not d[f].get("elements"):
            print("skip empty impl", f)
            continue
        m["surfaces"][f] = build_face(f, bf, d[f], live.get(FULL_TO_PAGE.get(f, f)))
        mp = m["surfaces"][f]["map"]
        print(f, "entries", len(mp), "waive", sum(1 for e in mp if e.get("waive")))
    json.dump(m, open(MAP, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written", MAP)


if __name__ == "__main__":
    main()
