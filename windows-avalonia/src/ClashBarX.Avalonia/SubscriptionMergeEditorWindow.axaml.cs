using Avalonia.Controls;
using Avalonia.Interactivity;
using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia;

/// <summary>
/// 订阅个性化覆写编辑窗（FR-W05 / WPF 非模态对应：Show+Activate，可调大小）。
/// 载入经 VM.OpenFor；关窗走 Closed → App 层调 VM.Close() 清草稿（本窗不自理）。
/// </summary>
public partial class SubscriptionMergeEditorWindow : Window
{
    private SubscriptionMergeViewModel? _viewModel;

    public SubscriptionMergeEditorWindow()
    {
        InitializeComponent();
    }

    /// <summary>取证入口：窗内容根（DockPanel）。</summary>
    internal DockPanel DumpRoot => RootPanel;

    /// <summary>非模态打开（源：WPF window.Show()+Activate()；VM 经参数注入，无参 ctor 供
    /// XAML 运行时加载器兼容）。</summary>
    public void OpenFor(SubscriptionMergeViewModel viewModel, string configName)
    {
        _viewModel = viewModel;
        DataContext = viewModel;
        Title = $"{TryGetString("MergeEditorWindowTitle") ?? "订阅个性化"} · {configName}";
        Show();
        Activate();
    }

    private static string? TryGetString(string key) =>
        global::Avalonia.Application.Current?.TryGetResource(key, null, out object? value) is true && value is string text
            ? text
            : null;

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();
}
