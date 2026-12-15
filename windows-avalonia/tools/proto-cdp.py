#!/usr/bin/env python3
"""原型无头取数/截图驱动（CDP）。

Edge 159 的 --dump-dom/--screenshot 在本机静默失效（launcher 立即退出、stdout 不回传），
改走 --remote-debugging-port + CDP：导航 → 等页面自报状态 → 读属性/截图。
依赖: pip install websocket-client（仅本机取证用）。

用法:
  python -I proto-cdp.py extract --base http://127.0.0.1:8322 --save http://127.0.0.1:8322/save [--port 9333]
  python -I proto-cdp.py shot --base http://127.0.0.1:8322 --surface win-proxy --theme light [--full] --out <png> [--port 9333]
  python -I proto-cdp.py shot-all --base ... --out-dir <dir> [--port 9333]   # 全部面 × 双主题（读 extract-styles.js 面清单）
"""
import argparse
import base64
import os
import json
import sys
import time
import urllib.request

import websocket


def targets(port):
    with urllib.request.urlopen(f"http://127.0.0.1:{port}/json") as r:
        return json.load(r)


class Page:
    def __init__(self, port):
        ts = [t for t in targets(port) if t["type"] == "page"]
        if not ts:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/json/new?about:blank") as r:
                ts = [json.load(r)]
        self.ws = websocket.create_connection(ts[0]["webSocketDebuggerUrl"], timeout=60)
        self.mid = 0
        self.events = []

    def send(self, method, **params):
        self.mid += 1
        self.ws.send(json.dumps({"id": self.mid, "method": method, "params": params}))
        while True:
            msg = json.loads(self.ws.recv())
            if msg.get("id") == self.mid:
                if "error" in msg:
                    raise RuntimeError(f"{method}: {msg['error']}")
                return msg.get("result", {})
            self.events.append(msg)

    def eval(self, expr):
        r = self.send("Runtime.evaluate", expression=expr, returnByValue=True)
        if r.get("exceptionDetails"):
            return {"__exception": str(r["exceptionDetails"])}
        return r.get("result", {}).get("value")

    def navigate(self, url, wait_attr, timeout=60):
        self.send("Page.enable")
        self.send("Page.navigate", url=url)
        deadline = time.time() + timeout
        while time.time() < deadline:
            v = self.eval(
                f"document.documentElement.getAttribute('{wait_attr}')"
                f" || document.documentElement.getAttribute('data-extract-error')"
                f" || document.documentElement.getAttribute('data-shot-error')")
            if v:
                return v
            time.sleep(0.3)
        return None

    def close(self):
        try:
            self.ws.close()
        except OSError:
            pass


def cmd_extract(args):
    p = Page(args.port)
    # 取数视口显式对齐入库基线 1320×900：此前不设视口用浏览器默认（非确定性），
    # 默认偏小（实证 500×320）时 modal-merge 显式宽 560 被视口挤成 452 → ew 漏读、
    # 自检「现场取数 vs 入库基线」FAIL。固定基线视口使取数可复现（shot_one 弹层宽另按显式宽强制）。
    p.send("Emulation.setDeviceMetricsOverride", width=1320, height=900,
           deviceScaleFactor=args.scale, mobile=False)
    url = f"{args.base}/index.html?extract={args.save}"
    v = p.navigate(url, "data-extract-done", timeout=120)
    print(f"extract: {v}")
    logs = [e for e in p.events if e.get("method") in ("Runtime.exceptionThrown", "Log.entryAdded")]
    for e in logs[-5:]:
        print(json.dumps(e, ensure_ascii=False)[:400])
    p.close()
    return 0 if v and "error" not in str(v) else 1


