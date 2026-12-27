using ClashBarX.Interop;

namespace ClashBarX.Tests.Interop;

/// <summary>W7 进程枚举真实 Win API 回归（防 DllImport 库写错致刷新进程空；仅 Windows 跑）。</summary>
public class ProcessEnumeratorTests
{
    [Fact]
    public void Enumerate_真实返回非空且路径可读()
    {
        if (!OperatingSystem.IsWindows())
        {
            return;
        }

        IReadOnlyList<ProcessEnumerator.ProcessChoice> list = ProcessEnumerator.Enumerate();
        Assert.NotEmpty(list);
        Assert.All(list, p => Assert.False(string.IsNullOrEmpty(p.Path)));
        Assert.Contains(list, p => p.Pid == Environment.ProcessId);
    }

    [Fact]
    public void ReadStartTime_自身进程非空()
    {
        if (!OperatingSystem.IsWindows())
        {
            return;
        }

        Assert.NotNull(ProcessEnumerator.ReadStartTime(Environment.ProcessId));
    }
}
