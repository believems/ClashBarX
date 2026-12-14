#!/usr/bin/env python3
"""取证数据根物化（VISUAL_ALIGN_PLAN §4.3）。

只写 --data-root 指定的取证目录；内核从正式数据目录 core/ 只读复制（失败回退已部署目录）。
两次运行之间数据态一致：全部时间戳/名称/条数固定，不依赖运行时时钟。
用法: python -I materialize.py --data-root <dir> --port-offset <0|10000> --slow-port <port> [--fixture-name <name>]
"""
import argparse
import json
import os
import shutil
import sys

SETTINGS = {
    "SystemProxyEnabled": False,
    "ProxyGuardEnabled": False,
    "ProxyGuardIntervalSeconds": 300,
    "RuleOverrideEnabled": False,
    "SystemProxyBypassList": ["localhost", "127.*", "10.*", "172.16.*", "192.168.*", "<local>", "*.cnpc.com.cn", "169.254.*"],
    "AppearanceMode": "light",
    "Language": "zh-Hans",
    "LaunchAtLogin": False,
    "ShowTrafficOverview": True,
    "CloseConnectionsOnSwitch": False,
    "TunEnabled": False,
    "TunStack": "mixed",
    "SsidStrategyEnabled": False,
    "SsidStrategyRulesJson": "[]",
    "CoreSetupGuideShown": True,
    "CorpProxyEnabled": False,
    "CorpProxyHost": "",
    "CorpProxyPort": 8080,
    "CorpProxyUsername": "",
    "CorpProxyPassword": "",
    "ServiceChecksEntriesJson": "[]",
    "SilentStartupEnabled": False,
    "AutoEnableSystemProxyOnLaunch": False,
}

# 66 占位节点（server 全 127.0.0.1，类型覆盖 SS/Vmess/Trojan/Hysteria2）
NODE_SPECS = [
    ("香港 aw", 12, "ss"),
    ("香港 IEPL ", 6, "vmess"),
    ("日本东京 IPLC ", 6, "trojan"),
    ("日本 大阪 ", 6, "hysteria2"),
    ("美国 洛杉矶 ", 8, "ss"),
    ("美国 圣何塞 ", 6, "vmess"),
    ("新加坡 ", 8, "trojan"),
    ("韩国 首尔 ", 6, "hysteria2"),
    ("英国 伦敦 ", 4, "ss"),
    ("德国 法兰克福 ", 4, "vmess"),
]


def nodes():
    out = []
    port = 21001
    for prefix, count, kind in NODE_SPECS:
        for i in range(1, count + 1):
            name = f"{prefix}{i:02d}" if prefix.endswith(" ") else f"{prefix}{i}"
            out.append((name, kind, port))
            port += 1
    return out


def proxy_yaml(name, kind, port):
    if kind == "ss":
        return (f"  - name: \"{name}\"\n    type: ss\n    server: 127.0.0.1\n    port: {port}\n"
                f"    cipher: aes-128-gcm\n    password: \"fixture-password\"\n    udp: true\n")
    if kind == "vmess":
        return (f"  - name: \"{name}\"\n    type: vmess\n    server: 127.0.0.1\n    port: {port}\n"
                f"    uuid: 00000000-0000-0000-0000-{port:012d}\n    alterId: 0\n    cipher: auto\n    udp: true\n")
    if kind == "trojan":
        return (f"  - name: \"{name}\"\n    type: trojan\n    server: 127.0.0.1\n    port: {port}\n"
                f"    password: \"fixture-password\"\n    skip-cert-verify: true\n    udp: true\n")
    return (f"  - name: \"{name}\"\n    type: hysteria2\n    server: 127.0.0.1\n    port: {port}\n"
            f"    password: \"fixture-password\"\n    skip-cert-verify: true\n")


