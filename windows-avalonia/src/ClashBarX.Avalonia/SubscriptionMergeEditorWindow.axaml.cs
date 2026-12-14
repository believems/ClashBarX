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

    /// <summary>取证入口：窗外框（Border 560×366，对应基线 div.modal.wide 根盒）。</summary>
    internal Border DumpRoot => WindowFrame;

    /// <summary>非模态打开（源：WPF window.Show()+Activate()；VM 经参数注入，无参 ctor 供
    /// XAML 运行时加载器兼容）。</summary>
    public void OpenFor(SubscriptionMergeViewModel viewModel, string configName)
    {
        _viewModel = viewModel;
        DataContext = viewModel;
        Title = $"{TryGetString("MergeEditorWindowTitle") ?? "订阅个性化"} · {configName}";
        // B13：面内标题「个性化合并 · {订阅名}」（13/700）与「已加载 · 时间」行（原型 openMerge 语义）
        HeadingText.Text = $"{TryGetString("MergeEditorHeading") ?? "个性化合并"} · {configName}";
        LoadedText.Text = $"{TryGetString("MergeEditorLoaded") ?? "已加载"} · {DateTime.Now:MM-dd HH:mm}";
        Show();
        Activate();
    }

    private static string? TryGetString(string key) =>
        global::Avalonia.Application.Current?.TryGetResource(key, null, out object? value) is true && value is string text
            ? text
            : null;

    private void OnCloseClick(object? sender, RoutedEventArgs e) => Close();
}
