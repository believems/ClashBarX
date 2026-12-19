using System.IO;
using System.Text;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Avalonia.ViewModels;
using ClashBarX.Core.MemoryGuard;
using ClashBarX.Core.Proxies;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// 内存守护接线规格测试（IL3QHI，MEMORY 稿 §5 的 L2 层）。
/// 状态机全路径在 Core.Tests（L1 fake clock）；AppHost 装配本体（样本喂入/重启链编组/
/// balloon/FAKE 源）由 L3 真机与读码覆盖；本层断言接线所依赖的机制：
/// 设置 VM 档位选择/恢复/解析回退、memory 流样本回调（含噪声不投递）、设置落盘往返。
/// post 用同步执行器替代 Dispatcher.UIThread.Post（MemoryStreamWireTests 同款）。
/// </summary>
public class MemoryGuardWireTests
{
    private static readonly Action<Action> SyncPost = static action => action();

    private static ProxyPageViewModel NewVm() =>
        new(new ProxyBoardService(null!), _ => { }, () => true);

    private static ReadOnlyMemory<byte> Payload(string json) => Encoding.UTF8.GetBytes(json);

    // ---- 设置 VM ----

    [Fact]
    public void 档位选项_五档_默认关闭()
    {
        var vm = new MemoryGuardSettingsViewModel();

        Assert.Equal(
            [MemoryGuardLevel.Off, MemoryGuardLevel.Mb500, MemoryGuardLevel.Gb1, MemoryGuardLevel.Gb2, MemoryGuardLevel.Gb5],
            vm.LevelOptions.Select(option => option.Value));
        Assert.Equal(MemoryGuardLevel.Off, vm.SelectedLevelOption?.Value);
    }

    [Fact]
    public void 档位选择_上抛事件一次()
    {
        var vm = new MemoryGuardSettingsViewModel();
        var raised = new List<MemoryGuardLevel>();
        vm.LevelChanged += level => raised.Add(level);

        vm.SelectedLevelOption = vm.LevelOptions.Single(option => option.Value == MemoryGuardLevel.Gb1);

        Assert.Equal([MemoryGuardLevel.Gb1], raised);
        Assert.Equal(MemoryGuardLevel.Gb1, vm.SelectedLevelOption?.Value);
    }

    [Fact]
    public void 同档位重复选择_不重复上抛()
    {
        var vm = new MemoryGuardSettingsViewModel();
        vm.SelectedLevelOption = vm.LevelOptions.Single(option => option.Value == MemoryGuardLevel.Mb500);
        var raised = new List<MemoryGuardLevel>();
        vm.LevelChanged += level => raised.Add(level);

        vm.SelectedLevelOption = vm.LevelOptions.Single(option => option.Value == MemoryGuardLevel.Mb500);

        Assert.Empty(raised);
    }

    [Fact]
    public void Restore_恢复档位_不触发事件()
    {
        var vm = new MemoryGuardSettingsViewModel();
        var raised = new List<MemoryGuardLevel>();
        vm.LevelChanged += level => raised.Add(level);

        vm.Restore(MemoryGuardLevel.Gb5);

        Assert.Equal(MemoryGuardLevel.Gb5, vm.SelectedLevelOption?.Value);
        Assert.Empty(raised);
    }

    [Theory]
    [InlineData("Off", MemoryGuardLevel.Off)]
    [InlineData("Mb500", MemoryGuardLevel.Mb500)]
    [InlineData("Gb1", MemoryGuardLevel.Gb1)]
    [InlineData("Gb2", MemoryGuardLevel.Gb2)]
    [InlineData("Gb5", MemoryGuardLevel.Gb5)]
    [InlineData("gb1", MemoryGuardLevel.Gb1)]   // 大小写不敏感
    public void 持久化值解析_全值域(string value, MemoryGuardLevel expected) =>
        Assert.Equal(expected, MemoryGuardSettingsViewModel.ParseLevel(value));

    [Theory]
    [InlineData("bogus")]
    [InlineData("999")]
    [InlineData("")]
    [InlineData(null)]
    public void 持久化值解析_无效回退关闭(string? value) =>
        Assert.Equal(MemoryGuardLevel.Off, MemoryGuardSettingsViewModel.ParseLevel(value));

    // ---- memory 流样本回调 ----

    [Fact]
    public void 假payload_样本回调值正确()
    {
        ProxyPageViewModel vm = NewVm();
        var samples = new List<long>();

        MemoryStreamWire.HandleMemoryPayload(
            Payload("{\"inuse\":1048576}"), () => vm, SyncPost, null, samples.Add);

        Assert.Equal([1048576L], samples);
    }

    [Fact]
    public void 噪声payload_样本回调不投递()
    {
        ProxyPageViewModel vm = NewVm();
        var samples = new List<long>();

        MemoryStreamWire.HandleMemoryPayload(
            Payload("not-json"), () => vm, SyncPost, null, samples.Add);

        Assert.Empty(samples);
    }

    [Fact]
    public void 无回调参数_既有投递路径不受影响()
    {
        ProxyPageViewModel vm = NewVm();
        int miscRefreshCount = 0;

        MemoryStreamWire.HandleMemoryPayload(
            Payload("{\"inuse\":2097152}"), () => vm, SyncPost, () => miscRefreshCount++);

        Assert.Equal(1, miscRefreshCount);
        Assert.Contains("2.0MB", vm.StatusMiscText);
    }
}

/// <summary>内存守护档位持久化规格测试（IL3QHI：record 默认值兼容旧 JSON＋往返）。</summary>
public class MemoryGuardLevelPersistenceTests : IDisposable
{
    private readonly string _path =
        Path.Combine(Path.GetTempPath(), $"clashbarx-memguard-{Guid.NewGuid():N}.json");
    private readonly ScopedEnv _env;

    public MemoryGuardLevelPersistenceTests()
    {
        _env = new ScopedEnv(
            (ClashBarXPaths.DataRootEnvironmentVariable,
                Path.Combine(Path.GetTempPath(), $"clashbarx-memguard-root-{Guid.NewGuid():N}")),
            (ClashBarX.Avalonia.Services.ForensicMode.DumpEnvironmentVariable, null));
    }

    public void Dispose()
    {
        _env.Dispose();
        try
        {
            File.Delete(_path);
        }
        catch (IOException)
        {
        }
    }

    [Fact]
    public void 默认关闭_旧JSON兼容()
    {
        Assert.Equal("Off", AppSettings.Default.MemoryGuardLevel);

        File.WriteAllText(_path, "{\"SystemProxyEnabled\":true}");
        AppSettings settings = new AppSettingsStore(_path).Load();

        Assert.Equal("Off", settings.MemoryGuardLevel);
        Assert.Equal(MemoryGuardLevel.Off, MemoryGuardSettingsViewModel.ParseLevel(settings.MemoryGuardLevel));
    }

    [Fact]
    public void 档位往返逐字一致()
    {
        var store = new AppSettingsStore(_path);
        store.Save(AppSettings.Default with { MemoryGuardLevel = MemoryGuardLevel.Gb2.ToString() });

        Assert.Equal("Gb2", new AppSettingsStore(_path).Load().MemoryGuardLevel);
    }
}
