#!/usr/bin/env python3
"""TL-112 锚点自检：校验登记（文件+符号）存在，缺失即 FAIL（纳入取证门禁）。

锚点以「文件 + 符号名」为主、行号为辅（VISUAL_ALIGN_PLAN 收尾节规范）；本脚本对批次关键锚点
逐一校验文件存在且符号（方法/函数/选择器/标记）在文件内出现，输出校验表供回执引用。
用法: python -I tools/check-anchors.py [--repo <repoRoot>]
"""
import argparse
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

# (相对 repo 根文件, 符号/标记正则) —— 批次关键锚点登记表
REGISTRY = [
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"Task SettleAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"void RecordSettle\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"void WriteSettleSummary\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"bool IsEffectivelyVisible\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"bool BrushResolved\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"bool TextBrushesResolved\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"bool OpenAndResolved\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"void SelfTestPredicates\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"Color RepresentativeTextColor\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"PrepareMergeAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"PrepareAboutAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"PrepareFlyoutAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"PrepareTrayMenuAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"WaitMenuBoundsAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"CaptureThemeAsync\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"void TryRender\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"void WriteManifest\("),
    ("windows-avalonia/src/ClashBarX.Avalonia/Services/VisualDumpRunner.cs", r"commitSemantics"),
    ("windows-avalonia/src/ClashBarX.Avalonia/Themes/Controls.axaml", r'Style Selector="TextBox"'),
    ("windows-avalonia/tools/diff-styles.py", r"def check_diff_consistency\("),
    ("windows-avalonia/tools/collect-visual.ps1", r"CLASHBARX_SETTLE_SELFTEST"),
    ("windows-avalonia/tools/collect-visual.ps1", r"settle-summary\.json"),
    ("windows/tests/ClashBarX.Core.Tests/Subscriptions/SubscriptionServiceTests.cs", r"async Task 移除订阅删除文件与记录并清选择\("),
    ("windows/tests/ClashBarX.Core.Tests/Runtime/ApiStatusPollerTests.cs", r"async Task 非成功状态码也会进入降级\("),
    ("windows/tests/ClashBarX.Core.Tests/Rules/RulesBoardServiceTests.cs", r"string\? Payload, string Proxy"),
    ("windows/tests/ClashBarX.Core.Tests/Overrides/RuleOverrideServiceTests.cs", r"Assert\.DoesNotContain\("),
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
    args = ap.parse_args()
    repo = os.path.abspath(args.repo)
    missing = []
    print("| 引用 | 文件 | 符号 | 校验 |")
    print("|---|---|---|---|")
    for rel, sym in REGISTRY:
        path = os.path.join(repo, rel)
        ok = False
        if os.path.isfile(path):
            with open(path, encoding="utf-8") as f:
                ok = re.search(sym, f.read()) is not None
        status = "OK" if ok else "MISSING"
        if not ok:
            missing.append((rel, sym))
        print(f"| {rel} | {os.path.basename(rel)} | {sym} | {status} |")
    if missing:
        print(f"ANCHOR-CHECK FAIL: {len(missing)} missing")
        for rel, sym in missing:
            print(f"  MISSING {rel} :: {sym}")
        return 1
    print(f"anchor-check: PASS ({len(REGISTRY)} anchors)")
    return 0


if __name__ == "__main__":
    sys.exit(main())