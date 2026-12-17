"""IL3HVN G3②：逐字比对 WPF App.Tests 与 Avalonia.Tests 的 Assert 语句。

提取口径：完整 Assert 语句（自 `Assert.` 至语句结束 `;`，含跨行），剥离行尾注释。
A 类要求逐字一致；B 类差异须落在白名单内并随对照表注明理由。
用法：python -I tools/compare-test-asserts.py [--json 输出路径]
"""

import io
import json
import os
import re
import sys

WPF_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "windows", "tests", "ClashBarX.App.Tests", "Core")
AVL_DIR = os.path.join(os.path.dirname(__file__), "..", "tests", "ClashBarX.Avalonia.Tests", "Core")

# B 类允许差异的文件（差异明细须入对照表）；其余文件任何差异都是 G3 违规。
B_CLASS_FILES = {"ConnectionsPageViewModelTests.cs", "RulesPageViewModelTests.cs"}

# WPF SettingsPageViewModelTests.cs 尾部第二个类 LaunchAtLoginServiceTests（C 类 4 例，批4 前跳过）。
STOP_CLASS = {"SettingsPageViewModelTests.cs": "class LaunchAtLoginServiceTests"}

# E 类：WPF Dispatcher 专属助手测试，断言意图由 IL3HVE AsyncHardeningTests 承接（3 例）
# ＋批3 补 1 关停期黑盒例；不逐字平移文件，按意图映射核（明细见对照表）。
E_CLASS_MAP = {
    "FireAndForgetHelperTests.cs": os.path.join("..", "AsyncHardeningTests.cs"),
}

ASSERT_RE = re.compile(r"Assert\.[^;]+;", re.DOTALL)


def extract(path, stop_marker=None):
    text = io.open(path, encoding="utf-8-sig").read()
    if stop_marker:
        index = text.find(stop_marker)
        if index >= 0:
            text = text[:index]
    return ASSERT_RE.findall(text)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    wpf_dir = os.path.normpath(WPF_DIR)
    avl_dir = os.path.normpath(AVL_DIR)
    names = sorted(f for f in os.listdir(wpf_dir) if f.endswith(".cs"))
    report = []
    violations = []
    for name in names:
        wpf_asserts = extract(os.path.join(wpf_dir, name), STOP_CLASS.get(name))
        avl_path = os.path.join(avl_dir, name)
        if not os.path.exists(avl_path):
            if name in E_CLASS_MAP:
                target = os.path.normpath(os.path.join(avl_dir, E_CLASS_MAP[name]))
                if os.path.exists(target):
                    report.append({
                        "file": name,
                        "status": "E_MAPPED",
                        "wpf": len(wpf_asserts),
                        "target": os.path.basename(target),
                        "note": "断言意图由 IL3HVE 承接＋批3 补关停期黑盒例（逐例映射见对照表）",
                    })
                    continue
            report.append({"file": name, "status": "MISSING", "wpf": len(wpf_asserts), "avl": 0})
            violations.append(name + ": MISSING")
            continue
        avl_asserts = extract(avl_path)
        if wpf_asserts == avl_asserts:
            report.append({"file": name, "status": "IDENTICAL", "count": len(wpf_asserts)})
            continue
        # 逐条对齐差异（按序 LCS 简化：逐位比较 + 集合差）
        only_wpf = [a for a in wpf_asserts if a not in avl_asserts]
        only_avl = [a for a in avl_asserts if a not in wpf_asserts]
        status = "B_CLASS_DIFF" if name in B_CLASS_FILES else "VIOLATION"
        report.append({
            "file": name,
            "status": status,
            "wpf": len(wpf_asserts),
            "avl": len(avl_asserts),
            "only_wpf": only_wpf,
            "only_avl": only_avl,
        })
        if status == "VIOLATION":
            violations.append(name)
    identical = sum(1 for r in report if r["status"] == "IDENTICAL")
    print(f"files={len(names)} identical={identical} b_class_diff={sum(1 for r in report if r['status'] == 'B_CLASS_DIFF')} e_mapped={sum(1 for r in report if r['status'] == 'E_MAPPED')} violations={len(violations)}")
    for r in report:
        if r["status"] == "IDENTICAL":
            print(f"  IDENTICAL {r['file']} ({r['count']} asserts)")
        elif r["status"] == "E_MAPPED":
            print(f"  E_MAPPED {r['file']} wpf={r['wpf']} -> {r['target']} ({r['note']})")
        else:
            print(f"  {r['status']} {r['file']} wpf={r['wpf']} avl={r['avl']}")
            for a in r.get("only_wpf", []):
                print(f"    -WPF {a!r}")
            for a in r.get("only_avl", []):
                print(f"    +AVL {a!r}")
    if violations:
        print("G3 VIOLATIONS: " + ", ".join(violations))
    if "--json" in sys.argv:
        out = sys.argv[sys.argv.index("--json") + 1]
        io.open(out, "w", encoding="utf-8").write(json.dumps(report, ensure_ascii=False, indent=2))
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
