using ClashBarX.Avalonia.ViewModels;

namespace ClashBarX.Avalonia.Persistence;

/// <summary>连接页筛选/排序偏好持久化（IL3QHB，PARITY 稿 §2.2）：存 Windows 枚举名 ToString()，
/// 无效值回退默认（对齐 Mac ?? .default 同型）；搜索词不落盘（对齐 Mac 边界）。
/// 回填/写回由 AppHost.SetupConnectionsPage 装配（既有 PropertyChanged 观察器扩展）。</summary>
internal static class ConnectionsViewPreferences
{
    internal static bool IsPreferenceProperty(string? propertyName) =>
        propertyName is nameof(ConnectionsPageViewModel.TransportFilter)
            or nameof(ConnectionsPageViewModel.SortKey)
            or nameof(ConnectionsPageViewModel.IsSortDescending);

    internal static ConnectionsTransportFilter ParseTransportFilter(string? value) =>
        Enum.TryParse(value, ignoreCase: true, out ConnectionsTransportFilter filter) && Enum.IsDefined(filter)
            ? filter
            : ConnectionsTransportFilter.All;

    internal static ConnectionsSortKey ParseSortKey(string? value) =>
        Enum.TryParse(value, ignoreCase: true, out ConnectionsSortKey key) && Enum.IsDefined(key)
            ? key
            : ConnectionsSortKey.Default;

    /// <summary>启动回填（须在 DataContext 装配前调用，ComboBox 初读即恢复值）。</summary>
    internal static void Restore(ConnectionsPageViewModel page, AppSettings settings)
    {
        page.TransportFilter = ParseTransportFilter(settings.ConnectionsTransportFilter);
        page.SortKey = ParseSortKey(settings.ConnectionsSortKey);
        page.IsSortDescending = settings.ConnectionsSortDescending;
    }

    internal static void Save(ConnectionsPageViewModel page, AppSettingsStore store) =>
        store.Save(store.Load() with
        {
            ConnectionsTransportFilter = page.TransportFilter.ToString(),
            ConnectionsSortKey = page.SortKey.ToString(),
            ConnectionsSortDescending = page.IsSortDescending,
        });
}
