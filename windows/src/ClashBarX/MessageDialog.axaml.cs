using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Media;

namespace ClashBarX;

public enum MessageDialogButtons
{
    Ok,
    YesNo,
}

public enum MessageDialogResult
{
    None,
    Ok,
    Yes,
    No,
}

/// <summary>
/// 模态反馈对话框（源：WPF MessageBox 的对应物——Avalonia 无内置 MessageBox）。
/// 按钮文案随资源字典语言（DialogOk/DialogYes/DialogNo）；Owner 模态阻塞取结果。
/// </summary>
public partial class MessageDialog : Window
{
    private MessageDialogResult _result = MessageDialogResult.None;

    public MessageDialog()
    {
        InitializeComponent();
    }

    /// <summary>显示模态对话框并返回用户选择（yesLabel/noLabel 可选定制，缺省随语言字典）。</summary>
    public static async Task<MessageDialogResult> ShowAsync(
        Window owner, string message, MessageDialogButtons buttons,
        string? yesLabel = null, string? noLabel = null)
    {
        var dialog = new MessageDialog();
        dialog.MessageText.Text = message;
        dialog.OkButton.IsVisible = buttons == MessageDialogButtons.Ok;
        dialog.YesButton.IsVisible = buttons == MessageDialogButtons.YesNo;
        dialog.NoButton.IsVisible = buttons == MessageDialogButtons.YesNo;
        dialog.SetButtonLabels(yesLabel, noLabel);
        await dialog.ShowDialog(owner);
        return dialog._result;
    }

    private void SetButtonLabels(string? yesLabel = null, string? noLabel = null)
    {
        // 按钮文案动态填（随语言字典）——同步 UIA 名：复杂内容 Button 的 Peer 名为空，取证/无障碍不可读
        OkButton.Content = new TextBlock { Text = Res("DialogOk") ?? "OK" };
        AutomationProperties.SetName(OkButton, Res("DialogOk") ?? "OK");
        string yes = yesLabel ?? Res("DialogYes") ?? "Yes";
        string no = noLabel ?? Res("DialogNo") ?? "No";
        YesButton.Content = new TextBlock { Text = yes };
        AutomationProperties.SetName(YesButton, yes);
        NoButton.Content = new TextBlock { Text = no };
        AutomationProperties.SetName(NoButton, no);
    }

    private static string? Res(string key) =>
        Application.Current?.TryGetResource(key, null, out object? value) is true && value is string text
            ? text
            : null;

    private void OnOkClick(object? sender, RoutedEventArgs e)
    {
        _result = MessageDialogResult.Ok;
        Close();
    }

    private void OnYesClick(object? sender, RoutedEventArgs e)
    {
        _result = MessageDialogResult.Yes;
        Close();
    }

    private void OnNoClick(object? sender, RoutedEventArgs e)
    {
        _result = MessageDialogResult.No;
        Close();
    }
}
