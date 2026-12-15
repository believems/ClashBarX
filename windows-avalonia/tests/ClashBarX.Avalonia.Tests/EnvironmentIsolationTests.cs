using ClashBarX.Avalonia.Interop;
using ClashBarX.Avalonia.Persistence;

// 环境变量是进程级状态：本组测试全部串行（xunit 同类内本就串行，跨类靠 assembly 级禁并行）
[assembly: CollectionBehavior(DisableTestParallelization = true)]

namespace ClashBarX.Avalonia.Tests;

/// <summary>环境变量作用域（用完恢复，避免污染同进程其他测试）。</summary>
internal sealed class ScopedEnv : IDisposable
{
    private readonly (string Name, string? Value)[] _saved;

    public ScopedEnv(params (string Name, string? Value)[] values)
    {
        _saved = values.Select(v => (v.Name, Environment.GetEnvironmentVariable(v.Name))).ToArray();
        foreach ((string name, string? value) in values)
        {
            Environment.SetEnvironmentVariable(name, value);
        }
    }

    public void Dispose()
    {
        foreach ((string name, string? value) in _saved)
        {
            Environment.SetEnvironmentVariable(name, value);
        }
    }
}

public class DataRootRedirectionTests
{
    private static string FormalRoot => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "ClashBarX");

    [Fact]
    public void AppDataRoot_Unset_OriginalValue()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, null));
        Assert.False(ClashBarXPaths.IsDataRootRedirected);
        Assert.Equal(FormalRoot, ClashBarXPaths.AppDataRoot());
        Assert.Equal(Path.Combine(FormalRoot, "core"), ClashBarXPaths.CoreDirectory());
        Assert.Equal(Path.Combine(FormalRoot, "core", "mihomo.exe"), ClashBarXPaths.DefaultBinaryPath());
    }

    [Fact]
    public void AppDataRoot_Set_Redirected()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-test-root-" + Guid.NewGuid().ToString("N"));
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        Assert.True(ClashBarXPaths.IsDataRootRedirected);
        Assert.Equal(Path.GetFullPath(root), ClashBarXPaths.AppDataRoot());
        Assert.Equal(Path.Combine(root, "core", "mihomo.exe"), ClashBarXPaths.DefaultBinaryPath());
        Assert.Equal(Path.Combine(root, "settings.json"), Path.Combine(ClashBarXPaths.AppDataRoot(), "settings.json"));
    }

    [Fact]
    public void AppDataRoot_OverrideBase_WinsOverEnvironment()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-test-root-" + Guid.NewGuid().ToString("N"));
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        Assert.Equal(@"X:\explicit", ClashBarXPaths.AppDataRoot(@"X:\explicit"));
    }

    [Fact]
    public void MutexAndMessageNames_Unset_Verbatim()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, null));
        Assert.Equal(@"Global\ClashBarX.Avalonia.Mutex", SingleInstanceGuard.MutexName);
        Assert.Equal("ClashBarX.Avalonia.ShowMainWindow", SingleInstanceGuard.ShowWindowMessageName);
    }

    [Fact]
    public void MutexAndMessageNames_Set_SuffixedWithSameHash()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-test-root-" + Guid.NewGuid().ToString("N"));
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        string suffix = SingleInstanceGuard.ShortPathHash(root);
        Assert.Equal(8, suffix.Length);
        Assert.Equal(@"Global\ClashBarX.Avalonia.Mutex." + suffix, SingleInstanceGuard.MutexName);
        Assert.Equal("ClashBarX.Avalonia.ShowMainWindow." + suffix, SingleInstanceGuard.ShowWindowMessageName);
    }

    [Fact]
    public void ShortPathHash_CaseAndSlashInvariant_DifferentRootsDiffer()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-hash-root");
        string upper = root.ToUpperInvariant().Replace('\\', '/');
        Assert.Equal(SingleInstanceGuard.ShortPathHash(root), SingleInstanceGuard.ShortPathHash(upper));
        Assert.NotEqual(SingleInstanceGuard.ShortPathHash(root), SingleInstanceGuard.ShortPathHash(root + "-other"));
    }

    [Fact]
    public void FatalLogDirectory_Unset_OriginalValue()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, null));
        Assert.Equal(
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ClashBarX", "logs"),
            FatalLog.LogDirectory);
    }

    [Fact]
    public void FatalLogDirectory_Set_UnderDataRoot()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-test-root-" + Guid.NewGuid().ToString("N"));
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        Assert.Equal(Path.Combine(root, "logs"), FatalLog.LogDirectory);
    }

    [Fact]
    public void WlanDiagPath_Unset_OriginalValue()
    {
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, null));
        Assert.Equal(Path.Combine(FormalRoot, "wlan-diag.log"), WlanSsidMonitor.DiagLogPath);
    }

    [Fact]
    public void WlanDiagPath_Set_Redirected()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-test-root-" + Guid.NewGuid().ToString("N"));
        using var env = new ScopedEnv((ClashBarXPaths.DataRootEnvironmentVariable, root));
        Assert.Equal(Path.Combine(root, "wlan-diag.log"), WlanSsidMonitor.DiagLogPath);
    }
}

public class SettingsStoreIsolationTests
{
    [Fact]
    public void DefaultPath_FollowsDataRoot()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-store-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(root);
        try
        {
            using var env = new ScopedEnv(
                (ClashBarXPaths.DataRootEnvironmentVariable, root),
                (Services.ForensicMode.DumpEnvironmentVariable, null));
            var store = new AppSettingsStore();
            store.Save(AppSettings.Default with { Language = "en" });
            Assert.True(File.Exists(Path.Combine(root, "settings.json")));
            Assert.Equal("en", new AppSettingsStore().Load().Language);
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    [Fact]
    public void Save_FrozenInDumpMode_LoadStillReadsMaterializedFile()
    {
        string root = Path.Combine(Path.GetTempPath(), "cbx-store-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(root);
        try
        {
            string path = Path.Combine(root, "settings.json");
            File.WriteAllText(path, """{"SystemProxyEnabled":false,"Language":"zh-Hans"}""");
            using var env = new ScopedEnv(
                (ClashBarXPaths.DataRootEnvironmentVariable, root),
                (Services.ForensicMode.DumpEnvironmentVariable, root));
            string before = File.ReadAllText(path);
            new AppSettingsStore().Save(AppSettings.Default with { Language = "en" });
            Assert.Equal(before, File.ReadAllText(path));
            Assert.Equal("zh-Hans", new AppSettingsStore().Load().Language);
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }
}
