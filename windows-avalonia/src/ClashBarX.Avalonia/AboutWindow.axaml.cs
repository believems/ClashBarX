using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using ClashBarX.Avalonia.Services;
using ClashBarX.Core.L10n;

namespace ClashBarX.Avalonia;

/// <summary>
/// 关于窗（FR-W01 / 原型 aboutMask）：版本标题「ClashBarX v{版本}」+ 副行（内核版本 · 生效配置）
/// + 数据目录（只读可复制）+ 打开发布页 + 关闭。数据由 App 层装配推送（源：WPF AboutWindow 平移）。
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
        window.AppVersionText.Text = string.IsNullOrEmpty(appVersion)
            ? "ClashBarX"
            : $"ClashBarX {WithVPrefix(appVersion)}";
        string kernel = string.IsNullOrEmpty(kernelVersion) ? "—" : WithVPrefix(kernelVersion);
        string config = string.IsNullOrEmpty(configName)
            ? CoreL10n.T("about.active_config.none")
            : configName;
        // 副行照基线形态「mihomo v{内核} · 生效配置「{配置}」」；标签走既有资源，英文用双引号
        string configLabel = Res("AboutActiveConfigLabel") ?? "Active config";
        string configPart = CoreL10n.Language == CoreLanguage.English
            ? $"{configLabel} \"{config}\""
            : $"{configLabel}「{config}」";
        window.AboutSubLine.Text = $"mihomo {kernel} · {configPart}";
        window.DataDirBox.Text = dataDirectory;
        return window;
    }

    /// <summary>取证入口：窗内容根（StackPanel）。</summary>
    internal StackPanel DumpRoot => RootPanel;

    private void OnOpenReleaseClick(object? sender, RoutedEventArgs e) =>
        _ = ShellNavigator.TryOpenUrl(ReleasesUrl, out _);

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();

    // Issue IL27XB 同口径：版本值已带 v 原样、缺失才补，避免双 v 前缀
    private static string WithVPrefix(string version) =>
        version[0] == 'v' ? version : $"v{version}";

    private static string? Res(string key) =>
        Application.Current?.TryGetResource(key, null, out object? value) is true && value is string text
            ? text
            : null;
}