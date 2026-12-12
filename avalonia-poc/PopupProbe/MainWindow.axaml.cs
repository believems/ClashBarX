using Avalonia.Controls;
using Avalonia.Interactivity;

namespace PopupProbe;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
    }

    private void OnOpen(object? sender, RoutedEventArgs e)
    {
        ProbeComboBox.IsDropDownOpen = true;
        Status.Text = $"IsDropDownOpen={ProbeComboBox.IsDropDownOpen}（开了就活着）";
    }

    private async void OnOpenClose(object? sender, RoutedEventArgs e)
    {
        ProbeComboBox.IsDropDownOpen = true;
        await Task.Delay(400);
        ProbeComboBox.IsDropDownOpen = false;
        Status.Text = "开→400ms→关 完成，进程存活";
    }
}
