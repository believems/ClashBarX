using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;

namespace ClashBarX.Avalonia.Tests;

/// <summary>
/// IL3HVE 异步异常处置回归（H2a helper 级／H3①③ 钩子转写／H4 诊断落盘）。
/// 断言强度：不逃逸用 Record.Exception 实测、有记录用文件/捕获列表内容实测——
/// 不用 Assert.True(true) 弱断言（WPF FireAndForgetHelperTests 前三例的教训）。
/// 触发口径：直接调 FatalLog.Report（测试进程 Dispatcher.UIThread 是 NullDispatcherImpl，
/// 触发不了真实 Dispatcher 钩子）；Post lambda 抛那一层归 H5 真机取证。
/// </summary>
public class AsyncHardeningTests
{
    private static string NewRoot() =>
        Path.Combine(Path.GetTempPath(), "cbx-async-" + Guid.NewGuid().ToString("N"));

    private static string FatalLogPath(string root) => Path.Combine(root, "logs", "shell-fatal.log");

    private static void Cleanup(string root)
    {
        try
        {
            if (Directory.Exists(root))
            {
                Directory.Delete(root, recursive: true);
            }
        }
        catch
        {
            // 临时目录清理失败不影响断言
        }
    }

    // ---- H2a：共用原语（throwing work / throwing logger / 失败语义） ----

    [Fact]
    public void SafeUi_Run_ThrowingWork_异常不逃逸且日志有记录()
    {
        var lines = new List<string>();
        Exception? escaped = Record.Exception(() =>
            SafeUi.Run(() => throw new InvalidOperationException("work-boom"), "unit", lines.Add));
        Assert.Null(escaped);
        Assert.Single(lines);
        Assert.Contains("work-boom", lines[0]);
        Assert.Contains("[unit]", lines[0]);
    }

    [Fact]
    public void SafeUi_Run_ThrowingWork加ThrowingLogger_异常不逃逸()
    {
        Exception? escaped = Record.Exception(() => SafeUi.Run(
            () => throw new InvalidOperationException("work-boom"),
            "unit",
            _ => throw new InvalidOperationException("logger-boom")));
        Assert.Null(escaped);
    }

    [Fact]
    public void SafeUi_Log_ThrowingLogger_异常不逃逸()
    {
        Exception? escaped = Record.Exception(() =>
            SafeUi.Log(_ => throw new InvalidOperationException("logger-boom"), "message"));
        Assert.Null(escaped);
    }

    [Fact]
    public void SafeUi_Fail_失败语义走Error档且日志有记录()
    {
        var lines = new List<string>();
        string? toastMessage = null;
        InfoBarSeverity? severity = null;
        SafeUi.Fail("copy failed: boom", lines.Add, (message, level) =>
        {
            toastMessage = message;
            severity = level;
        });
        Assert.Equal("copy failed: boom", toastMessage);
        Assert.Equal(InfoBarSeverity.Error, severity);
        Assert.Contains("copy failed: boom", lines);
    }

    [Fact]
    public void SafeUi_Fail_ThrowingToast_异常不逃逸且日志仍记()
    {
        var lines = new List<string>();
        Exception? escaped = Record.Exception(() => SafeUi.Fail(
            "copy failed: boom",
            lines.Add,
            (_, _) => throw new InvalidOperationException("toast-boom")));
        Assert.Null(escaped);
        Assert.Contains("copy failed: boom", lines);
    }

