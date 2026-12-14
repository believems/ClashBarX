namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 取证模式判据与参数（VISUAL_ALIGN_PLAN §4.1）：CLASHBARX_VISUAL_DUMP=<输出目录> 设即进入
/// 应用内离屏取证——软件渲染、跳过启动更新检查、设置写回冻结（数据态两次运行一致）。
/// 与数据根重定向（CLASHBARX_DATA_ROOT）配套使用；两者都未设时一切行为逐字不变。
/// </summary>
internal static class ForensicMode
{
    public const string DumpEnvironmentVariable = "CLASHBARX_VISUAL_DUMP";

    /// <summary>取证模式开关（输出目录非空即开）。</summary>
    public static bool IsVisualDump =>
        Environment.GetEnvironmentVariable(DumpEnvironmentVariable) is { Length: > 0 };

    /// <summary>取证输出目录（未设返回 null）。</summary>
    public static string? DumpOutputDirectory =>
        Environment.GetEnvironmentVariable(DumpEnvironmentVariable) is { Length: > 0 } dir
            ? System.IO.Path.GetFullPath(dir)
            : null;

    /// <summary>渲染倍率（CLASHBARX_VISUAL_SCALE，默认 1；入库并排图用 1 倍率）。</summary>
    public static double Scale =>
        double.TryParse(Environment.GetEnvironmentVariable("CLASHBARX_VISUAL_SCALE"),
            System.Globalization.CultureInfo.InvariantCulture, out double scale) && scale > 0
            ? scale
            : 1.0;

    /// <summary>主题清单（CLASHBARX_VISUAL_THEMES，默认 light,dark）。</summary>
    public static string[] Themes =>
        Environment.GetEnvironmentVariable("CLASHBARX_VISUAL_THEMES") is { Length: > 0 } themes
            ? themes.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            : new[] { "light", "dark" };

    /// <summary>面清单（CLASHBARX_VISUAL_SURFACES，逗号分隔；缺省全部）。</summary>
    public static string[]? Surfaces =>
        Environment.GetEnvironmentVariable("CLASHBARX_VISUAL_SURFACES") is { Length: > 0 } surfaces
            ? surfaces.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            : null;

    /// <summary>取证控制器地址覆盖（端口组 +10000 时启动器设置；仅数据根重定向时生效）。</summary>
    public static string? ControllerOverride =>
        Persistence.ClashBarXPaths.IsDataRootRedirected
        && Environment.GetEnvironmentVariable("CLASHBARX_CONTROLLER") is { Length: > 0 } controller
            ? controller
            : null;
}
