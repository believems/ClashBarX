namespace ClashBarX.Core.Config;

/// <summary>
/// 配置文件签名（W2 升级为 LastWriteTimeUtc + Length + FileNumber 三元组，对齐 Mac B1 的
/// {mtime, size, inode}）：mtime/size 相同而内容写入新文件（原子写 Move 覆盖＝新索引）时
/// 身份仍可区分，写入方暂停不碰 mtime/size 的「看似无变化」不再漏判。
/// </summary>
public readonly record struct ConfigFileSignature(DateTime LastWriteTimeUtc, long Length, ulong FileNumber)
{
    /// <summary>
    /// 文件身份解析器（W2）：Windows 等价 st_dev/st_ino 的读取注入点——由 App 层装配
    /// （Core 分层红线：零 P/Invoke，LayeringGuardTests；Avalonia 轨启动时接
    /// Interop/FileIdentity.ReadFileNumber）。未装配时 fileNumber 恒 0，判定退化为旧二元组语义。
    /// </summary>
    public static Func<string, ulong?>? FileNumberResolver { get; set; }

    /// <summary>读取文件当前签名；文件不存在或属性不可读返回 null（调用方按「无变化」处理，不重载）。</summary>
    public static ConfigFileSignature? Read(string path)
    {
        try
        {
            var info = new FileInfo(path);
            if (!info.Exists)
            {
                return null;
            }

            ulong fileNumber = FileNumberResolver?.Invoke(path) ?? 0;
            return new ConfigFileSignature(info.LastWriteTimeUtc, info.Length, fileNumber);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}

/// <summary>
/// 配置重载判定门（事件当信号、签名做判定，源：macOS 配置目录监视自愈的 Windows 同构）：
/// FileSystemWatcher 事件只负责触发防抖（原子保存的临时文件、rename 覆盖、先删后建等
/// 各形态事件路径都不等于目标文件，按路径放行会漏检）；防抖到期后读当前选中配置的
/// 签名与基线比对——有变化才放行重载并更新基线。文件不存在 / 属性不可读 / 签名未变
/// 一律不放行（半截文件与缺文件不重载）。
/// 基线由调用方在配置内容被内核实际加载的时点刷新（启动 / 重启 / 切换 / 订阅更新落盘 / 重载后）。
/// </summary>
public sealed class ConfigReloadGate
{
    private ConfigFileSignature? _baseline;

    /// <summary>刷新基线为文件当前签名（内核加载该配置内容后调用；文件不存在则清空基线）。</summary>
    public void UpdateBaseline(string path) => _baseline = ConfigFileSignature.Read(path);

    /// <summary>
    /// 信号到达时的判定：签名与基线不同才返回 true，并把基线更新为当前签名
    /// （消费语义——同一签名只放行一次，后续事件不再重复重载）。
    /// </summary>
    public bool TryConsumeChange(string path)
    {
        ConfigFileSignature? current = ConfigFileSignature.Read(path);
        if (current is null || current == _baseline)
        {
            return false;
        }

        _baseline = current;
        return true;
    }
}
