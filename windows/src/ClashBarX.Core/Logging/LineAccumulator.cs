using System.Text;

namespace ClashBarX.Core.Logging;

/// <summary>
/// 内核输出按 \n 切行；未到上限的残行跨块累积，超过单行上限的部分丢弃并加截断标记
/// （内核无换行狂刷时残行缓冲不再无限增长；源：CoreService.LineAccumulator 的对等实现）。
/// 截断点回退到 UTF-8 字符边界——被丢弃的第一个字节若是续字节（10xxxxxx），其所在字符
/// 跨过截断点，整字符一起舍去，免得残行以残缺序列结尾而解码失败。
/// </summary>
public sealed class LineAccumulator
{
    public const int MaxLineBytes = 4096;
    public const string TruncationMarker = " ...[truncated]";

    /// <summary>严格 UTF-8 解码：无效序列抛异常（对应 Swift String(data:encoding:) 失败返回 nil，整行丢弃）。</summary>
    private static readonly UTF8Encoding StrictUtf8 = new(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: true);

    private readonly List<byte> _carry = new();
    private bool _isTruncated;

    /// <summary>追加一个输出块，返回其中切出的完整行（一次遍历切分；空行 / 无效 UTF-8 整行丢弃）。</summary>
    public IReadOnlyList<string> Append(ReadOnlySpan<byte> chunk)
    {
        var lines = new List<string>();
        int start = 0;
        while (start < chunk.Length)
        {
            int newline = chunk[start..].IndexOf((byte)'\n');
            if (newline < 0)
            {
                break;
            }

            Absorb(chunk.Slice(start, newline));
            if (TakeLine() is { } line)
            {
                lines.Add(line);
            }

            start += newline + 1;
        }

        Absorb(chunk[start..]);
        return lines;
    }

    /// <summary>流关闭时冲刷残行（无换行结尾的尾巴）；无残行返回 null。</summary>
    public string? FlushRemaining() => _carry.Count == 0 ? null : TakeLine();

    private void Absorb(ReadOnlySpan<byte> fragment)
    {
        int room = MaxLineBytes - _carry.Count;
        if (fragment.Length <= room)
        {
            _carry.AddRange(fragment.ToArray());
            return;
        }

        int kept = room;
        while (kept > 0 && (fragment[kept] & 0xC0) == 0x80)
        {
            kept--;
        }

        _carry.AddRange(fragment[..kept].ToArray());
        _isTruncated = true;
    }

    private string? TakeLine()
    {
        ReadOnlySpan<byte> carry = System.Runtime.InteropServices.CollectionsMarshal.AsSpan(_carry);
        string? line = _isTruncated
            ? Normalize(carry) is { } normalized ? normalized + TruncationMarker : null
            : Normalize(carry);
        _carry.Clear();
        _isTruncated = false;
        return line;
    }

    private static string? Normalize(ReadOnlySpan<byte> data)
    {
        if (data.Length == 0)
        {
            return null;
        }

        string raw;
        try
        {
            raw = StrictUtf8.GetString(data);
        }
        catch (DecoderFallbackException)
        {
            return null;
        }

        string trimmed = raw.Trim();
        return trimmed.Length == 0 ? null : trimmed;
    }
}
