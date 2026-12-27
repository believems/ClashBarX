#!/usr/bin/env python3
"""page-logs 映射生成（行级定位从 dump 实算；一次性脚本）。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
d = json.load(open("visual-align-assets/runs/before/dump/light.json", encoding="utf-8"))
ies = d["surfaces"]["page-logs"]["elements"]
seq = {}
for e in ies:
    k = (e["type"], e.get("classes") or "")
    seq[k] = seq.get(k, 0) + 1
    e["_idx"] = seq[k]
L = "div.card.log-table-wrap > table.log-table > tbody > tr.log-line"


def e_(proto, impl, waive=None, why=None):
    r = {"proto": proto, "impl": impl}
    if waive:
        r["waive"] = waive
        r["why"] = why
    return r


def ty(t, c, i):
    return {"type": t, "classes": c, "index": i}


DATA = "日志为运行期数据值（真实 mihomo/应用日志，原型为演示文案）"
entries = [
    e_("div.infobar", None, ["all"], "实现日志页无「实时滚动」提示条（结构差距，B7/A11 取证记录）"),
    e_("div.infobar > span.grow", None, ["all"], "同上"),
    e_("div.infobar > button.icon-btn", None, ["all"], "同上"),
    e_("div.action-row[1]", ty("StackPanel", "", 2)),
    e_("div.action-row[1] > span.page-title", ty("TextBlock", "page-title", 1)),
    e_("div.action-row[1] > div.seg[1]", ty("Border", "seg", 1)),
    e_("div.action-row[1] > div.seg[1] > button.on[1]", ty("ToggleButton", "seg-item", 1)),
    e_("div.action-row[1] > div.seg[1] > button.on[2]", ty("ToggleButton", "seg-item", 2)),
    e_("div.action-row[1] > div.seg[2]", ty("Border", "seg", 2)),
    e_("div.action-row[1] > div.seg[2] > button[1]", ty("ToggleButton", "seg-item", 3)),
    e_("div.action-row[1] > div.seg[2] > button[2]", ty("ToggleButton", "seg-item", 4)),
    e_("div.action-row[1] > div.seg[2] > button[3]", ty("ToggleButton", "seg-item", 5)),
    e_("div.action-row[1] > span.search-wrap", ty("TextBox", "search", 1), ["box"], "实现搜索框为单 TextBox，无独立 wrap"),
    e_("div.action-row[1] > span.search-wrap > input.field", ty("TextBox", "search", 1)),
    e_("div.action-row[1] > span.pill.pill-muted", ty("ContentControl", "pill", 1), ["text"], "计数数据值+格式（170 vs 128/5000）"),
    e_("div.action-row[2]", None, ["all"], "实现无第二行（A11：全挤一行），内核等级下拉/复制/清空在首行——结构差距取证记录"),
    e_("div.action-row[2] > span.sub", None, ["all"], "实现无「内核等级」标签（A11）"),
    e_("div.action-row[2] > select.field", ty("ComboBox", "", 1)),
    e_("div.action-row[2] > button.btn.btn-sm[1]", ty("Button", "icon-btn", 1), ["text"], "实现为图标钮（复制全部），原型文字钮——A11 结构差距"),
    e_("div.action-row[2] > button.btn.btn-sm[2]", ty("Button", "icon-btn", 2), ["text"], "实现为图标钮（清空）——A11 结构差距"),
    e_("div.card.log-table-wrap", ty("Border", "card", 1)),
    e_("div.card.log-table-wrap > table.log-table", ty("Grid", "", 4)),
    e_("div.card.log-table-wrap > table.log-table > thead", ty("Border", "", 11)),
    e_("div.card.log-table-wrap > table.log-table > thead > tr", ty("Grid", "", 5)),
    e_("div.card.log-table-wrap > table.log-table > thead > tr > th[1]", ty("TextBlock", "sub", 1)),
    e_("div.card.log-table-wrap > table.log-table > thead > tr > th[2]", ty("TextBlock", "sub", 2)),
    e_("div.card.log-table-wrap > table.log-table > thead > tr > th[3]", ty("TextBlock", "sub", 3)),
    e_("div.card.log-table-wrap > table.log-table > thead > tr > th[4]", ty("TextBlock", "sub", 4)),
    e_("div.card.log-table-wrap > table.log-table > tbody", ty("ScrollViewer", "", 2)),
]
# 行级：从 dump 实算每行的源/等级徽章与文本定位
row_starts = [i for i, x in enumerate(ies) if x["type"] == "Border" and x.get("classes") == "svc-row"]
for n in range(1, 13):
    if n > len(row_starts):
        break
    s = row_starts[n - 1]
    end = row_starts[n] if n < len(row_starts) else len(ies)
    seg = ies[s:end]
    pills = [x for x in seg if x["type"] == "ContentControl"]
    texts = [x for x in seg if x["type"] == "TextBlock" and not (x.get("classes") or "").startswith("mono")]
    src_pill, lvl_pill = pills[0], pills[1]
    src_txt = next(x for x in texts if x["_idx"] > src_pill["_idx"] and (x.get("classes") or "") == "")
    lvl_txt = next(x for x in texts if x["_idx"] > lvl_pill["_idx"] and (x.get("classes") or "") == "")
    time_txt = next(x for x in seg if x["type"] == "TextBlock" and "mono sub" in (x.get("classes") or ""))
    msg_txt = next(x for x in seg if x["type"] == "TextBlock" and (x.get("classes") or "") == "mono")
    src_loc = ty("ContentControl", src_pill.get("classes") or "", src_pill["_idx"])
    lvl_loc = ty("ContentControl", lvl_pill.get("classes") or "", lvl_pill["_idx"])
    proto_src = ["Mihomo", "Mihomo", "Mihomo", "ClashBarX", "ClashBarX", "ClashBarX",
                 "Mihomo", "Mihomo", "Mihomo", "ClashBarX", "Mihomo", "ClashBarX"][n - 1]
    proto_lvl = ["INFO", "INFO", "INFO", "INFO", "INFO", "INFO",
                 "INFO", "WARNING", "INFO", "INFO", "ERROR", "INFO"][n - 1]
    proto_src_path = "span.pill.pill-accent.src-b" if proto_src == "Mihomo" else "span.pill.pill-muted.src-b"
    proto_lvl_path = {"INFO": "span.pill.pill-muted.src-b", "WARNING": "span.pill.pill-warn.src-b",
                      "ERROR": "span.pill.pill-danger.src-b"}[proto_lvl]
    entries += [
        e_(f"{L}[{n}]", ty("Border", "svc-row", n)),
        e_(f"{L}[{n}] > td.t-time", ty("TextBlock", "mono sub", time_txt["_idx"]), ["text"], DATA),
        e_(f"{L}[{n}] > td[1]", src_loc, ["box"], "实现无单元格包裹层（Grid 列直排）"),
        e_(f"{L}[{n}] > td[1] > {proto_src_path}", src_loc, ["text"], "文本在子 TextBlock 条比"),
        e_(f"{L}[{n}] > td[1] > {proto_src_path}", ty("TextBlock", "", src_txt["_idx"]), ["box", "state"], "盒/态在徽章容器条比"),
        e_(f"{L}[{n}] > td[2]", lvl_loc, ["box"], "实现无单元格包裹层"),
        e_(f"{L}[{n}] > td[2] > {proto_lvl_path}", lvl_loc, ["text"], "文本在子 TextBlock 条比"),
        e_(f"{L}[{n}] > td[2] > {proto_lvl_path}", ty("TextBlock", "", lvl_txt["_idx"]), ["box", "state"],
           "盒/态在徽章容器条比；等级文案= G7 证据（info vs INFO）"),
        e_(f"{L}[{n}] > td.msg-td", ty("TextBlock", "mono", msg_txt["_idx"]), ["text"], DATA),
    ]
m["surfaces"]["page-logs"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-logs entries:", len(entries))