using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

namespace ClashBarX.Interop;

/// <summary>v1.4.0 W7（源：Services/ProcessChoices.swift proc_listallpids 语义）：Win API 进程枚举。
/// 落 App 层 Interop（Core 零 P/Invoke 红线，同 FileIdentity 先例）。输出 pid＋路径＋startTime。
/// 终止经 Process.Kill＋startTime 校验防 PID 复用误杀（对齐 Mac CoreProcessIdentity）。</summary>
public static class ProcessEnumerator
{
    // EnumProcesses 导出在 psapi.dll（kernel32 仅有 K32EnumProcesses）；写 kernel32 会 EntryPointNotFound 致刷新进程空。
    [DllImport("psapi.dll", SetLastError = true)]
    private static extern bool EnumProcesses([Out] uint[] pProcessIds, uint cb, out uint pBytesReturned);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool QueryFullProcessImageName(IntPtr h, uint flags, StringBuilder buffer, ref uint size);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetProcessTimes(IntPtr h, out long creation, out long exit, out long kernel, out long user);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr h);

    private const uint ProcessQueryLimitedInformation = 0x1000;
    private const uint ProcessVmRead = 0x0010;

    /// <summary>进程快照（pid＋路径＋startTime 防复用）。</summary>
    public sealed record ProcessChoice(int Pid, string Path, long StartTime);

    /// <summary>枚举全部可查询进程（pid＋路径＋startTime）；失败个体静默跳过。</summary>
    public static IReadOnlyList<ProcessChoice> Enumerate()
    {
        var result = new List<ProcessChoice>();
        uint[] pids = new uint[4096];
        if (!EnumProcesses(pids, (uint)(pids.Length * sizeof(uint)), out uint returned))
        {
            return result;
        }

        int count = (int)(returned / sizeof(uint));
        for (int i = 0; i < count; i++)
        {
            uint pid = pids[i];
            if (pid == 0)
            {
                continue;
            }

            IntPtr handle = OpenProcess(ProcessQueryLimitedInformation | ProcessVmRead, false, pid);
            if (handle == IntPtr.Zero)
            {
                continue;
            }

            try
            {
                var buffer = new StringBuilder(1024);
                uint size = (uint)buffer.Capacity;
                if (!QueryFullProcessImageName(handle, 0, buffer, ref size))
                {
                    continue;
                }

                long startTime = 0;
                if (GetProcessTimes(handle, out long creation, out _, out _, out _))
                {
                    startTime = creation;
                }

                result.Add(new ProcessChoice((int)pid, buffer.ToString(), startTime));
            }
            finally
            {
                CloseHandle(handle);
            }
        }

        return result;
    }

    /// <summary>读单个进程 startTime（防 PID 复用校验）；失败返回 null。</summary>
    public static long? ReadStartTime(int pid)
    {
        IntPtr handle = OpenProcess(ProcessQueryLimitedInformation, false, (uint)pid);
        if (handle == IntPtr.Zero)
        {
            return null;
        }

        try
        {
            return GetProcessTimes(handle, out long creation, out _, out _, out _) ? creation : null;
        }
        finally
        {
            CloseHandle(handle);
        }
    }

    /// <summary>终止进程（startTime 校验防 PID 复用误杀；不匹配拒杀）。</summary>
    public static bool Terminate(int pid, long expectedStartTime)
    {
        long? actual = ReadStartTime(pid);
        if (actual is null || actual != expectedStartTime)
        {
            return false;
        }

        try
        {
            using var process = System.Diagnostics.Process.GetProcessById(pid);
            process.Kill();
            return true;
        }
        catch (Exception error) when (error is ArgumentException or InvalidOperationException or System.ComponentModel.Win32Exception)
        {
            return false;
        }
    }
}
