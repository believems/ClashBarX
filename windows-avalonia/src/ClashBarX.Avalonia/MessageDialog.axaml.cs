using Avalonia;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Media;

namespace ClashBarX.Avalonia;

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

    /// <summary>显示模态对话框并返回用户选择。</summary>
    public static async Task<MessageDialogResult> ShowAsync(
        Window owner, string message, MessageDialogButtons buttons)
    {
        var dialog = new MessageDialog();
        dialog.MessageText.Text = message;
        dialog.OkButton.IsVisible = buttons == MessageDialogButtons.Ok;
        dialog.YesButton.IsVisible = buttons == MessageDialogButtons.YesNo;
        dialog.NoButton.IsVisible = buttons == MessageDialogButtons.YesNo;
        dialog.SetButtonLabels();
        await dialog.ShowDialog(owner);
        return dialog._result;
    }

    private void SetButtonLabels()
    {
        OkButton.Content = new TextBlock { Text = Res("DialogOk") ?? "OK" };
        YesButton.Content = new TextBlock { Text = Res("DialogYes") ?? "Yes" };
        NoButton.Content = new TextBlock { Text = Res("DialogNo") ?? "No" };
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
