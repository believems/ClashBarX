namespace ClashBarX.Core.MemoryGuard;

/// <summary>内存守护阈值档（IL3QHI，MEMORY 稿 §2.1：lovitus 对照五档＋关闭；默认关闭 BOSS 已拍 D1）。</summary>
public enum MemoryGuardLevel
{
    Off,
    Mb500,
    Gb1,
    Gb2,
    Gb5,
}

/// <summary>档位纯逻辑映射（lovitus CoreMemoryControlLevel 同型）。</summary>
public static class MemoryGuardLevelExtensions
{
    /// <summary>阈值字节（lovitus thresholdBytes 逐字：MiB/GiB 二进制；关闭＝null）。</summary>
    public static long? ThresholdBytes(this MemoryGuardLevel level) => level switch
    {
        MemoryGuardLevel.Mb500 => 500L * 1024 * 1024,
        MemoryGuardLevel.Gb1 => 1L * 1024 * 1024 * 1024,
        MemoryGuardLevel.Gb2 => 2L * 1024 * 1024 * 1024,
        MemoryGuardLevel.Gb5 => 5L * 1024 * 1024 * 1024,
        _ => null,
    };

    /// <summary>档位显示文案键（CoreL10n zh/en 成对，键集合一致性测试自动覆盖）。</summary>
    public static string LabelKey(this MemoryGuardLevel level) => level switch
    {
        MemoryGuardLevel.Mb500 => "memory_guard.level.500mb",
        MemoryGuardLevel.Gb1 => "memory_guard.level.1gb",
        MemoryGuardLevel.Gb2 => "memory_guard.level.2gb",
        MemoryGuardLevel.Gb5 => "memory_guard.level.5gb",
        _ => "memory_guard.level.off",
    };
}
