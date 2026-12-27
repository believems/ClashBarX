namespace ClashBarX.Core.Config;

/// <summary>
/// 自有写入登记（W2，对齐 Mac recordConfigWrite 语义）：订阅更新 / 导入 / 回滚等自有写入落盘后
/// 登记「路径＋签名」；目录监视防抖到期判定时先问登记——同路径且当前签名一致即视为自写，
/// 调用方按「更新基线、不重载」处理，自己写的文件不再被监视器当外部改动。
/// 命中即一次性消费；登记超时（默认 15s，覆盖 1s 防抖＋判定余量的保守上界）自动失效；容量有界。
/// </summary>
public sealed class ConfigWriteLedger
{
    /// <summary>登记有效期（防抖已对齐 1s，15s 为含判定余量的保守上界）。</summary>
    public static readonly TimeSpan DefaultExpiry = TimeSpan.FromSeconds(15);

    private const int MaxEntries = 32;

    private readonly object _lock = new();
    private readonly List<Entry> _entries = new();
    private readonly TimeSpan _expiry;
    private readonly TimeProvider _timeProvider;

    private sealed record Entry(string Path, ConfigFileSignature Signature, long RecordedAtTicks);

    public ConfigWriteLedger(TimeSpan? expiry = null, TimeProvider? timeProvider = null)
    {
        _expiry = expiry ?? DefaultExpiry;
        _timeProvider = timeProvider ?? TimeProvider.System;
    }

    /// <summary>登记一次自有写入（落盘后调用；文件签名读不到则不登记——判定无从命中）。</summary>
    public void Record(string path)
    {
        ConfigFileSignature? signature = ConfigFileSignature.Read(path);
        if (signature is null)
        {
            return;
        }

        lock (_lock)
        {
            Prune();
            string normalized = Path.GetFullPath(path);
            _entries.RemoveAll(entry => entry.Path == normalized);
            _entries.Add(new Entry(normalized, signature.Value, _timeProvider.GetUtcNow().UtcTicks));
            if (_entries.Count > MaxEntries)
            {
                _entries.RemoveAt(0);   // 最旧出列（容量有界，防泄漏）
            }
        }
    }

    /// <summary>
    /// 判定是否刚登记的自有写入：路径命中且当前签名与登记一致才消费并返回 true；
    /// 用户在自写之后又改过文件（签名前进）则不命中——外部改动照常重载。
    /// </summary>
    public bool TryConsumeOwnWrite(string path)
    {
        string normalized = Path.GetFullPath(path);
        lock (_lock)
        {
            Prune();
            ConfigFileSignature? current = ConfigFileSignature.Read(path);
            if (current is null)
            {
                return false;
            }

            int index = _entries.FindIndex(entry => entry.Path == normalized && entry.Signature == current.Value);
            if (index < 0)
            {
                return false;
            }

            _entries.RemoveAt(index);
            return true;
        }
    }

    private void Prune()
    {
        long cutoff = _timeProvider.GetUtcNow().UtcTicks - _expiry.Ticks;
        _entries.RemoveAll(entry => entry.RecordedAtTicks < cutoff);
    }
}
