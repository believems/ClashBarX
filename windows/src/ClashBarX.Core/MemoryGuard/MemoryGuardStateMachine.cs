namespace ClashBarX.Core.MemoryGuard;

/// <summary>单样本决议结果（ShouldRestart＝走既有重启链；JustBroken＝本次达 M 上限，会话级熔断）。</summary>
public readonly record struct MemoryGuardSampleResult(bool ShouldRestart, bool JustBroken);

/// <summary>
/// 内核内存守护状态机（IL3QHI，MEMORY 稿 §2.1 双平台共享规格，纯逻辑＋时钟注入）：
/// 连续 D=5 样本 ≥ 阈值 → 泄漏成立（去抖按样本计非时间窗，稿 M7）；冷却 600s 防抖动循环；
/// 连续重启上限 M=3（窗＝自守护启用起累计，稿 I9；清零＝冷却结束后连续 D 样本低于阈值）；
/// 达 M → 会话级熔断（重设档位/重启 App 恢复，D3 不做自动恢复）。
/// 阈值比较 ≥（lovitus evaluateCoreMemoryControl 的 inuse >= thresholdBytes 逐字）。
/// 重启后去抖计数归零重新累计；冷却期内超阈样本继续累计去抖，冷却结束仍超即再重启。
/// 非线程安全：调用方保证单线程喂入（App 层 UI 线程）。
/// </summary>
public sealed class MemoryGuardStateMachine
{
    public const int DebounceSamples = 5;
    public const int CooldownSeconds = 600;
    public const int MaxConsecutiveRestarts = 3;

    private MemoryGuardLevel _level = MemoryGuardLevel.Off;
    private int _overThresholdStreak;
    private int _belowThresholdStreak;
    private int _restartCount;
    private DateTimeOffset? _lastRestartAt;
    private bool _restartInFlight;
    private bool _broken;

    public MemoryGuardLevel Level => _level;

    public bool IsBroken => _broken;

    public int RestartCount => _restartCount;

    public bool IsEnabled => _level != MemoryGuardLevel.Off && !_broken;

    /// <summary>档位设置/重设＝守护（重新）启用：状态全清（窗＝自启用起累计，稿 I9；
    /// 熔断后重设档位即恢复，D3）。关闭档全静默。</summary>
    public void SetLevel(MemoryGuardLevel level)
    {
        _level = level;
        _overThresholdStreak = 0;
        _belowThresholdStreak = 0;
        _restartCount = 0;
        _lastRestartAt = null;
        _restartInFlight = false;
        _broken = false;
    }

    /// <summary>App 层重启链 in-flight 标记（决议时自动置 true，链尾 finally 必须归还 false）。</summary>
    public void SetRestartInFlight(bool inFlight) => _restartInFlight = inFlight;

    /// <summary>喂入一个内存样本（now 由调用方注入——fake clock 可测，不依赖真实等待）。</summary>
    public MemoryGuardSampleResult OnSample(long inuseBytes, DateTimeOffset now)
    {
        if (_level == MemoryGuardLevel.Off || _broken || _level.ThresholdBytes() is not long threshold)
        {
            return default;
        }

        if (inuseBytes >= threshold)
        {
            _belowThresholdStreak = 0;
            _overThresholdStreak++;
            if (_overThresholdStreak < DebounceSamples || _restartInFlight || InCooldown(now))
            {
                return default;
            }

            _lastRestartAt = now;
            _overThresholdStreak = 0;
            _restartInFlight = true;
            _restartCount++;
            bool justBroken = _restartCount >= MaxConsecutiveRestarts;
            _broken = justBroken;
            return new MemoryGuardSampleResult(true, justBroken);
        }

        _overThresholdStreak = 0;
        if (!InCooldown(now))
        {
            _belowThresholdStreak++;
            if (_belowThresholdStreak >= DebounceSamples)
            {
                _restartCount = 0;   // 稿 I9：冷却结束后连续 D 样本低于阈值 → 连续重启计数清零
                _belowThresholdStreak = 0;
            }
        }
        else
        {
            _belowThresholdStreak = 0;   // 冷却期内的低于阈值样本不计入清零
        }

        return default;
    }

    private bool InCooldown(DateTimeOffset now) =>
        _lastRestartAt is { } last && (now - last).TotalSeconds < CooldownSeconds;
}
