"""IL3HVN G4：B 类天然 golden——旧断言值照抄→跑挂→换新值→跑绿。

子命令：
  a       B-3 编译期 golden：页级 StatsText 旧断言照抄→应 CS1061（API 已删）
  b       B-1/B-4/B-5 运行期 golden：旧断言值照抄→应 3 例 Assert 失败
  restore 还原两文件到平移定稿版
备份存 %TEMP%/il3hvn-golden-backup/。dotnet 构建/运行由调用方在子命令之间执行。
"""

import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CORE = os.path.normpath(os.path.join(HERE, "..", "tests", "ClashBarX.Avalonia.Tests", "Core"))
CONN = os.path.join(CORE, "ConnectionsPageViewModelTests.cs")
RULES = os.path.join(CORE, "RulesPageViewModelTests.cs")
BACKUP = os.path.join(os.environ.get("TEMP", "/tmp"), "il3hvn-golden-backup")

RULES_B3_NEW = '''        // B-3：页级 StatsText 已删，换 RulesCount/RuleSetCount 双 int 独立断言（强于原拼接串）
        Assert.Equal(2, harness.ViewModel.RulesCount);
        Assert.Equal(0, harness.ViewModel.RuleSetCount);'''
RULES_B3_OLD = '''        Assert.Equal("规则 2 · 规则集 0", harness.ViewModel.StatsText);'''

CONN_B1_NEW = '''        // B-1：Avalonia 链路分隔符为 " → "（WPF " › "）；钉死设计值＋引产品常量防两处硬编码漂移
        Assert.Equal(" → ", ConnectionsPageViewModel.ChainSeparator);
        Assert.Equal("组1" + ConnectionsPageViewModel.ChainSeparator + "节点A", row.Chain);   // chains 反转（叶端在前）'''
CONN_B1_OLD = '''        Assert.Equal("组1 › 节点A", row.Chain);   // chains 反转（叶端在前）'''

RULES_B4_NEW = '''        // B-4：行级 StatsText 语义换「来源名 · N 条」——同时钉来源名与条数，不弱化为 Contains
        RuleRowViewModel matched = (RuleRowViewModel)harness.ViewModel.Rows[0];
        Assert.Equal("rules-a · 120 条", matched.StatsText);
        RuleRowViewModel unmatched = (RuleRowViewModel)harness.ViewModel.Rows[1];
        Assert.Equal("自定义 · 1 条", unmatched.StatsText);'''
RULES_B4_OLD = '''        RuleRowViewModel matched = (RuleRowViewModel)harness.ViewModel.Rows[0];
        Assert.Equal("120", matched.StatsText);
        RuleRowViewModel unmatched = (RuleRowViewModel)harness.ViewModel.Rows[1];
        Assert.Equal("0", unmatched.StatsText);'''

RULES_B5_NEW = '''        // B-5：按 provider 的 name 匹配（payload=显示名）；来源名与条数同时钉死
        Assert.Equal("显示名 · 42 条", row.StatsText);'''
RULES_B5_OLD = '''        Assert.Equal("42", row.StatsText);   // 按 provider 的 name 匹配（payload=显示名）'''


def read(path):
    return io.open(path, encoding="utf-8").read()


def write(path, text):
    io.open(path, "w", encoding="utf-8", newline="\n").write(text)


def backup(path):
    os.makedirs(BACKUP, exist_ok=True)
    dst = os.path.join(BACKUP, os.path.basename(path))
    if not os.path.exists(dst):
        write(dst, read(path))
    return dst


def restore(path):
    dst = os.path.join(BACKUP, os.path.basename(path))
    write(path, read(dst))


def swap(path, old, new):
    text = read(path)
    if old not in text:
        raise SystemExit(f"swap target not found in {path}: {old[:60]!r}")
    write(path, text.replace(old, new, 1))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    phase = sys.argv[1]
    if phase == "a":
        backup(RULES)
        swap(RULES, RULES_B3_NEW, RULES_B3_OLD)
        print("phase a: RulesPage B-3 旧断言已照抄（预期编译 CS1061）")
    elif phase == "b":
        restore(RULES)
        backup(CONN)
        swap(CONN, CONN_B1_NEW, CONN_B1_OLD)
        swap(RULES, RULES_B4_NEW, RULES_B4_OLD)
        swap(RULES, RULES_B5_NEW, RULES_B5_OLD)
        print("phase b: B-1/B-4/B-5 旧断言值已照抄（预期运行 3 例失败）")
    elif phase == "restore":
        restore(RULES)
        restore(CONN)
        print("restore: 两文件已还原到平移定稿版")
    else:
        raise SystemExit("usage: golden-b-class.py a|b|restore")


if __name__ == "__main__":
    main()