    [Fact]
    public void SafeUi_Post_ThrowingWork_异常不逃逸且落文件()
    {
        string root = NewRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            Exception? escaped = Record.Exception(() =>
                SafeUi.Post(() => throw new InvalidOperationException("post-boom"), "unit"));
            Assert.Null(escaped);
            Assert.Contains("post-boom", File.ReadAllText(FatalLogPath(root)));
        }
        finally
        {
            FatalLog.SetUiSink(null);
            Cleanup(root);
        }
    }

    // ---- E4（IL3HVN 补）：关停期黑盒——WPF HasShutdownStarted 断言在 Avalonia 无公开等价物，
    // 改「调完不抛/不崩＋无投递副作用」口径；拒入队经 AsyncFaultInjector 双重门内同效注入 ----

    [Fact]
    public void SafeUi_Post_关停期拒入队_不抛不崩且无投递副作用()
    {
        string root = NewRoot();
        using var env = new ScopedEnv(
            (ClashBarXPaths.DataRootEnvironmentVariable, root),
            (ForensicMode.DumpEnvironmentVariable, root),
            (AsyncFaultInjector.EnvironmentVariable, "post-shutdown"));
        try
        {
            int delivered = 0;
            Exception? escaped = Record.Exception(() =>
                SafeUi.Post(() => Interlocked.Increment(ref delivered), "shutdown"));
            Assert.Null(escaped);
            Assert.Equal(0, delivered);   // 无投递副作用：work 从未执行
            Assert.Contains("[ui-post-dispatch:shutdown]", File.ReadAllText(FatalLogPath(root)));
        }
        finally
        {
            FatalLog.SetUiSink(null);
            Cleanup(root);
        }
    }

    // ---- H3①：UI 源同步转写抛 → 被永不抛 catch 吞，文件留痕 ----

    [Fact]
    public void FatalLog_Report_ThrowingSink_转写抛被吞且双通道留痕()
    {
        string root = NewRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            FatalLog.SetUiSink(_ => throw new InvalidOperationException("sink-boom"));
            Exception? escaped = Record.Exception(() =>
                FatalLog.Report("Dispatcher", new InvalidOperationException("ui-boom")));
            Assert.Null(escaped);
            string log = File.ReadAllText(FatalLogPath(root));
            Assert.Contains("FATAL Dispatcher", log);
            Assert.Contains("ui-boom", log);
            Assert.Contains("sink-boom", log);   // 转写失败自身留痕，不静默
        }
        finally
        {
            FatalLog.SetUiSink(null);
            Cleanup(root);
        }
    }

    // ---- H3③：超节流上限只落文件（风暴/重入兜底） ----

    [Fact]
    public void FatalLog_Report_超节流上限_只落文件不刷日志页()
    {
        string root = NewRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            int sinkCalls = 0;
            FatalLog.SetUiSink(_ => sinkCalls++);
            for (int index = 0; index < 20; index++)
            {
                FatalLog.Report("Dispatcher", new InvalidOperationException("storm-" + index));
            }

            Assert.InRange(sinkCalls, 0, 8);   // 窗口上限 8：日志页不被风暴刷爆
            string log = File.ReadAllText(FatalLogPath(root));
            for (int index = 0; index < 20; index++)
            {
                Assert.Contains("storm-" + index, log);   // 文件通道必达，一条不丢
            }

            Assert.Contains("throttled", log);
        }
        finally
        {
            FatalLog.SetUiSink(null);
            Cleanup(root);
        }
    }

    [Fact]
    public void FatalLog_Report_Sink自身再触发钩子_深度闸终止递归()
    {
        string root = NewRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            int sinkCalls = 0;
            FatalLog.SetUiSink(_ =>
            {
                sinkCalls++;
                FatalLog.Report("Reentry", new InvalidOperationException("reboom"));
            });
            Exception? escaped = Record.Exception(() =>
                FatalLog.Report("Dispatcher", new InvalidOperationException("root-boom")));
            Assert.Null(escaped);
            Assert.InRange(sinkCalls, 1, 8);   // 有界递归：深度闸+窗口闸终止，不无限循环
            Assert.Contains("reboom", File.ReadAllText(FatalLogPath(root)));
        }
        finally
        {
            FatalLog.SetUiSink(null);
            Cleanup(root);
        }
    }

    [Fact]
    public void FatalLog_Report_Sink未注册_只落文件且注明日志页尚未可用()
    {
        string root = NewRoot();
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            FatalLog.SetUiSink(null);
            FatalLog.Report("Dispatcher", new InvalidOperationException("early-boom"));
            string log = File.ReadAllText(FatalLogPath(root));
            Assert.Contains("early-boom", log);
            Assert.Contains("log page not ready", log);   // 装配前窗口期属预期，不是漏修
        }
        finally
        {
            Cleanup(root);
        }
    }

    // ---- H4：诊断落盘（数据根不可写；不依赖 CI 机器 WLAN 服务可用性） ----

    [Fact]
    public void WlanDiag_数据根不可写_不抛()
    {
        // 以已存在的文件当目录父级 → 目录创建必失败（DiagLogPath 是只读计算属性，只能经数据根重定向）
        string blocker = Path.Combine(Path.GetTempPath(), "cbx-blocker-" + Guid.NewGuid().ToString("N"));
        File.WriteAllText(blocker, "x");
        string root = Path.Combine(blocker, "sub");
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            Exception? escaped = Record.Exception(() => WlanSsidMonitor.Diag("probe"));
            Assert.Null(escaped);
            Assert.False(File.Exists(Path.Combine(root, "wlan-diag.log")));
        }
        finally
        {
            File.Delete(blocker);
        }
    }

    [Fact]
    public void WlanDiag_数据根可写_诊断有记录()
    {
        string root = NewRoot();
        Directory.CreateDirectory(root);   // Diag 只追加不建目录（产品侧数据根由装配链建）
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        try
        {
            WlanSsidMonitor.Diag("probe-ok");
            Assert.Contains("probe-ok", File.ReadAllText(Path.Combine(root, "wlan-diag.log")));
        }
        finally
        {
            Cleanup(root);
        }
    }
}