def build_config(offset, slow_port):
    mixed, http, socks, ctl = 7890 + offset, 7891 + offset, 7892 + offset, 9090 + offset
    all_nodes = nodes()
    names = [n for n, _, _ in all_nodes]
    health = f"http://github.com:{slow_port}/204"
    lines = []
    lines.append(f"mixed-port: {mixed}\nport: {http}\nsocks-port: {socks}\n")
    lines.append("allow-lan: false\nmode: rule\nlog-level: info\nipv6: false\n")
    lines.append(f"external-controller: 127.0.0.1:{ctl}\n")
    lines.append("find-process-mode: strict\ngeo-auto-update: false\ngeodata-mode: false\n")
    lines.append("profile:\n  store-selected: true\n  store-fake-ip: false\n")
    lines.append("dns:\n  enable: false\n")
    lines.append("hosts:\n")
    for domain in ["github.com", "api.openai.com", "raw.githubusercontent.com",
                   "objects.githubusercontent.com", "ads.example.com", "www.gstatic.com"]:
        lines.append(f"  {domain}: 127.0.0.1\n")
    # 节点内联定义（mihomo 的 group.proxies 只认内联名；provider 节点须经 use 引入——
    # 实测 v1.19.34 按名引用 provider 节点报 not found）。订阅源区两 provider 用副本节点
    # （改名避免与内联重名冲突；组不 use 它们，名字不上界面）。
    lines.append("proxies:\n" + "".join(proxy_yaml(n, k, p) for n, k, p in all_nodes))
    lines.append("proxy-providers:\n")
    for provider in ["云雾订阅", "星辰订阅"]:
        lines.append(f"  {provider}:\n    type: file\n    path: ./providers/nodes.yaml\n"
                     f"    health-check:\n      enable: true\n      url: {health}\n      interval: 86400\n      lazy: true\n")
    lines.append("proxy-groups:\n")
    # 组序对齐原型代理页默认呈现：香港（展开）→ 香港｜故障转移（折叠）→ 日本（折叠）→ 其余
    groups = [
        ("香港", "select", ["香港 aw2", "香港｜故障转移", "香港 IEPL 03", "香港 aw1", "香港 IEPL 01"], None),
        ("香港｜故障转移", "fallback", ["香港 IEPL 03", "香港 aw1", "香港 IEPL 01"], None),
        ("日本", "select", ["日本东京 IPLC 01", "日本东京 IPLC 02", "日本 大阪 01", "日本 大阪 02"], None),
        ("美国", "select", ["美国 洛杉矶 01", "美国 洛杉矶 02", "美国 圣何塞 01", "美国 圣何塞 02"], None),
        ("新加坡", "select", ["新加坡 01", "新加坡 02", "新加坡 03", "韩国 首尔 01"], None),
        ("节点选择", "select", ["DIRECT", "香港 aw2", "香港｜故障转移", "香港 IEPL 03", "日本东京 IPLC 01", "美国 洛杉矶 01"], None),
        ("自动选择", "url-test", None, ["云雾订阅"]),
        ("全局故障转移", "fallback", ["日本东京 IPLC 01", "美国 洛杉矶 01", "新加坡 01"], None),
    ]
    for name, kind, members, use in groups:
        lines.append(f"  - name: \"{name}\"\n    type: {kind}\n")
        if use:
            lines.append("    use:\n" + "".join(f"      - {u}\n" for u in use))
        else:
            lines.append("    proxies:\n" + "".join(f"      - \"{m}\"\n" for m in members))
        if kind in ("url-test", "fallback"):
            lines.append(f"    url: {health}\n    interval: 86400\n    tolerance: 50\n")
    lines.append("rule-providers:\n")
    for provider in ["direct-lite", "github", "reject-ads"]:
        lines.append(f"  {provider}:\n    type: file\n    behavior: classical\n    path: ./rules/{provider}.yaml\n")
    lines.append("rules:\n")
    rules = [
        "DOMAIN-SUFFIX,github.com,DIRECT",
        "DOMAIN-SUFFIX,githubusercontent.com,DIRECT",
        "DOMAIN-SUFFIX,github.io,DIRECT",
        "DOMAIN,api.openai.com,节点选择",
        "DOMAIN-SUFFIX,openai.com,节点选择",
        "DOMAIN-KEYWORD,google,节点选择",
        "DOMAIN-SUFFIX,google.com,节点选择",
        "DOMAIN-SUFFIX,gstatic.com,DIRECT",
        "DOMAIN,ads.example.com,REJECT",
        "DOMAIN-SUFFIX,ads.example.com,REJECT",
    ]
    suffix_sites = ["example.com", "example.org", "example.net", "wikipedia.org", "wikimedia.org",
                    "mozilla.org", "firefox.com", "cloudflare.com", "azure.com", "microsoft.com",
                    "windows.com", "office.com", "live.com", "bing.com", "msn.com",
                    "apple.com", "icloud.com", "amazon.com", "aws.amazon.com", "netflix.com",
                    "spotify.com", "twitter.com", "x.com", "facebook.com", "instagram.com",
                    "youtube.com", "reddit.com", "stackoverflow.com", "npmjs.org", "pypi.org",
                    "docker.com", "golang.org", "rust-lang.org", "python.org", "nodejs.org",
                    "gitlab.com", "bitbucket.org", "atlassian.com", "slack.com", "notion.so",
                    "figma.com", "canva.com", "zoom.us", "teams.microsoft.com", "dropbox.com",
                    "telegram.org", "whatsapp.com", "signal.org", "discord.com", "twitch.tv",
                    "vimeo.com", "imgur.com", "medium.com", "quora.com", "bbc.com"]
    rules += [f"DOMAIN-SUFFIX,{s},节点选择" for s in suffix_sites]
    rules += [f"DOMAIN,www{i}.example.com,节点选择" for i in range(1, 25)]
    keywords = ["cdn", "static", "assets", "api", "img", "video", "download", "update", "sync",
                "mail", "chat", "docs", "wiki", "blog", "shop", "pay", "auth", "login", "sso"]
    rules += [f"DOMAIN-KEYWORD,{k},节点选择" for k in keywords]
    rules += [f"IP-CIDR,10.{i}.0.0/16,DIRECT,no-resolve" for i in range(1, 26)]
    rules += [f"DST-PORT,{p},DIRECT" for p in [80, 443, 8080, 8443, 3128, 1080, 53, 123, 5228, 5223]]
    rules += [f"PROCESS-NAME,{p},节点选择" for p in
              ["curl.exe", "chrome.exe", "msedge.exe", "firefox.exe", "node.exe",
               "python.exe", "git.exe", "code.exe", "outlook.exe", "onedrive.exe"]]
    rules += ["RULE-SET,direct-lite,DIRECT", "RULE-SET,github,节点选择", "RULE-SET,reject-ads,REJECT"]
    rules.append("MATCH,节点选择")
    lines.append("".join(f"  - {r}\n" for r in rules))
    return "".join(lines), len(rules), len(all_nodes), len(groups), mixed, http, socks, ctl


