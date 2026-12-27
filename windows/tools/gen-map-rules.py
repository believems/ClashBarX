#!/usr/bin/env python3
"""page-rules 映射生成（人工复核定位表；一次性脚本）。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
R = "div.card.list > div.row.rule-row"
OV = "div.card.card-pad.ov-card > "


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


DATA = "规则内容为数据值（fixture 157 条与原型演示 146 条不同）"
entries = [
    e("div.rule-stats", ty("StackPanel", "", 2)),
    e("div.rule-stats > span.page-title", ty("TextBlock", "page-title", 1)),
    e("div.rule-stats > span.chip-stat[1]", ty("Border", "chip-stat", 1)),
    e("div.rule-stats > span.chip-stat[1] > b", ty("TextBlock", "chip-num", 1), ["text"], DATA),
    e("div.rule-stats > span.chip-stat[1] > span", ty("TextBlock", "chip-label", 1)),
    e("div.rule-stats > span.chip-stat[2]", ty("Border", "chip-stat", 2)),
    e("div.rule-stats > span.chip-stat[2] > b", ty("TextBlock", "chip-num", 2)),
    e("div.rule-stats > span.chip-stat[2] > span", ty("TextBlock", "chip-label", 2)),
    e("div.rule-stats > label.mini-ctl", ty("StackPanel", "", 5), ["text"], "文本在子 TextBlock 条比"),
    e("div.rule-stats > label.mini-ctl", ty("TextBlock", "sub", 1), ["box", "state"], "盒/态在容器条比"),
    e("div.rule-stats > label.mini-ctl > button.switch.mini", ty("ToggleButton", "switch mini", 1)),
    e("div.rule-stats > button.icon-btn", ty("Button", "icon-btn", 1)),
    e("div.action-row", ty("StackPanel", "", 6)),
    e("div.action-row > select.field[1]", ty("ComboBox", "", 1)),
    e("div.action-row > select.field[2]", ty("ComboBox", "", 2)),
    e("div.action-row > span.search-wrap", ty("TextBox", "search", 1), ["box"], "实现搜索框为单 TextBox（含水印），无独立 wrap 容器"),
    e("div.action-row > span.search-wrap > input.field", ty("TextBox", "search", 1)),
    e("div.action-row > span.pill.pill-muted", ty("ContentControl", "pill", 1), ["text"], "计数为数据值"),
    e("div.card.list", ty("Border", "card", 1)),
]
# 行映射：proto 11 行 ↔ fixture 前 11 行（类型/策略按位相同者保留文本比= G7 证据）
row_types = ["DOMAIN-SUFFIX", "DOMAIN-SUFFIX", "DOMAIN-KEYWORD", "DOMAIN-SUFFIX", "IP-CIDR",
             "GEOIP", "RULE-SET", "PROCESS-NAME", "DOMAIN-SUFFIX", "DOMAIN-SUFFIX", "MATCH"]
impl_types = ["DomainSuffix", "DomainSuffix", "DomainSuffix", "Domain", "DomainSuffix",
              "DomainKeyword", "DomainSuffix", "DomainSuffix", "Domain", "DomainSuffix", "DomainSuffix"]
row_policy = ["DIRECT", "DIRECT", "节点选择", "节点选择", "DIRECT", "DIRECT", "DIRECT", "节点选择", "REJECT", "节点选择", "节点选择"]
impl_policy = ["DIRECT", "DIRECT", "DIRECT", "节点选择", "节点选择", "节点选择", "节点选择", "DIRECT", "REJECT", "REJECT", "节点选择"]
for n in range(1, 12):
    i = n - 1
    same_type = row_types[i] == impl_types[i].upper().replace("DOMAINSUFFIX", "DOMAIN-SUFFIX").replace("DOMAINKEYWORD", "DOMAIN-KEYWORD")
    same_policy = row_policy[i] == impl_policy[i]
    entries += [
        e(f"{R}[{n}]", ty("Border", "svc-row", n)),
        e(f"{R}[{n}] > span.rule-target", ty("StackPanel", "", n + 7)),
        e(f"{R}[{n}] > span.rule-target > span.rule-match", ty("TextBlock", "mono", n), ["text"], DATA),
        e(f"{R}[{n}] > span.rule-target > span.pill.pill-muted.rule-type", ty("ContentControl", "pill type-badge", n), ["text"], "文本在子 TextBlock 条比"),
        e(f"{R}[{n}] > span.rule-target > span.pill.pill-muted.rule-type", ty("TextBlock", "", 2 * n + 3), ["box", "state"],
          None if same_type else "类型按位不同（数据序）；盒/态在徽章容器条比"),
        e(f"{R}[{n}] > span.pill.pill-ok.rule-policy" if row_policy[i] == "DIRECT" else
          (f"{R}[{n}] > span.pill.pill-danger.rule-policy" if row_policy[i] == "REJECT" else
           f"{R}[{n}] > span.pill.pill-accent.rule-policy"),
          ty("ContentControl", "pill", n + 1), ["text"], "文本在子 TextBlock 条比"),
        e(f"{R}[{n}] > span.pill.pill-ok.rule-policy" if row_policy[i] == "DIRECT" else
          (f"{R}[{n}] > span.pill.pill-danger.rule-policy" if row_policy[i] == "REJECT" else
           f"{R}[{n}] > span.pill.pill-accent.rule-policy"),
          ty("TextBlock", "", 2 * n + 2), ["box", "state"],
          None if same_policy else "策略按位不同（数据序）；盒/态在徽章容器条比"),
        e(f"{R}[{n}] > span.rule-setcol", ty("TextBlock", "sub", n + 1), ["text"],
          "来源列格式与数据值（A9：实现仅条数，原型「规则集名 · N 条」）"),
    ]
# 规则覆写卡（实现为 FR-R01-18 目录式覆写，与原型演示 textarea 形态不同）
entries += [
    e("div.card.card-pad.ov-card", nm("RuleOverrideRoot")),
    e(OV + "div.mini-row[1]", ty("StackPanel", "", 166)),
    e(OV + "div.mini-row[1] > span.card-title", ty("TextBlock", "card-title", 1)),
    e(OV + "div.mini-row[1] > button.switch", ty("ToggleButton", "switch", 1), ["state"],
      "fixture 规则覆写关（§4.3），原型演示开"),
    e(OV + "div.ov-tabs", ty("Border", "seg", 1)),
    e(OV + "div.ov-tabs > button.on", ty("RadioButton", "seg-item", 1), ["text"],
      "实现签文案为长说明（FR-R01-18），原型为短签「前置」"),
    e(OV + "div.ov-tabs > button.on > span.cnt", None, ["all"], "实现计数并入签文案，无独立 cnt 元素"),
    e(OV + "div.ov-tabs > button[1]", ty("RadioButton", "seg-item", 2), ["text"], "同上：长说明签"),
    e(OV + "div.ov-tabs > button[1] > span.cnt", None, ["all"], "同上"),
    e(OV + "div.ov-tabs > button[2]", ty("RadioButton", "seg-item", 3), ["text"], "同上：长说明签"),
    e(OV + "div.ov-tabs > button[2] > span.cnt", None, ["all"], "同上"),
    e(OV + "textarea.code-area", None, ["all"], "实现覆写为目录文件式（FR-R01-18），无内嵌 textarea；形态差异登记 B7"),
    e(OV + "div.mini-row[2]", ty("StackPanel", "", 168)),
    e(OV + "div.mini-row[2] > span.sub", ty("TextBlock", "sub", 159), ["text", "box"],
      "实现为用法提示文案（覆写关态），原型为「已应用」时间戳；数据态差异"),
    e(OV + "div.mini-row[2] > button.btn.btn-sm[1]", ty("Button", "sm", 1)),
    e(OV + "div.mini-row[2] > button.btn.btn-accent.btn-sm", ty("Button", "accent sm", 1), ["state"],
      "保存禁用态随覆写数据态（fixture关）"),
    e(OV + "div.mini-row[2] > button.btn.btn-sm[2]", ty("Button", "sm", 2)),
    e(OV + "div.mini-row[2] > button.btn.btn-sm[3]", ty("Button", "sm", 3), ["text"],
      "实现文案「打开覆写目录」，原型「打开目录」"),
]
m["surfaces"]["page-rules"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-rules entries:", len(entries))