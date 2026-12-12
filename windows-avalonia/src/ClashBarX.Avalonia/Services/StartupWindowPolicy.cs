namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 启动主窗呈现判定（源：b90e56f 的 --minimized 显式静默扩展为 IL28TK 默认静默进托盘）。
/// </summary>
public static class StartupWindowPolicy
{
    /// <summary>
    /// 是否在启动时显示主窗：--minimized（开机自启命令携带）恒静默——显式参数优先于开关；
    /// 无参启动看静默开关（默认开=只进托盘，关=恢复启动弹主窗的既有行为）。
    /// 二次启动经 ActivateInstance 唤窗走托盘「显示主窗」链路，不受此判定影响。
    /// </summary>
    public static bool ShouldShowMainWindow(bool hasMinimizedArgument, bool silentStartupEnabled) =>
        !hasMinimizedArgument && !silentStartupEnabled;
}
