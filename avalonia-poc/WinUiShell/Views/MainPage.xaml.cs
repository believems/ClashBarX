namespace WinUiShell.Views
{
    /// <summary>判据⑥ WinUI 3 对照壳页面（与 ThemeShell 同内容）。</summary>
    public partial class MainPage : Page
    {
        public MainPage()
        {
            this.InitializeComponent();
        }

        private void OnOpenClicked(object sender, RoutedEventArgs e) =>
            DemoComboBox.IsDropDownOpen = true;
    }
}
