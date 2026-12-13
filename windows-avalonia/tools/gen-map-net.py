#!/usr/bin/env python3
"""page-net 映射生成（人工复核定位表；一次性脚本）。"""
import json
import sys

sys.stdout.reconfigure(encoding="utf-8")
p = "tools/visual-map.json"
m = json.load(open(p, encoding="utf-8"))
N = "div.card.card-pad.net-card"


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
    e("span.page-title", ty("TextBlock", "page-title", 1)),
    e(f"{N}[1]", nm("ProxyPortsRoot")),
    e(f"{N}[1] > div.card-title", ty("TextBlock", "card-title", 1)),
    e(f"{N}[1] > div.port-grid", ty("Grid", "", 2)),
    e(f"{N}[1] > div.port-grid > div.port-field[1]", ty("StackPanel", "", 4)),
    e(f"{N}[1] > div.port-grid > div.port-field[1] > label", ty("TextBlock", "sub", 1)),
    e(f"{N}[1] > div.port-grid > div.port-field[1] > input.field", ty("TextBox", "", 1)),
    e(f"{N}[1] > div.port-grid > div.port-field[2]", ty("StackPanel", "", 5)),
    e(f"{N}[1] > div.port-grid > div.port-field[2] > label", ty("TextBlock", "sub", 2)),
    e(f"{N}[1] > div.port-grid > div.port-field[2] > input.field", ty("TextBox", "", 2)),
    e(f"{N}[1] > div.port-grid > div.port-field[3]", ty("StackPanel", "", 6)),
    e(f"{N}[1] > div.port-grid > div.port-field[3] > label", ty("TextBlock", "sub", 3)),
    e(f"{N}[1] > div.port-grid > div.port-field[3] > input.field", ty("TextBox", "", 3)),
    e(f"{N}[1] > div.port-grid > div.port-field[4]", None, ["all"], "实现缺「外部控制」字段（A5 取证证据，T2 补第六字段）"),
    e(f"{N}[1] > div.port-grid > div.port-field[4] > label", None, ["all"], "同上"),
    e(f"{N}[1] > div.port-grid > div.port-field[4] > input.field", None, ["all"], "同上"),
    e(f"{N}[1] > div.mini-row", ty("StackPanel", "", 9)),
    e(f"{N}[1] > div.mini-row > div.txt", ty("StackPanel", "", 10)),
    e(f"{N}[1] > div.mini-row > div.txt > b", ty("TextBlock", "", 2)),
    e(f"{N}[1] > div.mini-row > div.txt > span.sub", ty("TextBlock", "sub", 6)),
    e(f"{N}[1] > div.mini-row > button.switch", ty("ToggleButton", "switch", 1)),
    e(f"{N}[2]", nm("SystemProxySectionRoot")),
    e(f"{N}[2] > div.mini-row[1]", ty("StackPanel", "", 12)),
    e(f"{N}[2] > div.mini-row[1] > span.card-title", ty("TextBlock", "card-title", 2)),
    e(f"{N}[2] > div.mini-row[1] > button.switch", ty("ToggleButton", "switch", 2), ["state"],
      "取证红线：不得开系统代理（§4.3 有意差异，原型默认开）"),
    e(f"{N}[2] > span.sub", ty("TextBlock", "sub", 7)),
    e(f"{N}[2] > div.bypass-grid", ty("UniformGrid", "", 1)),
]
bypass = ["localhost", "127.*", "10.*", "172.16.*", "192.168.*", "<local>", "*.cnpc.com.cn", "169.254.*"]
for i, val in enumerate(bypass, 1):
    entries += [
        e(f"{N}[2] > div.bypass-grid > div.bypass-item[{i}]", ty("DockPanel", "", i), ["box"],
          "实现条目为 DockPanel（✕ 右挂框外，A8 取证证据）；原型为单框"),
        e(f"{N}[2] > div.bypass-grid > div.bypass-item[{i}] > span", ty("TextBox", "mono", i)),
        e(f"{N}[2] > div.bypass-grid > div.bypass-item[{i}] > button.icon-btn", ty("Button", "icon-btn", i)),
    ]
