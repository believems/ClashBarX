"""IL3HVN G4：A 类抽样反转探针＋E4 门闭反转——临时改错期望值/关门，跑挂证明断言真在干活，再还原。

子命令：apply（备份并突变 6 处）／restore（还原）。dotnet 构建/运行由调用方在两步之间执行。
抽样覆盖四个平移代理各自产出＋自移文件＋E4 补例。
"""

import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TESTS = os.path.normpath(os.path.join(HERE, "..", "tests", "ClashBarX.Avalonia.Tests"))
BACKUP = os.path.join(os.environ.get("TEMP", "/tmp"), "il3hvn-probe-backup")

# (相对测试工程路径, 原文, 突变文)
MUTATIONS = [
    ("Core/AboutInfoTests.cs",
     'Assert.Equal("v1.0.1", info.AppVersionText);',
     'Assert.Equal("v9.9.9", info.AppVersionText);'),
    ("Core/RemoteMachineManagerViewModelTests.cs",
     'Assert.Equal("9090", viewModel.PortText);',
     'Assert.Equal("9999", viewModel.PortText);'),
    ("Core/ProxyPageViewModelTests.cs",
     'Assert.Equal("global", harness.ViewModel.Mode);',
     'Assert.Equal("rule", harness.ViewModel.Mode);'),
    ("Core/WindowsSystemProxyControllerTests.cs",
     'Assert.Equal("127.0.0.1:7890", snapshot.Server);',
     'Assert.Equal("127.0.0.1:9999", snapshot.Server);'),
    ("Core/MihomoProcessManagerTests.cs",
     '[InlineData("C:\\\\app\\\\config.yaml", "C:\\\\app")]',
     '[InlineData("C:\\\\app\\\\config.yaml", "C:\\\\wrong")]'),
    ("AsyncHardeningTests.cs",
     '(AsyncFaultInjector.EnvironmentVariable, "post-shutdown"));',
     '(AsyncFaultInjector.EnvironmentVariable, ""));'),
    # 基建面优先覆盖（稿 §派工前最小事项 4）：随机键／ScopedEnv 往返
    ("Core/RegistryWatcherTests.cs",
     'Assert.True(fired.Task.IsCompleted, "5 秒内未收到变更回调");',
     'Assert.False(fired.Task.IsCompleted, "5 秒内未收到变更回调");'),
    ("Core/AppSettingsStoreTests.cs",
     'Assert.Equal(45, loaded.ProxyGuardIntervalSeconds);',
     'Assert.Equal(46, loaded.ProxyGuardIntervalSeconds);'),
]


def read(path):
    return io.open(path, encoding="utf-8").read()


def write(path, text):
    io.open(path, "w", encoding="utf-8", newline="\n").write(text)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    phase = sys.argv[1]
    os.makedirs(BACKUP, exist_ok=True)
    for rel, old, new in MUTATIONS:
        path = os.path.join(TESTS, rel)
        bak = os.path.join(BACKUP, rel.replace("/", "_"))
        if phase == "apply":
            if not os.path.exists(bak):
                write(bak, read(path))
            text = read(path)
            if old not in text:
                raise SystemExit(f"target not found: {rel}: {old[:50]!r}")
            write(path, text.replace(old, new, 1))
            print(f"mutated {rel}")
        elif phase == "restore":
            write(path, read(bak))
            print(f"restored {rel}")
        else:
            raise SystemExit("usage: inversion-probe.py apply|restore")


if __name__ == "__main__":
    main()
