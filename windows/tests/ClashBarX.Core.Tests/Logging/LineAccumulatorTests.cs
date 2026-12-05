using System.Text;
using ClashBarX.Core.Logging;

namespace ClashBarX.Core.Tests.Logging;

/// <summary>
/// 内核输出按行切分规格（源：CoreService.LineAccumulator 8 用例口径）：多行切分 / 跨块残行 /
/// 多字节字符跨块 / 超长行截断 / 上限跨块累计 / 截断落在字符边界 / 截断后下一行完整 / 空行丢弃。
/// </summary>
public class LineAccumulatorTests
{
    private static ReadOnlySpan<byte> Bytes(string text) => Encoding.UTF8.GetBytes(text);

    [Fact]
    public void 一个块内多行切分()
    {
        var accumulator = new LineAccumulator();

        Assert.Equal(new[] { "a", "b" }, accumulator.Append(Bytes("a\nb\n")));
        Assert.Null(accumulator.FlushRemaining());
    }

    [Fact]
    public void 跨块残行累积()
    {
        var accumulator = new LineAccumulator();

        Assert.Empty(accumulator.Append(Bytes("partial")));
        Assert.Equal(new[] { "partial line" }, accumulator.Append(Bytes(" line\nnext")));
        Assert.Equal("next", accumulator.FlushRemaining());
        Assert.Null(accumulator.FlushRemaining());
    }

    [Fact]
    public void 多字节字符跨块保留()
    {
        var accumulator = new LineAccumulator();
        string line = "订阅「节点」更新完成";
        byte[] bytes = Encoding.UTF8.GetBytes(line);

        // 第一块停在「订」的 3 字节 UTF-8 序列中间
        Assert.Empty(accumulator.Append(bytes.AsSpan(0, 2).ToArray()));
        var rest = bytes[2..].Concat(new byte[] { 0x0A }).ToArray();
        Assert.Equal(new[] { line }, accumulator.Append(rest));
    }

    [Fact]
    public void 超长行在上限处截断()
    {
        var accumulator = new LineAccumulator();

        byte[] payload = new byte[LineAccumulator.MaxLineBytes * 3];
        Array.Fill(payload, (byte)0x61);
        Assert.Empty(accumulator.Append(payload));

        Assert.Equal(
            new string('a', LineAccumulator.MaxLineBytes) + LineAccumulator.TruncationMarker,
            accumulator.FlushRemaining());
    }

    [Fact]
    public void 截断上限跨块累计而非按块()
    {
        var accumulator = new LineAccumulator();

        byte[] chunk = new byte[LineAccumulator.MaxLineBytes];
        Array.Fill(chunk, (byte)0x61);
        Assert.Empty(accumulator.Append(chunk));
        Assert.Empty(accumulator.Append(chunk));

        Assert.Equal(
            new[] { new string('a', LineAccumulator.MaxLineBytes) + LineAccumulator.TruncationMarker },
            accumulator.Append(new byte[] { 0x0A }));
    }

    [Fact]
    public void 截断点落在字符边界()
    {
        var accumulator = new LineAccumulator();

        // 前 MaxLineBytes - 1 字节是 ASCII，随后的 3 字节字符放不进剩余的 1 字节
        var data = new List<byte>();
        data.AddRange(Enumerable.Repeat((byte)0x61, LineAccumulator.MaxLineBytes - 1));
        data.AddRange(Encoding.UTF8.GetBytes("中"));
        data.Add(0x0A);

        IReadOnlyList<string> lines = accumulator.Append(data.ToArray());
        string line = Assert.Single(lines);
        Assert.DoesNotContain('\uFFFD', line);
        Assert.EndsWith(LineAccumulator.TruncationMarker, line);
        Assert.Equal(new string('a', LineAccumulator.MaxLineBytes - 1) + LineAccumulator.TruncationMarker, line);
    }

    [Fact]
    public void 截断行的下一行完整()
    {
        var accumulator = new LineAccumulator();

        var data = new List<byte>();
        data.AddRange(Enumerable.Repeat((byte)0x61, LineAccumulator.MaxLineBytes * 2));
        data.Add(0x0A);
        data.AddRange(Encoding.UTF8.GetBytes("next\n"));

        IReadOnlyList<string> lines = accumulator.Append(data.ToArray());
        Assert.Equal(2, lines.Count);
        Assert.EndsWith(LineAccumulator.TruncationMarker, lines[0]);
        Assert.Equal("next", lines[1]);
    }

    [Fact]
    public void 空行丢弃()
    {
        var accumulator = new LineAccumulator();

        Assert.Equal(new[] { "kept" }, accumulator.Append(Bytes("\n  \nkept\r\n")));
    }
}