def rule_provider_payloads():
    direct = ["DOMAIN-SUFFIX,local", "DOMAIN-SUFFIX,cn", "DOMAIN-SUFFIX,com.cn", "DOMAIN-SUFFIX,net.cn",
              "DOMAIN-SUFFIX,org.cn", "DOMAIN-SUFFIX,edu.cn", "DOMAIN-SUFFIX,gov.cn", "DOMAIN-SUFFIX,ac.cn",
              "DOMAIN-SUFFIX,aliyun.com", "DOMAIN-SUFFIX,taobao.com", "DOMAIN-SUFFIX,tmall.com",
              "DOMAIN-SUFFIX,qq.com", "DOMAIN-SUFFIX,weixin.com", "DOMAIN-SUFFIX,baidu.com",
              "DOMAIN-SUFFIX,bilibili.com", "DOMAIN-SUFFIX,zhihu.com", "DOMAIN-SUFFIX,163.com",
              "DOMAIN-SUFFIX,126.com", "DOMAIN-SUFFIX,jd.com", "DOMAIN-SUFFIX,meituan.com",
              "DOMAIN-SUFFIX,douyin.com", "DOMAIN-SUFFIX,weibo.com", "DOMAIN-SUFFIX,xiaomi.com",
              "DOMAIN-SUFFIX,huawei.com", "DOMAIN-SUFFIX,csdn.net", "DOMAIN-SUFFIX,cnblogs.com",
              "DOMAIN-SUFFIX,gitee.com", "DOMAIN-SUFFIX,dingtalk.com", "IP-CIDR,192.168.0.0/16,no-resolve",
              "IP-CIDR,172.16.0.0/12,no-resolve"]
    github = ["DOMAIN-SUFFIX,github.com", "DOMAIN-SUFFIX,github.io", "DOMAIN-SUFFIX,githubusercontent.com",
              "DOMAIN-SUFFIX,githubassets.com", "DOMAIN-SUFFIX,git.io", "DOMAIN-KEYWORD,github",
              "DOMAIN,api.github.com", "DOMAIN,codeload.github.com", "DOMAIN,gist.github.com",
              "DOMAIN,raw.github.com", "DOMAIN-SUFFIX,ghcr.io", "DOMAIN-SUFFIX,npmjs.org",
              "DOMAIN-SUFFIX,nodejs.org", "DOMAIN-SUFFIX,jsdelivr.net", "DOMAIN-SUFFIX,unpkg.com",
              "DOMAIN-SUFFIX,sourcegraph.com", "DOMAIN-SUFFIX,travis-ci.org", "DOMAIN-SUFFIX,circleci.com",
              "DOMAIN-SUFFIX,codecov.io", "DOMAIN-SUFFIX,readthedocs.io"]
    reject = ["DOMAIN-SUFFIX,ads.example.com", "DOMAIN,ads.example.com", "DOMAIN-SUFFIX,doubleclick.net",
              "DOMAIN-SUFFIX,googlesyndication.com", "DOMAIN-SUFFIX,googleadservices.com",
              "DOMAIN-SUFFIX,adservice.google.com", "DOMAIN-SUFFIX,adnxs.com", "DOMAIN-SUFFIX,criteo.com",
              "DOMAIN-SUFFIX,taboola.com", "DOMAIN-SUFFIX,outbrain.com", "DOMAIN-SUFFIX,moatads.com",
              "DOMAIN-SUFFIX,scorecardresearch.com", "DOMAIN-SUFFIX,quantserve.com",
              "DOMAIN-SUFFIX,adsystem.amazon.com", "DOMAIN-SUFFIX,fls-na.amazon.com"]
    return {"direct-lite": direct, "github": github, "reject-ads": reject}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data-root", required=True)
    ap.add_argument("--port-offset", type=int, default=0)
    ap.add_argument("--slow-port", type=int, required=True)
    ap.add_argument("--fixture-name", default="")
    ap.add_argument("--core-source", default=os.path.join(os.environ.get("APPDATA", ""), "ClashBarX", "core"))
    ap.add_argument("--core-fallback", default=r"C:\App\ClashBarX-Avalonia")
    args = ap.parse_args()

    root = os.path.abspath(args.data_root)
    os.makedirs(os.path.join(root, "configs", "providers"), exist_ok=True)
    os.makedirs(os.path.join(root, "configs", "rules"), exist_ok=True)
    os.makedirs(os.path.join(root, "core"), exist_ok=True)

    # C（§14.3）：服务连通 4 条——正常两条带延迟（本地响应端）、超时红（黑洞地址）、停用灰。
    # 探针走系统代理（取证关）→ 直连；用环回/黑洞地址避免触网。
    sp = args.slow_port
    service_checks = [
        {"id": "11111111-1111-1111-1111-111111111111", "name": "本地响应 · 204", "url": f"http://127.0.0.1:{sp}/204", "isEnabled": True},
        {"id": "22222222-2222-2222-2222-222222222222", "name": "本地响应 · 慢速", "url": f"http://127.0.0.1:{sp}/slow/1", "isEnabled": True},
        {"id": "33333333-3333-3333-3333-333333333333", "name": "黑洞超时", "url": "http://10.255.255.1:9/", "isEnabled": True},
        {"id": "44444444-4444-4444-4444-444444444444", "name": "停用条目", "url": f"http://127.0.0.1:{sp}/204", "isEnabled": False},
    ]
    settings = dict(SETTINGS)
    settings["ServiceChecksEntriesJson"] = json.dumps(service_checks, ensure_ascii=False)
    with open(os.path.join(root, "settings.json"), "w", encoding="utf-8") as f:
        json.dump(settings, f, ensure_ascii=False, indent=2)

    subs = {
        "Subscriptions": [
            {"Url": "https://example.invalid/sub-a", "FileName": "sub-a.yaml",
             "AddedAt": "2026-12-12T09:41:00+08:00", "LastSuccessAt": "2026-12-12T09:41:00+08:00"},
            {"Url": "https://example.invalid/sub-b", "FileName": "sub-b.yaml",
             "AddedAt": "2026-12-12T09:41:00+08:00", "LastSuccessAt": "2026-12-12T09:41:00+08:00"},
        ],
        "SelectedFileName": "sub-a.yaml",
    }
    with open(os.path.join(root, "subscriptions.json"), "w", encoding="utf-8") as f:
        json.dump(subs, f, ensure_ascii=False, indent=2)

    config, rule_count, node_count, group_count, mixed, http, socks, ctl = build_config(args.port_offset, args.slow_port)
    for name in ["sub-a.yaml", "sub-b.yaml"]:
        with open(os.path.join(root, "configs", name), "w", encoding="utf-8", newline="\n") as f:
            f.write(config)

    all_nodes = nodes()
    with open(os.path.join(root, "configs", "providers", "nodes.yaml"), "w", encoding="utf-8", newline="\n") as f:
        f.write("proxies:\n" + "".join(proxy_yaml(n + "·副本", k, p) for n, k, p in all_nodes))

    for name, payload in rule_provider_payloads().items():
        with open(os.path.join(root, "configs", "rules", f"{name}.yaml"), "w", encoding="utf-8", newline="\n") as f:
            f.write("payload:\n" + "".join(f"  - '{p}'\n" for p in payload))

    # 内核只读复制（运行中的 exe 映像可读；失败回退已部署目录）
    core_dst = os.path.join(root, "core")
    copied, core_source_used = [], args.core_source
    for source in [args.core_source, args.core_fallback]:
        binary = os.path.join(source, "mihomo.exe")
        if not os.path.isfile(binary):
            continue
        try:
            shutil.copy2(binary, os.path.join(core_dst, "mihomo.exe"))
            copied.append("mihomo.exe")
            core_source_used = source
            for entry in os.listdir(source):
                low = entry.lower()
                if low.endswith((".dat", ".metadb", ".mmdb")) or low.startswith("geo"):
                    shutil.copy2(os.path.join(source, entry), os.path.join(core_dst, entry))
                    copied.append(entry)
            break
        except OSError as ex:
            print(f"core copy from {source} failed: {ex}", file=sys.stderr)
    if "mihomo.exe" not in copied:
        print("FATAL: mihomo.exe unavailable from both sources", file=sys.stderr)
        sys.exit(2)

    meta = {
        "fixture": args.fixture_name or os.path.basename(root),
        "ports": {"mixed": mixed, "http": http, "socks": socks, "controller": f"127.0.0.1:{ctl}"},
        "slowPort": args.slow_port,
        "coreSource": core_source_used,
        "coreFiles": copied,
        "geo": "present" if any(c.lower().endswith((".dat", ".metadb", ".mmdb")) for c in copied) else "absent",
        "counts": {"nodes": node_count, "groups": group_count, "rules": rule_count, "subscriptions": 2},
    }
    with open(os.path.join(root, "fixture-meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(json.dumps(meta, ensure_ascii=False))


if __name__ == "__main__":
    main()
