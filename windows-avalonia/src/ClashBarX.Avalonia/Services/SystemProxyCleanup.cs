using ClashBarX.Avalonia.Persistence;
using ClashBarX.Core.SystemProxy;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 卸载强杀兜底后的系统代理匹配清理（IL3QKX，稿 D10/D11）。
/// 强杀绕过 Dispose → ProxyEnable 残留 1 指向死端口 → 用户断网；本清理只翻开关
/// （复用 Controller.Disable 已测逻辑含广播），不动 ProxyServer/Override。
/// 匹配判据六要素钉死（稿 §2.4，不得自行发明）：注册表现值与持久化
/// SystemProxyLastServer 逐字相等＋host 本地白名单＋ProxyEnable==1＋任一读取失败一律不动。
/// 远程目标裁定不清（D12：远程内核很可能仍在跑，翻开关＝掐掉用户仍在用的代理＝自伤）。
/// </summary>
internal static class SystemProxyCleanup
{
    /// <summary>CLI 入口（--cleanup-proxy）：真实注册表＋真实设置，做完即退（短命进程不建 UI）。</summary>
    internal static void Run()
    {
        bool cleaned = TryCleanupMatchingProxy(new WindowsSystemProxyController(), new AppSettingsStore());
        FatalLog.Note(cleaned ? "[cleanup-proxy] matched, proxy disabled" : "[cleanup-proxy] not matched, untouched");
    }

    /// <summary>六要素匹配成立才调 Disable；返回是否清理（供日志与单测断言）。controller/store 可注入隔离测试。</summary>
    internal static bool TryCleanupMatchingProxy(WindowsSystemProxyController controller, AppSettingsStore store)
    {
        try
        {
            SystemProxySnapshot snapshot = controller.Read();
            string lastServer = store.Load().SystemProxyLastServer;
            if (string.IsNullOrEmpty(lastServer)                                        // 字段空/缺失（旧版本升级）→ 不动
                || !snapshot.Enabled                                                    // ProxyEnable 已 0 → 不动
                || !string.Equals(snapshot.Server, lastServer, StringComparison.Ordinal)   // 用户改过（逐字）→ 不动
                || !IsLocalHost(snapshot.Server))                                       // 远程 host → 不动（D12）
            {
                return false;
            }

            controller.Disable();
            return true;
        }
        catch (Exception error)
        {
            // 任一读取失败／文件不可读 → 一律不动（显式 fail-safe，禁「读不到就当匹配」）
            FatalLog.Note("[cleanup-proxy] read failed, untouched: " + error.Message);
            return false;
        }
    }

    /// <summary>host ∈ {127.0.0.1, localhost}（大小写不敏感）；ServerDisplay 形态 Host:Port 或裸 Host。</summary>
    private static bool IsLocalHost(string? server)
    {
        if (server is null)
        {
            return false;
        }

        int colon = server.LastIndexOf(':');
        string host = colon >= 0 ? server[..colon] : server;
        return string.Equals(host, "127.0.0.1", StringComparison.OrdinalIgnoreCase)
            || string.Equals(host, "localhost", StringComparison.OrdinalIgnoreCase);
    }
}
