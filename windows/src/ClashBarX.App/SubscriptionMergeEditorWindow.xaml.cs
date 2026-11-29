using System.Windows;
using ClashBarX.App.Core;

namespace ClashBarX.App;

/// <summary>
/// 订阅个性化覆写编辑窗（Issue #3，源：SubscriptionMergeEditorWindowController）：
/// 窗口复用（关窗不销毁，由 App 持单例）；用户关窗时同步清理 VM 编辑草稿。
/// </summary>
public partial class SubscriptionMergeEditorWindow : Window
{
    public SubscriptionMergeEditorWindow(SubscriptionMergeViewModel viewModel, Window owner)
    {
        InitializeComponent();
        DataContext = viewModel;
        Owner = owner;
    }

    private void OnCloseClick(object sender, RoutedEventArgs e) => Close();
}
