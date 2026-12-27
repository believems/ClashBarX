using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>W4 远程模式 L1/L2：LocalSessionState 编解码往返＋远程端口草稿幂等（回读比对一致清草稿）。</summary>
public class RemoteModeTests : IDisposable
{
    private readonly string _sessionPath = Path.Combine(Path.GetTempPath(), $"clashbarx-wc-session-{Guid.NewGuid():N}.json");

    public void Dispose()
    {
        try
        {
            File.Delete(_sessionPath);
        }
        catch (IOException)
        {
        }
    }

    [Fact]
    public void LocalSessionState_编解码往返六字段()
    {
        var store = new LocalSessionStore(_sessionPath);
        var state = new LocalSessionState(
            WasRunning: true,
            ConfigName: "a.yaml",
            Settings: AppSettings.Default with { TunEnabled = true, TunStack = "gvisor" },
            SystemProxyEnabled: true,
            TunStack: "gvisor",
            Selections: new Dictionary<string, string> { ["PROXY"] = "节点A" });

        store.Save(state);
        LocalSessionState? loaded = store.Load();

        Assert.NotNull(loaded);
        Assert.True(loaded!.WasRunning);
        Assert.Equal("a.yaml", loaded.ConfigName);
        Assert.True(loaded.SystemProxyEnabled);
        Assert.Equal("gvisor", loaded.TunStack);
        Assert.NotNull(loaded.Settings);
        Assert.True(loaded.Settings!.TunEnabled);
        Assert.Equal("节点A", loaded.Selections["PROXY"]);

        store.Clear();
        Assert.Null(store.Load());
    }

    private sealed class ImmediateDebounce : IDisposable
    {
        public void Dispose()
        {
        }
    }

    private static CoreSettingsViewModel RemoteVm(
        List<(string Key, object? Value)> patches,
        Func<IReadOnlyDictionary<string, int?>?> readBack,
        TaskCompletionSource<bool> readSignal)
    {
        var vm = new CoreSettingsViewModel
        {
            IsRemoteTarget = true,
            DebounceFactory = action =>
            {
                action();
                return new ImmediateDebounce();
            },
            PatchConfigAsync = (key, value) =>
            {
                patches.Add((key, value));
                return Task.CompletedTask;
            },
            ReadRemotePortsAsync = () =>
            {
                readSignal.TrySetResult(true);
                return Task.FromResult(readBack());
            },
        };
        return vm;
    }

    [Fact]
    public async Task 远程端口草稿_回读一致清草稿()
    {
        var patches = new List<(string Key, object? Value)>();
        var signal = new TaskCompletionSource<bool>();
        CoreSettingsViewModel vm = RemoteVm(patches, () => new Dictionary<string, int?> { ["mixed-port"] = 7899 }, signal);

        vm.MixedPortText = "7899";
        await signal.Task;

        Assert.Contains(patches, p => p.Key == "mixed-port" && (int)p.Value! == 7899);
        Assert.Empty(vm.RemotePortEdits);   // 回读一致→草稿清
    }

    [Fact]
    public async Task 远程端口草稿_回读不一致保留草稿()
    {
        var patches = new List<(string Key, object? Value)>();
        var signal = new TaskCompletionSource<bool>();
        CoreSettingsViewModel vm = RemoteVm(patches, () => new Dictionary<string, int?> { ["mixed-port"] = 7890 }, signal);

        vm.MixedPortText = "7899";
        await signal.Task;

        Assert.True(vm.RemotePortEdits.ContainsKey("mixed-port"));   // 不一致→保留待重试
        Assert.Equal(7899, vm.RemotePortEdits["mixed-port"]);
    }

    [Fact]
    public async Task 本地端口编辑不挂草稿()
    {
        var patches = new List<(string Key, object? Value)>();
        var vm = new CoreSettingsViewModel
        {
            IsRemoteTarget = false,
            DebounceFactory = action =>
            {
                action();
                return new ImmediateDebounce();
            },
            PatchConfigAsync = (key, value) =>
            {
                patches.Add((key, value));
                return Task.CompletedTask;
            },
        };

        vm.MixedPortText = "7899";
        await Task.Yield();

        Assert.Contains(patches, p => p.Key == "mixed-port");
        Assert.Empty(vm.RemotePortEdits);
    }
}
