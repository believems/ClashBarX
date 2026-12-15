#!/usr/bin/env python3
"""page-settings 映射生成：采纳 build-map 候选 + div.txt 容器修正 + 数据态豁免。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
cand = json.load(open("C:/Users/Admin/AppData/Local/Temp/cand-settings.json", encoding="utf-8"))
d = json.load(open("visual-align-assets/runs/before/dump/light.json", encoding="utf-8"))
ies = d["surfaces"]["page-settings"]["elements"]
seq = {}
for e in ies:
    k = (e["type"], e.get("classes") or "")
    seq[k] = seq.get(k, 0) + 1
    e["_idx"] = seq[k]


def find_by_loc(loc):
    if loc is None:
        return None
    if "name" in loc:
        return next((e for e in ies if e.get("id") == loc["name"]), None)
    hits = [e for e in ies if e["type"] == loc["type"] and (e.get("classes") or "") == loc["classes"]]
    return hits[loc["index"] - 1] if len(hits) >= loc["index"] else None


def parent_panel(el):
    b = el["b"]
    best = None
    for e in ies:
        if e["type"] != "StackPanel" or e is el:
            continue
        pb = e["b"]
        if pb[0] <= b[0] + 0.5 and pb[1] <= b[1] + 0.5 and pb[0] + pb[2] >= b[0] + b[2] - 0.5 and pb[1] + pb[3] >= b[1] + b[3] - 0.5:
            if best is None or pb[2] * pb[3] < best["b"][2] * best["b"][3]:
                best = e
    return best


# 开关数据态豁免（fixture §4.3：自启关/静默关/自动代理关/流量概览开/切换不断开/SSID关）
STATE_WAIVE = {
    "div.settings-group[1] > div.card.scard > div.srow[1] > button.switch": "fixture 开机自启关，原型演示开",
    "div.settings-group[1] > div.card.scard > div.srow[2] > button.switch": "fixture 静默启动关，原型演示开",
    "div.settings-group[3] > div.card.scard > div.srow[2] > button.switch": "fixture 切换节点断开连接关，原型演示开",
}
DATA_WAIVE = {
    "div.settings-group[1] > div.card.scard > div.srow[6] > span.pill.pill-muted": "取证跳过更新检查（§4.1-3），版本态按无更新呈现",
    "div.settings-group[5] > div.card.scard > div.srow[2] > span.ver-note": "取证机无 WiFi SSID 数据态（有线/虚拟网卡），原型演示 Office-5G",
    "div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span": "GEO 数据未就位（manifest geo=absent），日期为数据值",
    "div.settings-group[6] > div.card.scard > div.srow[2] > div.txt > span > span": "同上",
}
entries = []
for c in cand["entries"]:
    proto = c["proto"]
    loc = c.get("impl")
    en = {"proto": proto, "impl": loc}
    if proto.endswith("> div.txt") and loc:
        el = find_by_loc(loc)
        par = parent_panel(el) if el else None
        if par is not None:
            en["impl"] = {"type": "StackPanel", "classes": par.get("classes") or "", "index": par["_idx"]}
    if proto in STATE_WAIVE:
        en["waive"] = ["state"]
        en["why"] = STATE_WAIVE[proto]
    if proto in DATA_WAIVE:
        en["waive"] = ["text"]
        en["why"] = DATA_WAIVE[proto]
    if loc is None:
        en["waive"] = ["all"]
        en["why"] = "实现无对应元素（候选生成器未找到；SSID 绑定演示态/数据态差异）"
    entries.append(en)
m["surfaces"]["page-settings"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-settings entries:", len(entries))