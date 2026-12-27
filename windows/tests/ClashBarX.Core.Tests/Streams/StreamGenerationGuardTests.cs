using ClashBarX.Core.Streams;

namespace ClashBarX.Core.Tests.Streams;

/// <summary>流回调世代护栏规格（W1，对齐 Mac A4「client === apiClient」语义）。</summary>
public class StreamGenerationGuardTests
{
    [Fact]
    public async Task 世代未前进时回调放行()
    {
        long generation = 5;
        int invoked = 0;
        Func<ReadOnlyMemory<byte>, Task> handler = StreamGenerationGuard.Wrap(
            () => generation,
            _ =>
            {
                invoked++;
                return Task.CompletedTask;
            });

        await handler(new byte[] { 1 });

        Assert.Equal(1, invoked);
    }

    [Fact]
    public async Task 世代前进后旧回调整包丢弃不落UI()
    {
        long generation = 5;
        int invoked = 0;
        Func<ReadOnlyMemory<byte>, Task> handler = StreamGenerationGuard.Wrap(
            () => generation,
            _ =>
            {
                invoked++;
                return Task.CompletedTask;
            });

        generation = 6;   // 切机：UpdateCredentials / client 重建使世代前进
        await handler(new byte[] { 1 });

        Assert.Equal(0, invoked);
    }
}