def shot_one(p, base, surface, theme, full, out, scale=1):
    if os.path.isfile(out) and os.path.getsize(out) > 0:
        print(f"SKIP {surface}/{theme} (exists)")
        return True
    url = f"{base}/index.html?surface={surface}&theme={theme}" + ("&full=1" if full else "")
    # 弹层/菜单面 navigate 偶发超时（openModal 动画就绪竞争）——重试 3 次再判失败。
    v = None
    for attempt in range(3):
        v = p.navigate(url, "data-shot-ready", timeout=60)
        if v and "x" in str(v):
            break
        time.sleep(0.5)
    if not v or "x" not in str(v):
        print(f"FAIL {surface}/{theme}: {v}")
        return False
    w, h = (int(x) for x in str(v).split("x"))
    # E4（§13.4）：弹层原型侧曾被挤成 168/120 宽——按基线显式宽重截（about 440 / merge 560），
    # 视口同步放宽使弹层按显式宽渲染，自检宽度=基线显式宽。
    if surface == "modal-about":
        w = 440
    elif surface == "modal-merge":
        w = 560
    p.send("Emulation.setDeviceMetricsOverride", width=w, height=h, deviceScaleFactor=scale, mobile=False)
    time.sleep(0.4)
    r = p.send("Page.captureScreenshot", format="png", captureBeyondViewport=True,
               clip={"x": 0, "y": 0, "width": w, "height": h, "scale": 1})
    with open(out, "wb") as f:
        f.write(base64.b64decode(r["data"]))
    print(f"OK {surface}/{theme} {w}x{h} -> {out}")
    return True


# 与 extract-styles.js SURFACES / VisualDumpRunner 33 面一一对应
SURFACES_WIN = ["win-proxy", "win-net", "win-rules", "win-conn", "win-logs", "win-settings"]
SURFACES_WIN_FULL = ["win-proxy", "win-net", "win-settings"]
SURFACES_OTHER = ["page-proxy", "page-rules", "page-conn", "page-logs", "page-net", "page-settings",
                  "titlebar", "tabs", "statusbar", "infobar-guard", "flyout-nodes", "flyout-hist",
                  "menu-tray", "menu-tray-tun", "menu-tray-copy", "menu-node", "menu-sub",
                  "menu-conn", "menu-log", "menu-copycmd", "menu-machine", "menu-app",
                  "modal-about", "modal-merge"]


def cmd_shot(args):
    p = Page(args.port)
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    ok = shot_one(p, args.base, args.surface, args.theme, args.full, args.out, args.scale)
    p.close()
    return 0 if ok else 1


def cmd_shot_all(args):
    p = Page(args.port)
    fails = []
    for theme in ("light", "dark"):
        d = os.path.join(args.out_dir, theme)
        os.makedirs(d, exist_ok=True)
        for s in SURFACES_WIN:
            if not shot_one(p, args.base, s, theme, False, os.path.join(d, f"{s}.png"), args.scale):
                fails.append(f"{s}/{theme}")
        for s in SURFACES_WIN_FULL:
            if not shot_one(p, args.base, s, theme, True, os.path.join(d, f"{s}-full.png"), args.scale):
                fails.append(f"{s}-full/{theme}")
        for s in SURFACES_OTHER:
            if not shot_one(p, args.base, s, theme, False, os.path.join(d, f"{s}.png"), args.scale):
                fails.append(f"{s}/{theme}")
    p.close()
    print(f"shot-all done, fails={fails}")
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["extract", "shot", "shot-all"])
    ap.add_argument("--base", required=True)
    ap.add_argument("--save", default="")
    ap.add_argument("--surface", default="")
    ap.add_argument("--theme", default="light")
    ap.add_argument("--full", action="store_true")
    ap.add_argument("--out", default="")
    ap.add_argument("--out-dir", default="")
    ap.add_argument("--port", type=int, default=9333)
    ap.add_argument("--scale", type=float, default=1)
    args = ap.parse_args()
    if args.cmd == "extract":
        sys.exit(cmd_extract(args))
    if args.cmd == "shot":
        sys.exit(cmd_shot(args))
    sys.exit(cmd_shot_all(args))


if __name__ == "__main__":
    main()