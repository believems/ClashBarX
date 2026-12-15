using System.IO;

namespace ClashBarX.Avalonia.Persistence;

/// <summary>运行时数据目录约定（源：MIGRATION-GUIDE.md §5，%APPDATA%\ClashBarX）。</summary>
public static class ClashBarXPaths
{
    /// <summary>数据根重定向环境变量（取证隔离用；未设时一切路径与名称逐字不变）。</summary>
    public const string DataRootEnvironmentVariable = "CLASHBARX_DATA_ROOT";

    /// <summary>数据根是否被环境变量重定向（取证运行判据）。</summary>
    public static bool IsDataRootRedirected =>
        Environment.GetEnvironmentVariable(DataRootEnvironmentVariable) is { Length: > 0 };

    /// <summary>数据根目录（配置 / 订阅 / 状态；内核与 Geo 资源在其 core/ 子目录）。
    /// CLASHBARX_DATA_ROOT 设即重定向（取证数据态隔离，VISUAL_ALIGN_PLAN §4.1）。</summary>
    public static string AppDataRoot(string? overrideBase = null)
    {
        if (overrideBase is not null)
        {
            return overrideBase;
        }

        string? redirected = Environment.GetEnvironmentVariable(DataRootEnvironmentVariable);
        return redirected is { Length: > 0 }
            ? Path.GetFullPath(redirected)
            : Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "ClashBarX");
    }

    /// <summary>mihomo 内核目录（no-core 策略：首启引导用户放置 mihomo.exe）。</summary>
    public static string CoreDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "core");

    /// <summary>默认内核二进制位置。</summary>
    public static string DefaultBinaryPath(string? overrideBase = null) =>
        Path.Combine(CoreDirectory(overrideBase), "mihomo.exe");

    /// <summary>默认运行配置文件位置（M2 订阅导入前的手工配置入口）。</summary>
    public static string DefaultConfigPath(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "config.yaml");

    /// <summary>规则覆写三文件目录（源：workingDirectoryManager.root/overrides）。</summary>
    public static string OverridesDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "overrides");

    /// <summary>覆写生成的运行时配置目录（源：stateDirectory/runtime）。</summary>
    /// <summary>前置代理注入版运行时配置目录（源：macOS stateDirectory/corp）。</summary>
    public static string CorpProxyDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "state", "corp");

    public static string RuntimeConfigDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "state", "runtime");

    /// <summary>订阅合并覆写文件目录（源：workingDirectoryManager.root/merge-overrides）。</summary>
    public static string MergeOverridesDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "merge-overrides");

    /// <summary>订阅合并产物运行时配置目录（源：stateDirectory/merged）。</summary>
    public static string MergedRuntimeDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "state", "merged");

    /// <summary>TUN 策略对齐产物目录（订阅自带 tun: true 时组装链生成的禁用版，state/tun）。</summary>
    public static string TunPolicyDirectory(string? overrideBase = null) =>
        Path.Combine(AppDataRoot(overrideBase), "state", "tun");
}

/// <summary>内核二进制缺失（源：CoreService.swift 的 MihomoBinaryResolutionError）。</summary>
public sealed class MihomoBinaryResolutionException : Exception
{
    public string ExpectedPath { get; }

    public MihomoBinaryResolutionException(string expectedPath)
        : base($"mihomo binary not found. Expected an executable named 'mihomo.exe' in {expectedPath}.")
    {
        ExpectedPath = expectedPath;
    }
}
