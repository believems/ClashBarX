#!/usr/bin/env python3
"""page-conn 映射生成（人工复核定位表；一次性脚本）。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
C = "div.card[1] > div.list > div.conn-row2"


def e(proto, impl, waive=None, why=None):
    d = {"proto": proto, "impl": impl}
    if waive:
        d["waive"] = waive
        d["why"] = why
    return d


def ty(t, c, i):
    return {"type": t, "classes": c, "index": i}


DATA = "连接为运行期数据值（fixture 8 条持续连接，主机/链/速率/时长随运行态）"
entries = [
    e("div.action-row[1]", ty("StackPanel", "", 2)),
    e("div.action-row[1] > span.page-title", ty("TextBlock", "page-title", 1)),
    e("div.action-row[1] > div.seg", ty("Border", "seg", 1)),
    e("div.action-row[1] > div.seg > button.on", ty("RadioButton", "seg-item", 1)),
    e("div.action-row[1] > div.seg > button", ty("RadioButton", "seg-item", 2)),
    e("div.action-row[1] > span.sub", ty("TextBlock", "sub", 1), ["text"], "连接计数数据值+格式（8/8 vs 42 连接）"),
    e("div.action-row[1] > button.btn.btn-danger.btn-sm", ty("Button", "danger sm", 1)),
    e("div.action-row[2]", ty("StackPanel", "", 6)),
    e("div.action-row[2] > span.search-wrap", ty("TextBox", "search", 1), ["box"], "实现搜索框为单 TextBox，无独立 wrap"),
    e("div.action-row[2] > span.search-wrap > input.field", ty("TextBox", "search", 1)),
    e("div.action-row[2] > select.field[1]", ty("ComboBox", "", 1)),
    e("div.action-row[2] > select.field[2]", ty("ComboBox", "", 2)),
    e("div.action-row[2] > label.mini-ctl", ty("StackPanel", "", 7), ["text"], "文本在子 TextBlock 条比"),
    e("div.action-row[2] > label.mini-ctl", ty("TextBlock", "sub", 2), ["box", "state"], "盒/态在容器条比"),
    e("div.action-row[2] > label.mini-ctl > button.switch.mini", ty("ToggleButton", "switch mini", 1)),
    e("div.card[1]", ty("Border", "card", 1)),
    e("div.card[1] > div.list", ty("StackPanel", "", 8)),
]
for n in range(1, 11):
    if n <= 8:
        entries += [
            e(f"{C}[{n}]", ty("Border", "conn-row2", n)),
            e(f"{C}[{n}] > div.c2-main", ty("StackPanel", "", 2 * n + 7)),
            e(f"{C}[{n}] > div.c2-main > span.c2-l1", ty("StackPanel", "", 2 * n + 8)),
            e(f"{C}[{n}] > div.c2-main > span.c2-l1 > b", ty("TextBlock", "", 2 * n + 5), ["text"], DATA + "；端口后缀格式差距随 B7"),
            e(f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-ok" if n in (1, 3, 7, 8, 10) else
              (f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-danger" if n == 9 else
               f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-accent"),
              ty("ContentControl", "pill", n), ["text"], "文本在子 TextBlock 条比"),
            e(f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-ok" if n in (1, 3, 7, 8, 10) else
              (f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-danger" if n == 9 else
               f"{C}[{n}] > div.c2-main > span.c2-l1 > span.pill.pill-accent"),
              ty("TextBlock", "", 2 * n + 6), ["box", "state"], "盒/态在徽章容器条比；文本=策略标签（A16 证据）"),
            e(f"{C}[{n}] > div.c2-main > span.c2-l2", ty("TextBlock", "sub", 2 * n + 1), ["text"], DATA),
            e(f"{C}[{n}] > div.c2-main > span.c2-l3", ty("TextBlock", "sub", 2 * n + 2), ["text"], DATA + "；链格式差距（A16/B7）"),
            e(f"{C}[{n}] > button.icon-btn.c-close", ty("Button", "icon-btn", n)),
        ]
    else:
        for suf in ["", " > div.c2-main", " > div.c2-main > span.c2-l1", " > div.c2-main > span.c2-l1 > b",
                    " > div.c2-main > span.c2-l1 > span.pill.pill-danger" if n == 9 else " > div.c2-main > span.c2-l1 > span.pill.pill-ok",
                    " > div.c2-main > span.c2-l2", " > div.c2-main > span.c2-l3", " > button.icon-btn.c-close"]:
            entries.append(e(f"{C}[{n}]{suf}", None, ["all"], "fixture 持续连接 8 条（§4.3 ≥4），原型演示 10 行；第 9/10 行无对应数据"))
m["surfaces"]["page-conn"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-conn entries:", len(entries))