using System.IO;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.Tests.TestInfrastructure;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 进程日志转发接线规格测试（IL3QKV-1，稿 V2 的 L1/L2 层）。
/// L1：假内核真子进程驱动提取出的 WireProcessLogForwarding（不是直接 OnLog = logs.Add），
/// 断言 stdout/stderr/启动失败/意外退出内容进 LogsPageViewModel 队列；
/// L2：等级归一走 NormalizeLevel 而非 TryDecode、消费端不重复套防洪门。
/// post 用同步执行器替代 Dispatcher.UIThread.Post（测试无 UI 线程）；
/// 产品侧缓冲由 DispatcherTimer 150ms 刷，测试以 FlushPendingMihomoLogs 泵等价驱动。
/// </summary>
public class ProcessLogWireTests
{
    private static readonly Action<Action> SyncPost = static action => action();

    /// <summary>W2 端口预检后测试须用真实空闲端口（本机 9090 常被真机应用占用；假内核不绑端口）。</summary>
    private static readonly string FreeController = CreateFreeController();

    private static string CreateFreeController()
    {
        var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        int port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
        listener.Stop();
        return $"127.0.0.1:{port}";
    }

    [Fact]
    public async Task 假内核stdout与stderr经接线进日志页队列()
    {
        (string directory, string _) = AppTestHelper.CreateSleepCore();
        try
        {
            string binaryPath = Path.Combine(directory, "fake-stderr.bat");
            File.WriteAllText(binaryPath,
                "@echo line-one\r\n@echo [ERROR] fake-stderr-line 1>&2\r\n@ping -n 300 127.0.0.1 > nul\r\n");

            var logsPage = new LogsPageViewModel();
            using var manager = new MihomoProcessManager(binaryPath);
            ProcessLogWire.WireProcessLogForwarding(manager, () => logsPage, SyncPost);

            await manager.StartAsync(Path.Combine(directory, "config.yaml"), directory, FreeController);

            await AppTestHelper.WaitUntilAsync(() =>
            {
                logsPage.FlushPendingMihomoLogs();
                IReadOnlyList<AppLogEntry> entries = logsPage.SnapshotEntries();
                return entries.Any(e => e.Message == "line-one")
                    && entries.Any(e => e.Message == "[ERROR] fake-stderr-line");
            }, "stdout/stderr 两行经接线入日志页");

            IReadOnlyList<AppLogEntry> snapshot = logsPage.SnapshotEntries();
            AppLogEntry stdout = snapshot.First(e => e.Message == "line-one");
            AppLogEntry stderr = snapshot.First(e => e.Message == "[ERROR] fake-stderr-line");
            Assert.Equal(AppLogSource.Mihomo, stdout.Source);
            Assert.Equal("info", stdout.Level);
            Assert.Equal(AppLogSource.Mihomo, stderr.Source);
            Assert.Equal("error", stderr.Level);

            await manager.StopAsync();
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 内核二进制缺失启动失败行经接线进日志页()
    {
        (string directory, string _) = AppTestHelper.CreateSleepCore();
        try
        {
            var logsPage = new LogsPageViewModel();
            using var manager = new MihomoProcessManager(Path.Combine(directory, "absent.exe"));
            ProcessLogWire.WireProcessLogForwarding(manager, () => logsPage, SyncPost);

            await Assert.ThrowsAsync<MihomoBinaryResolutionException>(
                () => manager.StartAsync(Path.Combine(directory, "config.yaml"), directory, FreeController));

            logsPage.FlushPendingMihomoLogs();
            AppLogEntry entry = Assert.Single(logsPage.SnapshotEntries(), e => e.Message.Contains("[mihomo error]"));
            Assert.Equal(AppLogSource.Mihomo, entry.Source);
            Assert.Equal("error", entry.Level);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public async Task 内核意外退出终止行经接线进日志页()
    {
        (string directory, string _) = AppTestHelper.CreateSleepCore();
        try
        {
            string exitCore = AppTestHelper.CreateExitCore(directory, exitCode: 3);
            var logsPage = new LogsPageViewModel();
            using var manager = new MihomoProcessManager(exitCore);
            ProcessLogWire.WireProcessLogForwarding(manager, () => logsPage, SyncPost);

            await manager.StartAsync(Path.Combine(directory, "config.yaml"), directory, FreeController);

            await AppTestHelper.WaitUntilAsync(() =>
            {
                logsPage.FlushPendingMihomoLogs();
                return logsPage.SnapshotEntries().Any(e => e.Message.Contains("[mihomo terminated] exit=3"));
            }, "意外退出行经接线入日志页");
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public void 转发用NormalizeLevel而非TryDecode()
    {
        (string directory, string _) = AppTestHelper.CreateSleepCore();
        try
        {
            var logsPage = new LogsPageViewModel();
            using var manager = new MihomoProcessManager(Path.Combine(directory, "absent.exe"));
            ProcessLogWire.WireProcessLogForwarding(manager, () => logsPage, SyncPost);

            // JSON 形态行：TryDecode 会抽出 payload 作 message；NormalizeLevel 只做子串归一、
            // message 保留整行——断言整行入列即证走的是进程日志口径
            const string rawLine = "{\"level\":\"warning\",\"payload\":\"extracted-payload\"}";
            manager.OnLog!.Invoke(rawLine);

            logsPage.FlushPendingMihomoLogs();
            AppLogEntry entry = Assert.Single(logsPage.SnapshotEntries());
            Assert.Equal(rawLine, entry.Message);
            Assert.Equal("warning", entry.Level);
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }

    [Fact]
    public void 消费端不重复套防洪门()
    {
        (string directory, string _) = AppTestHelper.CreateSleepCore();
        try
        {
            var logsPage = new LogsPageViewModel();
            using var manager = new MihomoProcessManager(Path.Combine(directory, "absent.exe"));
            ProcessLogWire.WireProcessLogForwarding(manager, () => logsPage, SyncPost);

            // 产出端 LogFloodGate 之后的重复行（直接驱动 OnLog 模拟已过闸产出）：
            // 消费端若再套一层闸会去重误杀——60 条相同行必须全数入列
            const string line = "[mihomo] repeated line";
            for (int i = 0; i < 60; i++)
            {
                manager.OnLog!.Invoke(line);
            }

            logsPage.FlushPendingMihomoLogs();
            Assert.Equal(60, logsPage.SnapshotEntries().Count(e => e.Message == line));
        }
        finally
        {
            AppTestHelper.CleanupDirectory(directory);
        }
    }
}
