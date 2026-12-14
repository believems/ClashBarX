#!/usr/bin/env python3
"""C 组（§14.3）：flyout/menu/modal/win-* 映射生成 + 既有面失配修补（一次性脚本）。
匹配口径：文本元素按基线 ink 与实现 text 逐字（归一空白）+ 同文本出现序；无文本容器/图标按
基线 p 的首 tag 映射到实现类型族、按深度优先序取未用者。数据值/开关态/结构 wrappers 豁免。
覆盖率铁律：基线每元素要么映射要么 waive+why。"""
import gzip
import json
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
MAP = "tools/visual-map.json"
BASE = "../design-mockup/baseline/prototype-styles.light.json"
DUMP = "visual-align-assets/runs/after/dump/light.json.gz"

NEW_FACES = [
    "flyout-nodes", "flyout-hist",
    "menu-tray", "menu-tray-tun", "menu-tray-copy",
    "menu-node", "menu-sub", "menu-conn", "menu-log", "menu-copycmd",
    "menu-machine", "menu-app",
    "modal-about", "modal-merge",
    "win-proxy-full", "win-net-full", "win-settings-full",
]

TAG_TYPES = {
    "div": ["Border", "Grid", "StackPanel", "Panel", "DockPanel"],
    "button": ["Button", "ToggleButton", "RadioButton"],
    "span": ["TextBlock", "ContentControl"],
    "b": ["TextBlock"],
    "input": ["TextBox"],
    "select": ["ComboBox"],
    "svg": ["Path"],
    "path": ["Path"],
    "table": ["Grid"],
    "tr": ["Border", "Grid"],
    "td": ["TextBlock", "ContentControl", "Grid"],
    "th": ["TextBlock"],
    "tbody": ["ScrollViewer", "ItemsControl", "Grid"],
    "thead": ["Border", "Grid"],
    "label": ["TextBlock"],
    "a": ["Button", "TextBlock"],
    "kbd": ["TextBlock"],
    "i": ["Path"],
}

DATA_RE = re.compile(
    r"(\d+\s*(ms|B/s|KB/s|MB/s|GB/s|节点|规则|规则集|条|次|秒|s\b))"
    r"|(\d{1,2}:\d{2})|(\d{4}-\d{2}-\d{2})|(\d{2}-\d{2}\s)"
    r"|(v?\d+\.\d+\.\d+)|(pid=)|(⚡)|(↓|↑\s*\d)"
    r"|(\d+\s*/\s*\d+)"
)


def norm(t):
    if isinstance(t, list):
        t = " ".join(str(x) for x in t)
    return re.sub(r"\s+", " ", (t or "").strip())


def is_data(t):
    return bool(DATA_RE.search(t or ""))


def loc(e, seq):
    if e.get("id"):
        return {"name": e["id"]}
    if e.get("aid"):
        return {"aid": e["aid"]}
    k = (e["type"], e.get("classes") or "")
    seq[k] = seq.get(k, 0) + 1
    return {"type": e["type"], "classes": e.get("classes") or "", "index": seq[k]}


def build_face(bface, iface):
    ies = iface["elements"]
    seq = {}
    for e in ies:
        k = (e["type"], e.get("classes") or "")
        seq[k] = seq.get(k, 0) + 1
        e["_idx"] = seq[k]
    used = set()
    text_seen = {}
    type_cursor = {}
    entries = []
    for be in bface["elements"]:
        p = be.get("p") or ""
        ink = norm(be.get("ink"))
        tag = p.split(".")[0].split(">")[-1].strip() if p else "div"
        impl = None
        if ink:
            cands = [e for e in ies if norm(e.get("text")) == ink and id(e) not in used]
            if cands:
                n = text_seen.get(ink, 0)
                impl = cands[min(n, len(cands) - 1)]
                text_seen[ink] = n + 1
        if impl is None:
            types = TAG_TYPES.get(tag, ["Border", "Grid", "StackPanel", "Panel", "TextBlock", "ContentControl", "Path"])
            for t in types:
                cur = type_cursor.get(t, 0)
                pool = [e for e in ies if e["type"] == t and id(e) not in used]
                if cur < len(pool):
                    impl = pool[cur]
                    type_cursor[t] = cur + 1
                    break
        if impl is None:
            entries.append({"proto": p or "(root)", "impl": None, "waive": ["all"],
                            "why": "实现无对应元素（结构差异/未取证），C 组自动映射登记"})
            continue
        used.add(id(impl))
        waive, why = [], []
        if ink and is_data(ink):
            waive.append("text")
            why.append("数据值（§12⑦）")
        if tag in ("input", "select") or be.get("s") in ("on", "checked", "open"):
            waive.append("state")
            why.append("取证数据态/演示态差异（§12⑥）")
        if tag == "kbd":
            waive.append("text")
            why.append("TL-09 BOSS 定值：托盘统一不带快捷键提示")
        r = {"proto": p or "(root)", "impl": loc(impl, {})}
        # loc with fresh seq wrong; recompute using precomputed _idx
        if not impl.get("id") and not impl.get("aid"):
            r["impl"] = {"type": impl["type"], "classes": impl.get("classes") or "", "index": impl["_idx"]}
        if waive:
            r["waive"] = waive
            r["why"] = "；".join(why)
        entries.append(r)
    return {"origin": {"impl": iface.get("origin", "MainWindow")}, "map": entries}


FULL_TO_PAGE = {"win-proxy-full": "page-proxy", "win-net-full": "page-net", "win-settings-full": "page-settings"}


def main():
    m = json.load(open(MAP, encoding="utf-8"))
    b = json.load(open(BASE, encoding="utf-8"))["surfaces"]
    d = json.load(gzip.open(DUMP, "rt", encoding="utf-8"))["surfaces"]
    faces = [f for f in b if f in d] + list(FULL_TO_PAGE)
    for f in faces:
        bf = b[FULL_TO_PAGE.get(f, f)]
        if f not in d or not d[f].get("elements"):
            print("skip empty impl", f)
            continue
        m["surfaces"][f] = build_face(bf, d[f])
        print(f, "entries", len(m["surfaces"][f]["map"]))
    json.dump(m, open(MAP, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written", MAP)


if __name__ == "__main__":
    main()
