#!/usr/bin/env python3
"""page-proxy 映射生成（人工复核后的定位表；一次性脚本，产出并入 visual-map.json）。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
P = "div.zone[2] > div.zone-body > div.card.group-card > div.group-body > "
T = "div.proxy-toolbar > "
Z1 = "div.zone[1] > div.zone-body > div.card.prov-card > "
GH = "div.zone[2] > div.zone-body > div.card.group-card > div.group-head > "
C1 = "div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head > "
C2 = "div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head > "


def e(proto, impl, waive=None, why=None):
    d = {"proto": proto, "impl": impl}
    if waive:
        d["waive"] = waive
        d["why"] = why
    return d


def ty(t, c, i):
    return {"type": t, "classes": c, "index": i}


def nm(n):
    return {"name": n}


entries = [
    e(T + "span.page-title", ty("TextBlock", "page-title", 1)),
    e(T + "div.seg", nm("ModeSeg")),
    e(T + "div.seg > button.on", ty("RadioButton", "seg-item", 1)),
    e(T + "div.seg > button[1]", ty("RadioButton", "seg-item", 2)),
    e(T + "div.seg > button[2]", ty("RadioButton", "seg-item", 3)),
    e(T + "button.btn.btn-sm", nm("CopyCommandButton")),
    e(T + "span.tun-ctl", nm("TunSectionRoot")),
    e(T + "span.tun-ctl > button.switch.mini", ty("ToggleButton", "switch mini", 1), ["state"],
      "取证红线：不得开 TUN（方案 §4.3 有意差异，原型默认 TUN 开）"),
    e(T + "span.tun-ctl > span.tun-lbl", ty("TextBlock", "", 2)),
    e(T + "select.field", ty("ComboBox", "sm", 1)),
    e("div.zone[1]", nm("ProxyProvidersRoot")),
    e("div.zone[1] > div.zone-head", ty("StackPanel", "", 5)),
    e("div.zone[1] > div.zone-head > button.zone-caret", ty("Button", "zone-caret", 1)),
    e("div.zone[1] > div.zone-head > span.zone-title", ty("TextBlock", "card-title", 1)),
    e("div.zone[1] > div.zone-head > button.btn.btn-sm", ty("Button", "sm", 2)),
    e("div.zone[1] > div.zone-body", ty("StackPanel", "", 6)),
    e("div.zone[1] > div.zone-body > div.card.prov-card", ty("Border", "card", 1)),
    e(Z1 + "div.prov-row[1]", ty("Border", "prov-row", 1)),
    e(Z1 + "div.prov-row[1] > div.prov-main", ty("StackPanel", "", 9)),
    e(Z1 + "div.prov-row[1] > div.prov-main > span.line1", ty("TextBlock", "", 8)),
    e(Z1 + "div.prov-row[1] > div.prov-main > span.line1 > span.sub", ty("TextBlock", "sub", 1)),
    e(Z1 + "div.prov-row[1] > div.prov-main > span.line2", ty("TextBlock", "sub", 2), ["text"],
      "更新时间为数据值；相对/绝对时间格式差距随 B7 判定"),
    e(Z1 + "div.prov-row[1] > div.prov-usage", None, ["all"],
      "fixture 订阅无流量配额数据（file provider 无 userinfo），原型演示用量条不在取证数据态"),
    e(Z1 + "div.prov-row[1] > div.prov-usage > div.usage", None, ["all"], "同上：无配额数据"),
    e(Z1 + "div.prov-row[1] > div.prov-usage > div.usage > i", None, ["all"], "同上：无配额数据"),
    e(Z1 + "div.prov-row[1] > div.prov-usage > span.quota", None, ["all"], "同上：无配额数据"),
    e(Z1 + "div.prov-row[1] > button.icon-btn.prov-hc", ty("Button", "icon-btn", 2)),
    e(Z1 + "div.prov-row[1] > button.icon-btn.prov-rf", ty("Button", "icon-btn", 1)),
    e(Z1 + "div.prov-row[2]", ty("Border", "prov-row", 2)),
    e(Z1 + "div.prov-row[2] > div.prov-main", ty("StackPanel", "", 11)),
    e(Z1 + "div.prov-row[2] > div.prov-main > span.line1", ty("TextBlock", "", 9), ["text"],
      "第二订阅名数据值（fixture=星辰订阅，原型演示=备用线路）"),
    e(Z1 + "div.prov-row[2] > div.prov-main > span.line1 > span.sub", ty("TextBlock", "sub", 3), ["text"],
      "节点数为数据值（fixture 66，原型演示 18）"),
    e(Z1 + "div.prov-row[2] > div.prov-main > span.line1 > span.pill.pill-warn", None, ["all"],
      "fixture 订阅无到期日数据（原型演示有到期 pill）"),
    e(Z1 + "div.prov-row[2] > div.prov-main > span.line2", ty("TextBlock", "sub", 4), ["text"],
      "更新时间数据值+格式差距同上"),
    e(Z1 + "div.prov-row[2] > div.prov-usage", None, ["all"], "无配额数据（同上）"),
    e(Z1 + "div.prov-row[2] > div.prov-usage > div.usage.danger", None, ["all"], "无配额数据（同上）"),
    e(Z1 + "div.prov-row[2] > div.prov-usage > div.usage.danger > i", None, ["all"], "无配额数据（同上）"),
    e(Z1 + "div.prov-row[2] > div.prov-usage > span.quota", None, ["all"], "无配额数据（同上）"),
    e(Z1 + "div.prov-row[2] > button.icon-btn.prov-hc", ty("Button", "icon-btn", 4)),
    e(Z1 + "div.prov-row[2] > button.icon-btn.prov-rf", ty("Button", "icon-btn", 3)),
    e("div.zone[2]", nm("ProxyGroupsRoot")),
    e("div.zone[2] > div.zone-head", ty("StackPanel", "", 13)),
    e("div.zone[2] > div.zone-head > button.zone-caret", ty("Button", "zone-caret", 2)),
    e("div.zone[2] > div.zone-head > span.zone-title", ty("TextBlock", "card-title", 2)),
    e("div.zone[2] > div.zone-head > label.mini-ctl[1]", ty("StackPanel", "", 14), ["text"], "文本在子 TextBlock 条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[1]", ty("TextBlock", "sub", 5), ["box", "state"], "盒/态在容器条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[1] > button.switch.mini", ty("ToggleButton", "switch mini", 2)),
    e("div.zone[2] > div.zone-head > label.mini-ctl[2]", ty("StackPanel", "", 15), ["text"], "文本在子 TextBlock 条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[2]", ty("TextBlock", "sub", 6), ["box", "state"], "盒/态在容器条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[2] > button.switch.mini", ty("ToggleButton", "switch mini", 3)),
    e("div.zone[2] > div.zone-head > label.mini-ctl[3]", ty("StackPanel", "", 16), ["text"], "文本在子 TextBlock 条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[3]", ty("TextBlock", "sub", 7), ["box", "state"], "盒/态在容器条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[3] > button.switch.mini", ty("ToggleButton", "switch mini", 4)),
    e("div.zone[2] > div.zone-head > label.mini-ctl[4]", ty("StackPanel", "", 17), ["text"], "文本在子 TextBlock 条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[4]", ty("TextBlock", "sub", 8), ["box", "state"], "盒/态在容器条比"),
    e("div.zone[2] > div.zone-head > label.mini-ctl[4] > button.switch.mini", ty("ToggleButton", "switch mini", 5)),
    e("div.zone[2] > div.zone-head > button.btn.btn-sm", ty("Button", "sm", 3)),
    e("div.zone[2] > div.zone-body", ty("StackPanel", "", 19)),
    e("div.zone[2] > div.zone-body > div.card.group-card", ty("Border", "card", 2)),
    e("div.zone[2] > div.zone-body > div.card.group-card > div.group-head", ty("Border", "group-head", 1)),
    e(GH + "button.zone-caret", ty("Button", "zone-caret", 3)),
    e(GH + "span.g-name", ty("TextBlock", "", 11), ["text"], "组名数据值（原型带旗帜 emoji 前缀）"),
    e(GH + "span.pill.pill-accent.g-current", ty("ContentControl", "pill accent", 1)),
    e(GH + "span.pill.pill-accent.g-current > span", ty("TextBlock", "", 12)),
    e(GH + "span.sub.g-lat", ty("TextBlock", "sub", 9), ["text"], "延迟为数据值（占位节点不可达→—）"),
    e(GH + "button.btn.btn-sm.g-test", ty("Button", "sm", 4)),
    e("div.zone[2] > div.zone-body > div.card.group-card > div.group-body", ty("StackPanel", "", 23)),
    e(P + "div.row.nrow.selected", ty("ListBoxItem", "", 1)),
    e(P + "div.row.nrow.selected > span.pill.pill-muted.type-badge", ty("ContentControl", "pill type-badge", 1), ["text"], "文本在子 TextBlock 条比"),
    e(P + "div.row.nrow.selected > span.pill.pill-muted.type-badge", ty("TextBlock", "", 15), ["box", "state"], "盒/态在徽章容器条比"),
    e(P + "div.row.nrow.selected > span.name", ty("TextBlock", "", 16)),
    e(P + "div.row.nrow.selected > span.lat-txt", ty("TextBlock", "", 14), ["text"], "延迟数据值（超时）"),
    e(P + "div.row.nrow.selected > span.sig", ty("ItemsControl", "", 1)),
    e(P + "div.row.nrow.selected > span.sig > i.on[1]", ty("Rectangle", "", 1)),
    e(P + "div.row.nrow.selected > span.sig > i.on[2]", None, ["all"], "信号格数随延迟数据态（占位节点超时），原型演示 120ms 满格"),
    e(P + "div.row.nrow.selected > span.sig > i.on[3]", None, ["all"], "同上"),
    e(P + "div.row.nrow.selected > span.sig > i.on[4]", None, ["all"], "同上"),
    e(P + "div.row.nrow.selected > span.sig > i.on[5]", None, ["all"], "同上"),
    e(P + "div.row.nrow.selected > button.icon-btn.n-test", ty("Button", "icon-btn", 5)),
    e(P + "div.row.nrow.subgroup", ty("ListBoxItem", "", 2)),
    e(P + "div.row.nrow.subgroup > span.pill.type-badge.fb-badge", ty("ContentControl", "pill type-badge fb-badge", 1), ["text"], "文本在子 TextBlock 条比"),
    e(P + "div.row.nrow.subgroup > span.pill.type-badge.fb-badge", ty("TextBlock", "", 18), ["box", "state"], "盒/态在徽章容器条比"),
    e(P + "div.row.nrow.subgroup > span.name", ty("TextBlock", "", 19)),
    e(P + "div.row.nrow.subgroup > span.sg-cur", ty("TextBlock", "sg-cur", 1)),
    e(P + "div.row.nrow.subgroup > span.pill.lat.pill-ok", ty("TextBlock", "", 17), ["text"], "延迟数据值（超时）；pill 形态差距随 B2 判定"),
    e(P + "div.row.nrow.subgroup > button.icon-btn.n-test", ty("Button", "icon-btn", 6)),
    e(P + "div.row.nrow[1]", ty("ListBoxItem", "", 3)),
    e(P + "div.row.nrow[1] > span.pill.pill-muted.type-badge", ty("ContentControl", "pill type-badge", 2), ["text"], "文本在子 TextBlock 条比"),
    e(P + "div.row.nrow[1] > span.pill.pill-muted.type-badge", ty("TextBlock", "", 21), ["box", "state"], "盒/态在徽章容器条比"),
    e(P + "div.row.nrow[1] > span.name", ty("TextBlock", "", 22), ["text"], "节点名数据值（fixture 香港 IEPL 03，原型演示 香港 IPLC）"),
    e(P + "div.row.nrow[1] > span.lat-txt", ty("TextBlock", "", 20), ["text"], "延迟数据值"),
    e(P + "div.row.nrow[1] > span.sig", ty("ItemsControl", "", 2)),
    e(P + "div.row.nrow[1] > span.sig > i.on[1]", ty("Rectangle", "", 2)),
    e(P + "div.row.nrow[1] > span.sig > i.on[2]", None, ["all"], "信号格数随延迟数据态"),
    e(P + "div.row.nrow[1] > span.sig > i.on[3]", None, ["all"], "同上"),
    e(P + "div.row.nrow[1] > span.sig > i.on[4]", None, ["all"], "同上"),
    e(P + "div.row.nrow[1] > span.sig > i", None, ["all"], "同上（未点亮格）"),
    e(P + "div.row.nrow[1] > button.icon-btn.n-test", ty("Button", "icon-btn", 7)),
    e(P + "div.row.nrow[2]", ty("ListBoxItem", "", 4)),
    e(P + "div.row.nrow[2] > span.pill.pill-muted.type-badge", ty("ContentControl", "pill type-badge", 3), ["text"], "文本在子 TextBlock 条比"),
    e(P + "div.row.nrow[2] > span.pill.pill-muted.type-badge", ty("TextBlock", "", 24), ["box", "state"], "盒/态在徽章容器条比"),
    e(P + "div.row.nrow[2] > span.name", ty("TextBlock", "", 25), ["text"], "节点名数据值（fixture 香港 aw1，原型演示 香港 WTT）"),
    e(P + "div.row.nrow[2] > span.lat-txt", ty("TextBlock", "", 23), ["text"], "延迟数据值"),
    e(P + "div.row.nrow[2] > span.sig.warn", ty("ItemsControl", "", 3)),
    e(P + "div.row.nrow[2] > span.sig.warn > i.on[1]", ty("Rectangle", "", 3)),
    e(P + "div.row.nrow[2] > span.sig.warn > i.on[2]", None, ["all"], "信号格数随延迟数据态"),
    e(P + "div.row.nrow[2] > span.sig.warn > i.on[3]", None, ["all"], "同上"),
    e(P + "div.row.nrow[2] > span.sig.warn > i[1]", None, ["all"], "同上（未点亮格）"),
    e(P + "div.row.nrow[2] > span.sig.warn > i[2]", None, ["all"], "同上（未点亮格）"),
    e(P + "div.row.nrow[2] > button.icon-btn.n-test", ty("Button", "icon-btn", 8)),
    # 折叠卡（实现按组类型排序：select 在前——与原型演示序不同，组名/徽章按位豁免）
    e("div.zone[2] > div.zone-body > div.card.group-card.collapsed[1]", ty("Border", "card", 3)),
    e("div.zone[2] > div.zone-body > div.card.group-card.collapsed[1] > div.group-head", ty("Border", "group-head", 2)),
    e(C1 + "button.zone-caret.folded", ty("Button", "zone-caret folded", 1)),
    e(C1 + "span.g-name", ty("TextBlock", "", 29), ["text"], "实现分组按类型排序（select 先），此位为日本；原型演示为香港｜故障转移"),
    e(C1 + "span.pill.type-badge.fb-badge", None, ["all"], "实现折叠卡头无类型徽章（B2 结构差距证据）；徽章机制由子组行 fb-badge 条覆盖"),
    e(C1 + "span.pill.pill-accent.g-current", ty("ContentControl", "pill accent", 2)),
    e(C1 + "span.pill.pill-accent.g-current > span", ty("TextBlock", "", 30), ["text"], "当前节点数据值"),
    e(C1 + "span.sub.g-lat", ty("TextBlock", "sub", 10), ["text"], "延迟数据值"),
    e(C1 + "button.btn.btn-sm.g-test", ty("Button", "sm", 5)),
    e("div.zone[2] > div.zone-body > div.card.group-card.collapsed[2]", ty("Border", "card", 4)),
    e("div.zone[2] > div.zone-body > div.card.group-card.collapsed[2] > div.group-head", ty("Border", "group-head", 3)),
    e(C2 + "button.zone-caret.folded", ty("Button", "zone-caret folded", 2)),
    e(C2 + "span.g-name", ty("TextBlock", "", 32), ["text"], "排序差异同上：此位为美国，原型演示为日本"),
    e(C2 + "span.pill.pill-accent.g-current", ty("ContentControl", "pill accent", 3)),
    e(C2 + "span.pill.pill-accent.g-current > span", ty("TextBlock", "", 33), ["text"], "当前节点数据值"),
    e(C2 + "span.sub.g-lat", ty("TextBlock", "sub", 11), ["text"], "延迟数据值"),
    e(C2 + "button.btn.btn-sm.g-test", ty("Button", "sm", 6)),
    e("div.sub.empty-note", None, ["all"], "内核运行态不显示空态引导（取证内核运行中；原型提取含该提示元素）"),
]
m["surfaces"]["page-proxy"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-proxy entries:", len(entries))