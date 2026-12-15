using Avalonia.Controls;
using Avalonia.Interactivity;
using ClashBarX.Avalonia.Services;

namespace ClashBarX.Avalonia;

/// <summary>
/// 无内核安装引导窗（FR-W02 / WPF CoreSetupGuideWindow 平移）：说明三步+目录只读框+
/// 打开发布页/打开内核目录+关闭；打开动作失败走行内状态行（不弹窗）。弹出策略（首次/
/// 手动）与防重入归 AppHost（源 FirstRunGuidePolicy + ShowCoreSetupGuide）。
/// </summary>
public partial class CoreSetupGuideWindow : Window
{
    private const string MihomoReleasesUrl = "https://github.com/MetaCubeX/mihomo/releases";

    public CoreSetupGuideWindow()
    {
        InitializeComponent();
    }

    /// <summary>装配内核目录并模态显示。</summary>
    public static async Task ShowAsync(Window owner, string coreDirectory)
    {
        var window = new CoreSetupGuideWindow();
        window.CoreDirectoryBox.Text = coreDirectory;
        await window.ShowDialog(owner);
    }

    private void OnOpenReleasePageClick(object? sender, RoutedEventArgs e)
    {
        if (!ShellNavigator.TryOpenUrl(MihomoReleasesUrl, out string? error))
        {
            ShowStatus(error);
        }
    }

    private void OnOpenCoreDirectoryClick(object? sender, RoutedEventArgs e)
    {
        if (!ShellNavigator.TryOpenDirectory(CoreDirectoryBox.Text ?? string.Empty, out string? error))
        {
            ShowStatus(error);
        }
    }

    private void ShowStatus(string? message)
    {
        StatusText.Text = message ?? "—";
        StatusText.IsVisible = true;
    }

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();
}
