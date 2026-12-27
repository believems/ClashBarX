namespace ClashBarX.Core.Streams;

/// <summary>
/// 流回调世代护栏（W1，对齐 Mac A4「client === apiClient」语义）：
/// 回调注册时经 <paramref name="currentGeneration"/> 捕获当时世代，
/// payload 到达时重新取值比对——世代已前进（切机 UpdateCredentials / 重建 client）即整包丢弃，
/// 旧目标 in-flight 数据不落 UI。世代源推荐 MihomoApiClient.Generation（进程级单调）。
/// </summary>
public static class StreamGenerationGuard
{
    /// <summary>包裹 payload 回调：仅世代未前进时放行 <paramref name="inner"/>，否则静默丢弃。</summary>
    public static Func<ReadOnlyMemory<byte>, Task> Wrap(
        Func<long> currentGeneration,
        Func<ReadOnlyMemory<byte>, Task> inner)
    {
        long generation = currentGeneration();
        return payload => currentGeneration() == generation
            ? inner(payload)
            : Task.CompletedTask;
    }
}