entries += [
    e(f"{N}[2] > div.mini-row[2]", ty("StackPanel", "", 14)),
    e(f"{N}[2] > div.mini-row[2] > input.field", ty("TextBox", "", 6)),
    e(f"{N}[2] > div.mini-row[2] > button.btn.btn-sm[1]", ty("Button", "sm", 1)),
    e(f"{N}[2] > div.mini-row[2] > button.btn.btn-sm[2]", ty("Button", "sm", 2)),
    e(f"{N}[2] > div.mini-row[2] > button.btn.btn-accent.btn-sm", ty("Button", "accent sm", 1), ["state"],
      "保存禁用态随编辑数据态"),
    e(f"{N}[3]", nm("GuardSettingsRoot")),
    e(f"{N}[3] > div.mini-row[1]", ty("StackPanel", "", 16)),
    e(f"{N}[3] > div.mini-row[1] > div.card-title", ty("TextBlock", "card-title", 3)),
    e(f"{N}[3] > div.mini-row[1] > button.switch", ty("ToggleButton", "switch", 3), ["state"],
      "fixture 守护关（§4.3），原型演示开"),
    e(f"{N}[3] > div.guard-status", ty("StackPanel", "", 17), ["text", "box"],
      "实现守护行为「探测周期输入+立即检查」，原型为状态行（守护关态数据差异+结构差距 B7）"),
    e(f"{N}[3] > div.guard-status > span.dot.dot-ok", ty("Ellipse", "dot ok", 1)),
    e(f"{N}[3] > div.guard-status > span", ty("TextBlock", "", 9), ["text"], "实现为「探测周期（秒）」标签（结构差距同上）"),
    e(f"{N}[3] > div.guard-status > span > span", None, ["all"], "实现无上次检查时间子元素（守护关态）"),
    e(f"{N}[3] > div.mini-row[2]", ty("StackPanel", "", 17), ["box"], "实现立即检查与周期输入同行（结构差距同上）"),
    e(f"{N}[3] > div.mini-row[2] > button.btn.btn-sm", ty("Button", "sm", 3)),
    e(f"{N}[3] > div.mini-row[2] > span.pill.pill-ok", None, ["all"], "实现无「上次自愈」pill（守护关态无自愈历史）"),
    e(f"{N}[4]", nm("SubscriptionSectionRoot")),
    e(f"{N}[4] > div.card-title", ty("TextBlock", "card-title", 4)),
    e(f"{N}[4] > div.mini-row[1]", ty("StackPanel", "", 21)),
    e(f"{N}[4] > div.mini-row[1] > input.field", nm("SubscriptionUrlBox")),
    e(f"{N}[4] > div.mini-row[1] > button.btn.btn-sm[1]", nm("ImportButton")),
    e(f"{N}[4] > div.mini-row[1] > button.btn.btn-sm[2]", nm("ImportLocalButton")),
    e(f"{N}[4] > div.list", nm("ConfigFilesBox")),
    e(f"{N}[4] > div.list > div.subm-row.selected", ty("ListBoxItem", "", 1), ["text", "box"],
      "实现订阅列表为配置文件名行（sub-a.yaml ✓），原型为订阅名+URL 双行卡（结构差距 B7）"),
    e(f"{N}[4] > div.list > div.subm-row.selected > span.subm-check", None, ["all"], "实现选中标记为行内 ✓ 字符+左缘 SelBar，无独立 check 元素"),
    e(f"{N}[4] > div.list > div.subm-row.selected > div.sub-meta", ty("ListBoxItem", "", 1), ["box"], "同上：单行文本"),
    e(f"{N}[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1", ty("TextBlock", "", 14), ["text"], "配置文件名数据值"),
    e(f"{N}[4] > div.list > div.subm-row.selected > div.sub-meta > span.line1 > span.diamond-badge", None, ["all"],
      "fixture 无个性化合并覆写（◈ 徽标不呈现）"),
    e(f"{N}[4] > div.list > div.subm-row.selected > div.sub-meta > span.line2", None, ["all"], "实现无 URL 副行（结构差距同上）"),
    e(f"{N}[4] > div.list > div.subm-row", ty("ListBoxItem", "", 2), ["text", "box"], "第二订阅行（结构差距同上）"),
    e(f"{N}[4] > div.list > div.subm-row > div.sub-meta", ty("ListBoxItem", "", 2), ["box"], "同上"),
    e(f"{N}[4] > div.list > div.subm-row > div.sub-meta > span.line1", None, ["all"], "第二行未 realization/无对应文本元素（虚拟化列表）"),
    e(f"{N}[4] > div.list > div.subm-row > div.sub-meta > span.line2", None, ["all"], "同上"),
    e(f"{N}[4] > div.mini-row[2]", ty("StackPanel", "", 23)),
    e(f"{N}[4] > div.mini-row[2] > button.btn.btn-sm[1]", nm("UpdateSubscriptionButton")),
    e(f"{N}[4] > div.mini-row[2] > button.btn.btn-sm[2]", nm("UpdateAllSubscriptionsButton")),
    e(f"{N}[4] > div.mini-row[2] > button.btn.btn-sm[3]", nm("EnableConfigButton")),
    e(f"{N}[4] > div.mini-row[2] > button.btn.btn-danger.btn-sm", nm("RemoveConfigButton")),
    e(f"{N}[4] > span.sub", None, ["all"], "实现无「只读示意」提示（机器目标为本机，卡可用）"),
    e(f"{N}[5]", nm("ServiceChecksSectionRoot")),
    e(f"{N}[5] > div.card-title", ty("TextBlock", "card-title", 5)),
    e(f"{N}[5] > div.list", ty("TextBlock", "sub", 9), ["text", "box"], "fixture 服务条目为空→「暂无服务」空态，原型演示 4 行"),
]
for row in ["div.svc-row[1]", "div.svc-row[2]", "div.svc-row[3]", "div.svc-row.off"]:
    for suf in ["", " > span.dot.dot-ok", " > span.dot.dot-danger", " > span.dot.dot-muted", " > span.name", " > span.svc-lat"]:
        proto = f"{N}[5] > div.list > {row}{suf}"
        # 只保留该原型实际存在的路径（dot 类按行）
        if (row == "div.svc-row[3]" and "dot-ok" in suf) or (row != "div.svc-row[3]" and "dot-danger" in suf) \
           or ("dot-muted" in suf and row != "div.svc-row.off") or (row == "div.svc-row.off" and ("dot-ok" in suf or "dot-danger" in suf)):
            continue
        entries.append(e(proto, None, ["all"], "fixture 服务连通性条目为空（§4.3 ServiceChecksEntriesJson=[]），原型演示 4 行"))
entries += [
    e(f"{N}[5] > div.mini-row", ty("StackPanel", "", 27)),
    e(f"{N}[5] > div.mini-row > button.btn.btn-sm", ty("Button", "sm", 8)),
]
m["surfaces"]["page-net"] = {"origin": {"impl": "MainWindow"}, "map": entries}
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("page-net entries:", len(entries))