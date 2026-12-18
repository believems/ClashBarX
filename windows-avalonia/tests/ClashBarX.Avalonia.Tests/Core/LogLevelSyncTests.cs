using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 日志级别双向同步规格测试（IL3QKV-2，稿 V3 的 L2 层）。
/// 装配订阅本体在 AppHost（SetupSettingsPage 正向／SetupLogsPage 反向／快照初值），
/// 由 L3 真机与读码覆盖；本层断言接线所依赖的 VM 机制：
/// 两向 setter 各发一次 LogLevelChanged、SyncLogLevel 显示跟随（含选择器）且
/// 不发事件不 PATCH（不回环的机制面，稿 §2.3 已确证）、改一次 PATCH 只发一次。
/// 订阅形态与产品接线同构（post 以同步执行器替代）。
/// </summary>
public class LogLevelSyncTests
{
    private static CoreSettingsViewModel NewCoreSettings(List<(string Key, object? Value)> patches) =>
        new()
        {
            PatchConfigAsync = (key, value) =>
            {
                patches.Add((key, value));
                return Task.CompletedTask;
            },
        };

    [Fact]
    public void 设置页改级别_日志页显示跟随_PATCH只发一次()
    {
        var patches = new List<(string Key, object? Value)>();
        CoreSettingsViewModel coreSettings = NewCoreSettings(patches);
        var logsPage = new LogsPageViewModel();
        int logsPageEventCount = 0;
        logsPage.LogLevelChanged += _ => logsPageEventCount++;
        // 产品正向接线同构（AppHost.SetupSettingsPage：Dispatcher.UIThread.Post 以同步替代）
        coreSettings.LogLevelChanged += level => logsPage.SyncLogLevel(level);

        coreSettings.LogLevel = "debug";

        Assert.Equal("debug", logsPage.LogLevel);
        Assert.Equal("debug", logsPage.SelectedLogLevelOption?.Value);
        Assert.Equal(0, logsPageEventCount);   // SyncLogLevel 不发事件 → 无回环无二次 PATCH
        Assert.Equal(new[] { ("log-level", (object?)"debug") }, patches);
    }

    [Fact]
    public void 日志页改级别_设置页显示跟随_同步不PATCH()
    {
        var patches = new List<(string Key, object? Value)>();
        CoreSettingsViewModel coreSettings = NewCoreSettings(patches);
        var logsPage = new LogsPageViewModel();
        int coreSettingsEventCount = 0;
        coreSettings.LogLevelChanged += _ => coreSettingsEventCount++;
        // 产品反向接线同构（AppHost.SetupLogsPage 既有订阅的显示同步段）
        logsPage.LogLevelChanged += level => coreSettings.SyncLogLevel(level);

        logsPage.LogLevel = "error";

        Assert.Equal("error", coreSettings.LogLevel);
        Assert.Equal("error", coreSettings.SelectedLogLevelLabel);
        Assert.Equal(0, coreSettingsEventCount);   // SyncLogLevel 不发事件 → 无回环
        Assert.Empty(patches);   // 日志页路径的 PATCH 归 AppHost.PatchLogLevelAsync 单发，同步段零 PATCH
    }

    [Fact]
    public void 两向SyncLogLevel只发PropertyChanged不发事件()
    {
        var patches = new List<(string Key, object? Value)>();
        CoreSettingsViewModel coreSettings = NewCoreSettings(patches);
        var logsPage = new LogsPageViewModel();
        int logsEventCount = 0;
        int coreEventCount = 0;
        logsPage.LogLevelChanged += _ => logsEventCount++;
        coreSettings.LogLevelChanged += _ => coreEventCount++;
        var logsProperties = new List<string?>();
        var coreProperties = new List<string?>();
        logsPage.PropertyChanged += (_, e) => logsProperties.Add(e.PropertyName);
        coreSettings.PropertyChanged += (_, e) => coreProperties.Add(e.PropertyName);

        logsPage.SyncLogLevel("warning");
        coreSettings.SyncLogLevel("silent");

        Assert.Equal(0, logsEventCount);
        Assert.Equal(0, coreEventCount);
        Assert.Empty(patches);
        Assert.Equal("warning", logsPage.LogLevel);
        Assert.Equal("warning", logsPage.SelectedLogLevelOption?.Value);
        Assert.Equal(
            new[] { nameof(LogsPageViewModel.LogLevel), nameof(LogsPageViewModel.SelectedLogLevelOption) },
            logsProperties);
        Assert.Equal("silent", coreSettings.LogLevel);
        Assert.Equal("silent", coreSettings.SelectedLogLevelLabel);
        Assert.Equal(
            new[] { nameof(CoreSettingsViewModel.LogLevel), nameof(CoreSettingsViewModel.SelectedLogLevelLabel) },
            coreProperties);
    }

    [Fact]
    public void SyncLogLevel后SelectedLogLevelOption通知到达_选择器绑定可重读()
    {
        var logsPage = new LogsPageViewModel();
        var notified = new List<string?>();
        logsPage.PropertyChanged += (_, e) => notified.Add(e.PropertyName);

        logsPage.SyncLogLevel("warning");

        // r4 S1：MainWindow.axaml ComboBox 绑计算属性 SelectedLogLevelOption，绑定按属性名通知重读；
        // 缺该通知则设置页改级别后日志页选择器显示不跟随（真机 L3 实证过的缺口）
        Assert.Contains(nameof(LogsPageViewModel.SelectedLogLevelOption), notified);
        Assert.Equal("warning", logsPage.SelectedLogLevelOption?.Value);
    }

    [Fact]
    public void 快照级别空白回落info_非默认级别原样跟随()
    {
        var logsPage = new LogsPageViewModel();

        // 启动快照段接线为 SyncLogLevel(snapshot.LogLevel ?? "info")；VM 侧空白兜底同语义
        logsPage.SyncLogLevel("");
        Assert.Equal("info", logsPage.LogLevel);

        logsPage.SyncLogLevel("warning");
        Assert.Equal("warning", logsPage.LogLevel);
        Assert.Equal("warning", logsPage.SelectedLogLevelOption?.Value);
    }
}
