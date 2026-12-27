namespace ClashBarX.Core.SystemProxy;

/// <summary>
/// 退出清理结果判定（W9 件I C6，对齐 Mac D4 终稿 writer 语义）：
/// 有 managedSystemProxy 前提（存在开启意图 ExpectedTarget）且非远程目标才执行清理；
/// Disable 后读回 ProxyEnable==0 视为成功（写后读回口径），写异常或读回仍开视为失败。
/// 结果由调用方落 AppSettings 清理结果 key，reader 据此决定启动恢复意图。
/// 远程目标态不清（D12：远程内核很可能仍在跑，翻开关＝掐掉用户仍在用的代理）。
/// </summary>
public static class SystemProxyQuitCleanup
{
    /// <summary>执行退出清理并返回是否成功（无前提/远程/失败均返回 false）。</summary>
    public static bool TryCleanup(SystemProxyService service, bool isRemoteTarget)
    {
        if (service.ExpectedTarget is null || isRemoteTarget)
        {
            return false;
        }

        try
        {
            service.Disable();   // 内部已写后读回 LastSnapshot
            return service.LastSnapshot is { Enabled: false };
        }
        catch (Exception)
        {
            return false;   // 注册表写异常归入失败（残留由 --cleanup-proxy 兜底收）
        }
    }
}
