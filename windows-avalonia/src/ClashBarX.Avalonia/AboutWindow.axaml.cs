using Avalonia.Controls;
using Avalonia.Interactivity;
using ClashBarX.Avalonia.Services;

namespace ClashBarX.Avalonia;

/// <summary>
/// 关于窗（FR-W01 / 原型 aboutMask）：应用版本+内核版本（仅运行时）+生效配置+数据目录
/// （只读可复制）+打开发布页+关闭。数据由 App 层装配推送（源：WPF AboutWindow 平移）。
/// </summary>
public partial class AboutWindow : Window
{
    private const string ReleasesUrl = "https://github.com/believems/ClashBarX/releases";

    public AboutWindow()
    {
        InitializeComponent();
    }

    /// <summary>装配内容并模态显示（kernelVersion 为空=内核未运行显示 —）。</summary>
    public static async Task ShowAsync(
        Window owner, string appVersion, string? kernelVersion, string configName, string dataDirectory)
    {
        AboutWindow window = CreateForDump(appVersion, kernelVersion, configName, dataDirectory);
        await window.ShowDialog(owner);
    }

    /// <summary>装配内容不显示（取证入口离屏取证用；ShowAsync 同链路）。</summary>
    internal static AboutWindow CreateForDump(
        string appVersion, string? kernelVersion, string configName, string dataDirectory)
    {
        var window = new AboutWindow();
        window.AppVersionText.Text = appVersion;
        window.KernelVersionText.Text = string.IsNullOrEmpty(kernelVersion)
            ? "—"
            : kernelVersion;
        window.ActiveConfigText.Text = string.IsNullOrEmpty(configName)
            ? ClashBarX.Core.L10n.CoreL10n.T("about.active_config.none")
            : configName;
        window.DataDirBox.Text = dataDirectory;
        return window;
    }

    /// <summary>取证入口：窗内容根（StackPanel）。</summary>
    internal StackPanel DumpRoot => RootPanel;

    private void OnOpenReleaseClick(object? sender, RoutedEventArgs e) =>
        _ = ShellNavigator.TryOpenUrl(ReleasesUrl, out _);

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();
}
