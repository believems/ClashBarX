using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Services;
using ClashBarX.Core.SystemProxy;
using Microsoft.Win32;

namespace ClashBarX.Avalonia.Tests.Core;

/// <summary>
/// W9 退出清理→启动恢复全链真机集成取证（隔离 HKCU 子键＋隔离 settings 文件，broadcast 关）：
/// 走真实 WindowsSystemProxyController 的注册表 Enable/Disable/Read-back API（真机注册表路径），
/// 但不触碰 BOSS 真实 Internet Settings、不发全局广播。覆盖「开代理→退出清理成功落 key→reader 挂恢复」
/// 与「无前提→key false→reader 不恢复」。失败判定（读回仍开/写异常）由 Core 假控制器真值表覆盖。
/// </summary>
public class SystemProxyQuitCleanupIntegrationTests : IDisposable
{
    private readonly string _registryPath = $@"Software\ClashBarX-WB-Test-{Guid.NewGuid():N}";
    private readonly string _settingsPath = Path.Combine(Path.GetTempPath(), $"clashbarx-wb-settings-{Guid.NewGuid():N}.json");

    public void Dispose()
    {
        try
        {
            Registry.CurrentUser.DeleteSubKeyTree(_registryPath, throwOnMissingSubKey: false);
        }
        catch (Exception)
        {
            // 清理失败不影响用例结论
        }

        try
        {
            File.Delete(_settingsPath);
        }
        catch (IOException)
        {
        }
    }

    private static SystemProxyTarget Target() => new("127.0.0.1", 7897, Array.Empty<string>());

    [Fact]
    public void 开代理退出清理成功落key_reader挂恢复()
    {
        var controller = new WindowsSystemProxyController(_registryPath, broadcast: false);
        using var service = new SystemProxyService(controller);
        var store = new AppSettingsStore(_settingsPath);

        // 开代理（真实注册表写 ProxyEnable=1）
        service.Enable(Target());
        Assert.True(controller.Read().Enabled);

        // 退出清理（真实 Disable 写 0＋写后读回）
        bool cleanupSucceeded = SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false);
        Assert.True(cleanupSucceeded);
        Assert.False(controller.Read().Enabled);   // 注册表确已翻 0

        // writer 落 key
        store.Save(store.Load() with { SystemProxyQuitCleanupSucceeded = cleanupSucceeded });

        // reader 据 key 挂恢复意图（开关关＋清理成功 → QuitMemory）
        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(
            store.Load().AutoEnableSystemProxyOnLaunch,
            store.Load().SystemProxyQuitCleanupSucceeded);
        Assert.Equal(SystemProxyLaunchRestoreSource.QuitMemory, machine.PendingSource);
    }

    [Fact]
    public void 无managed前提退出_key为false_reader不恢复()
    {
        var controller = new WindowsSystemProxyController(_registryPath, broadcast: false);
        using var service = new SystemProxyService(controller);   // 未 Enable → 无前提
        var store = new AppSettingsStore(_settingsPath);

        bool cleanupSucceeded = SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: false);
        Assert.False(cleanupSucceeded);

        store.Save(store.Load() with { SystemProxyQuitCleanupSucceeded = cleanupSucceeded });

        var machine = new SystemProxyLaunchRestoreMachine();
        machine.EvaluateAtLaunch(
            store.Load().AutoEnableSystemProxyOnLaunch,
            store.Load().SystemProxyQuitCleanupSucceeded);
        Assert.Null(machine.PendingSource);
    }

    [Fact]
    public void 远程目标态退出不清_注册表保持开()
    {
        var controller = new WindowsSystemProxyController(_registryPath, broadcast: false);
        using var service = new SystemProxyService(controller);
        service.Enable(Target());

        bool cleanupSucceeded = SystemProxyQuitCleanup.TryCleanup(service, isRemoteTarget: true);

        Assert.False(cleanupSucceeded);
        Assert.True(controller.Read().Enabled);   // 远程不清，注册表仍开（D12）
    }
}
