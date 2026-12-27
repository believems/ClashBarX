using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using ClashBarX.Core.Config;
using ClashBarX.Core.Logging;
using ClashBarX.Core.L10n;
using ClashBarX.Core.Runtime;

using ClashBarX.Avalonia.Persistence;
using ClashBarX.Avalonia.Interop;

namespace ClashBarX.Avalonia.Services;

/// <summary>内核生命周期状态（源：CoreService.swift 的 CoreLifecycleStatus）。</summary>
public enum CoreLifecycleStatus
{
    Stopped,
    Starting,
    Running,
    Failed,
}

/// <summary>配置 -t 预校验结果（IL3QHH：退出码 0 且未超时＝通过；Output＝合并 stdout/stderr 全文）。</summary>
public sealed record ConfigValidationResult(bool IsValid, int ExitCode, string Output, bool TimedOut = false);

/// <summary>控制器端口预检失败（W2 B4：地址无法解析 / 端口被占用；分类见 <see cref="ControllerPortPrecheckStatus"/>）。</summary>
public sealed class MihomoControllerPrecheckException : Exception
{
    public ControllerPortPrecheckStatus Status { get; }

    public MihomoControllerPrecheckException(string message, ControllerPortPrecheckStatus status)
        : base(message)
    {
        Status = status;
    }
}

/// <summary>
/// mihomo 内核 sidecar 管理（源：CoreService.swift 的 MihomoProcessManager，App 层实现）。
/// 启动参数 -d/-f/-ext-ctl 与工作目录推导对齐 Swift 版；stdout/stderr 重定向经
/// LogFloodGate 防洪后回调 OnLog。终止采用 Process.Kill(entireProcessTree)（Windows 无
/// SIGTERM 软停，对用户态 MVP 无副作用），另以 Job Object 兜底宿主崩溃时的孤儿内核。
/// </summary>
public sealed class MihomoProcessManager : IDisposable
{
    /// <summary>温和停止的退出等待预算（对齐 Swift stop 的 2s+1s 预算语义）。</summary>
    private const int StopTimeoutMilliseconds = 3000;

    /// <summary>配置 -t 校验超时（源：configValidationTimeout 默认 10s）。</summary>
    internal const int ValidationTimeoutSeconds = 10;

    /// <summary>退出路径的紧预算（对齐 Swift stopImmediately 的 0.4s+0.2s）。</summary>
    private const int ImmediateStopTimeoutMilliseconds = 600;

    private readonly object _lock = new();
    private readonly SemaphoreSlim _operationGate = new(1, 1);   // 对齐 lifecycleQueue 的串行化
    private readonly JobObjectGuard _jobGuard = new();
    private readonly LogFloodGate _logGate = new();
    /// <summary>防洪门串行锁（stdout / stderr 两条读循环并发过闸）。</summary>
    private readonly object _logGateLock = new();
    private readonly string _binaryPath;

    private Process? _process;
    private CoreLifecycleStatus _status = CoreLifecycleStatus.Stopped;
    private int? _runningPid;
    private bool _intentionalStop;

    /// <summary>内核日志行（已防洪去重）。回调可能来自线程池线程。</summary>
    public Action<string>? OnLog { get; set; }

    /// <summary>内核意外终止（非主动 stop）时的回调，参数为退出码。</summary>
    public Action<int>? OnTermination { get; set; }

    public CoreLifecycleStatus Status
    {
        get { lock (_lock) return _status; }
    }

    public int? RunningProcessId
    {
        get { lock (_lock) return _runningPid; }
    }

    public bool IsRunning
    {
        get
        {
            lock (_lock)
            {
                return _process is { HasExited: false };
            }
        }
    }

    /// <summary>当前会探测的内核二进制路径。</summary>
    public string DetectedBinaryPath => _binaryPath;

    /// <summary>内核二进制是否已放置（no-core 策略：缺失时由界面引导用户放入 core 目录，不尝试启动）。</summary>
    public bool IsBinaryPresent => File.Exists(_binaryPath);

    /// <summary>
    /// 构造管理器。默认在 %APPDATA%\ClashBarX\core\mihomo.exe 探测内核（no-core 策略）；
    /// 测试可注入假内核路径。
    /// </summary>
    public MihomoProcessManager(string? binaryPath = null)
    {
        _binaryPath = binaryPath ?? ClashBarXPaths.DefaultBinaryPath();
    }

    /// <summary>
    /// 启动内核。已在运行时幂等返回当前状态；二进制缺失抛
    /// <see cref="MihomoBinaryResolutionException"/>；控制器端口预检失败抛
    /// <see cref="MihomoControllerPrecheckException"/>（W2 B4）。
    /// </summary>
    public async Task<CoreLifecycleStatus> StartAsync(
        string configPath,
        string? workingDirectory = null,
        string controller = "127.0.0.1:9090",
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            if (IsRunning)
            {
                return Status;   // 幂等路径不预检（自己的控制器端口必然被自己占用）
            }

            EnsureControllerPortBindable(controller);
            await WaitForConfigExclusiveAccessAsync(configPath, cancellationToken).ConfigureAwait(false);
            return StartCore(configPath, workingDirectory, controller);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    /// <summary>控制器端口 bind 预检（W2 B4，对齐 Mac checkControllerPort）；失败抛分类异常。</summary>
    private static void EnsureControllerPortBindable(string controller)
    {
        ControllerPortPrecheckResult result = ControllerPortPrecheck.Check(controller);
        if (!result.Ok)
        {
            throw new MihomoControllerPrecheckException(
                result.Status == ControllerPortPrecheckStatus.InvalidAddress
                    ? CoreL10n.T("log.config.port_invalid", controller)
                    : CoreL10n.T("log.config.port_occupied", result.Detail ?? controller),
                result.Status);
        }
    }

    /// <summary>启动前配置写句柄静默退避（W2，对齐 Mac hasOpenHandle 指数等待 1→8s）；预算耗尽放行留痕。</summary>
    private async Task WaitForConfigExclusiveAccessAsync(string configPath, CancellationToken cancellationToken)
    {
        if (!File.Exists(configPath) || !ConfigHandleWaiter.IsOpenElsewhere(configPath))
        {
            return;
        }

        OnLog?.Invoke("[mihomo start] config file locked by another process; backing off (1/2/4/8s)");
        bool obtained = await new ConfigHandleWaiter()
            .WaitForExclusiveAccessAsync(configPath, cancellationToken).ConfigureAwait(false);
        if (!obtained)
        {
            OnLog?.Invoke("[mihomo start] config file still locked after backoff; starting anyway");
        }
    }

    /// <summary>温和停止：杀进程树并等待退出（经操作串行队列）。</summary>
    public async Task StopAsync(CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            StopCore(StopTimeoutMilliseconds);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    /// <summary>
    /// 退出路径的立即停止：不经操作队列、紧预算，绝不让退出流程悬挂
    /// （源：stopImmediately 的主线程调用约束）。
    /// </summary>
    public void StopImmediately() => StopCore(ImmediateStopTimeoutMilliseconds);

    public async Task<CoreLifecycleStatus> RestartAsync(
        string configPath,
        string? workingDirectory = null,
        string controller = "127.0.0.1:9090",
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            StopCore(StopTimeoutMilliseconds);
            // W2 B4：重启与启动同语义（Mac restart→start→checkControllerPort 同序——停完才 bind 预检）
            EnsureControllerPortBindable(controller);
            await WaitForConfigExclusiveAccessAsync(configPath, cancellationToken).ConfigureAwait(false);
            return StartCore(configPath, workingDirectory, controller);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    /// <summary>
    /// 配置 -t 预校验（IL3QHH，稿 §2.3，源：CoreService.validateConfig ["-d", dir, "-f", path, "-t"]）：
    /// 一次性子进程，不落常驻进程/状态机、不经 lifecycle 操作队列（与运行中内核无涉，-t 不绑端口）。
    /// 捕获合并 stdout/stderr 全文＋退出码；超时杀进程树（Mac terminate→SIGKILL 同型）。
    /// 二进制缺失抛 <see cref="MihomoBinaryResolutionException"/>（StartCore 同型）。
    /// </summary>
    public async Task<ConfigValidationResult> ValidateConfigAsync(
        string configPath,
        string? workingDirectory = null,
        int timeoutMilliseconds = ValidationTimeoutSeconds * 1000,
        CancellationToken cancellationToken = default)
    {
        if (!File.Exists(_binaryPath))
        {
            throw new MihomoBinaryResolutionException(Path.GetDirectoryName(_binaryPath) ?? _binaryPath);
        }

        string resolvedWorkingDirectory = workingDirectory ?? ResolveWorkingDirectory(configPath);
        var startInfo = new ProcessStartInfo(_binaryPath)
        {
            WorkingDirectory = resolvedWorkingDirectory,
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            CreateNoWindow = true,
        };
        startInfo.ArgumentList.Add("-d");
        startInfo.ArgumentList.Add(resolvedWorkingDirectory);
        startInfo.ArgumentList.Add("-f");
        startInfo.ArgumentList.Add(configPath);
        startInfo.ArgumentList.Add("-t");

        using var process = new Process { StartInfo = startInfo };
        process.Start();
        Task<string> stdoutTask = process.StandardOutput.ReadToEndAsync();
        Task<string> stderrTask = process.StandardError.ReadToEndAsync();

        using var timeoutSource = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeoutSource.CancelAfter(timeoutMilliseconds);
        bool timedOut = false;
        try
        {
            await process.WaitForExitAsync(timeoutSource.Token).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            timedOut = !cancellationToken.IsCancellationRequested;
            KillValidationProcess(process);
            if (!timedOut)
            {
                throw;   // 外部取消语义上抛（进程已杀防孤儿）
            }
        }

        string output = (await stdoutTask.ConfigureAwait(false) + await stderrTask.ConfigureAwait(false)).Trim();
        int exitCode = timedOut ? -1 : process.ExitCode;
        return new ConfigValidationResult(!timedOut && exitCode == 0, exitCode, output, timedOut);
    }

    /// <summary>校验进程超时/取消收尾：杀进程树＋紧预算等待（流随之关闭，读任务自然完成）。</summary>
    private static void KillValidationProcess(Process process)
    {
        try
        {
            process.Kill(entireProcessTree: true);
        }
        catch (InvalidOperationException)
        {
            // 进程恰在此时退出
        }
        catch (Win32Exception)
        {
            // 权限竞态：-t 短命进程自然退出兜底
        }

        try
        {
            process.WaitForExit(1000);
        }
        catch (SystemException)
        {
            // 等待失败不阻塞校验路径
        }
    }

    public void Dispose()
    {
        try
        {
            StopCore(ImmediateStopTimeoutMilliseconds);
        }
        finally
        {
            // 关 Job 句柄 = kill-on-close 兜底：宿主退出后内核（含孙进程）被系统终结
            _jobGuard.Dispose();
            _operationGate.Dispose();
        }
    }

    // ---- 内部实现 ----

    private CoreLifecycleStatus StartCore(string configPath, string? workingDirectory, string controller)
    {
        lock (_lock)
        {
            if (_process is { HasExited: false })
            {
                return _status;   // 幂等（源：start 的已运行分支）
            }

            _intentionalStop = false;
            _status = CoreLifecycleStatus.Starting;
        }

        if (!File.Exists(_binaryPath))
        {
            var reason = new MihomoBinaryResolutionException(Path.GetDirectoryName(_binaryPath) ?? _binaryPath);
            lock (_lock)
            {
                _status = CoreLifecycleStatus.Failed;
            }

            OnLog?.Invoke($"[mihomo error] {reason.Message}");
            throw reason;
        }

        string resolvedWorkingDirectory = workingDirectory ?? ResolveWorkingDirectory(configPath);
        var startInfo = new ProcessStartInfo(_binaryPath)
        {
            WorkingDirectory = resolvedWorkingDirectory,
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            CreateNoWindow = true,
        };

        // 源：args = ["-d", workdir, "-f", configPath, "-ext-ctl", controller]
        startInfo.ArgumentList.Add("-d");
        startInfo.ArgumentList.Add(resolvedWorkingDirectory);
        startInfo.ArgumentList.Add("-f");
        startInfo.ArgumentList.Add(configPath);
        startInfo.ArgumentList.Add("-ext-ctl");
        startInfo.ArgumentList.Add(controller);

        var process = new Process { StartInfo = startInfo, EnableRaisingEvents = true };
        process.Exited += (_, _) => HandleProcessTermination(process);

        try
        {
            process.Start();
            // 自读 BaseStream（ReadAsync 循环）+ LineAccumulator 切行：框架 BeginOutputReadLine 按
            // 行回调，对没有换行的超长输出在内部无界缓冲直到换行出现，期间事件不触发、内存持续
            // 增长（源：fa62c89 同款缺陷的 Windows 对等修复）
            _ = ReadLogStreamAsync(process.StandardOutput.BaseStream);
            _ = ReadLogStreamAsync(process.StandardError.BaseStream);

            // Job Object 兜底失败不阻断启动（Kill(entireProcessTree) 仍在主动退出路径生效）
            if (!_jobGuard.TryAssign(process))
            {
                OnLog?.Invoke("[mihomo job] failed to assign job object; crash-orphan guard inactive");
            }
        }
        catch (Exception error)
        {
            process.Dispose();
            string reason = $"Failed to launch mihomo: {error.Message}";
            lock (_lock)
            {
                _status = CoreLifecycleStatus.Failed;
                _intentionalStop = false;
            }

            OnLog?.Invoke($"[mihomo error] {reason}");
            throw;
        }

        lock (_lock)
        {
            _process = process;
            _runningPid = process.Id;
            _status = CoreLifecycleStatus.Running;
        }

        OnLog?.Invoke(
            $"[mihomo started] pid={process.Id} controller={controller} binary={_binaryPath} workdir={resolvedWorkingDirectory}");
        return CoreLifecycleStatus.Running;
    }

    private void StopCore(int timeoutMilliseconds)
    {
        Process? process;
        lock (_lock)
        {
            _intentionalStop = true;
            process = _process;
        }

        if (process == null)
        {
            lock (_lock)
            {
                _status = CoreLifecycleStatus.Stopped;
                _intentionalStop = false;
            }

            return;
        }

        if (process.HasExited)
        {
            HandleProcessTermination(process);
            return;
        }

        // Windows 无 SIGTERM 软停：直接杀整棵进程树（= SIGKILL 语义）；
        // TUN 阶段上服务模式时再考虑优雅停机
        OnLog?.Invoke($"[mihomo stop] kill process tree pid={process.Id}");
        try
        {
            process.Kill(entireProcessTree: true);
        }
        catch (InvalidOperationException)
        {
            // 进程恰在此时退出
        }
        catch (Win32Exception)
        {
            // 进程已死或权限竞态，继续走终态确认
        }

        try
        {
            process.WaitForExit(timeoutMilliseconds);
        }
        catch (SystemException)
        {
            // 等待失败不阻塞退出路径
        }

        HandleProcessTermination(process);
    }

    /// <summary>区分有意停止与意外终止，清理状态并回调（源：handleProcessTermination）。</summary>
    private void HandleProcessTermination(Process terminated)
    {
        bool handled;
        bool intentional;
        lock (_lock)
        {
            if (!ReferenceEquals(_process, terminated))
            {
                return;
            }

            intentional = _intentionalStop;
            _intentionalStop = false;
            _process = null;
            _runningPid = null;
            _status = CoreLifecycleStatus.Stopped;
            handled = true;
        }

        if (!handled)
        {
            return;
        }

        int exitCode = 0;
        try
        {
            exitCode = terminated.ExitCode;
        }
        catch (InvalidOperationException)
        {
            // 被杀进程拿不到退出码时按 0 处理
        }

        if (intentional)
        {
            OnLog?.Invoke($"[mihomo stopped] exit={exitCode}");
        }
        else
        {
            OnLog?.Invoke($"[mihomo terminated] exit={exitCode}");
            OnTermination?.Invoke(exitCode);
        }

        terminated.Dispose();
    }

    /// <summary>
    /// 日志流读取循环（源：wireLogPipe 的对等实现）：块到达交 LineAccumulator 切行（单行 4096 字节
    /// 上限 + UTF-8 字符边界截断），切出的行过防洪门后回调 OnLog；流关闭时冲刷无换行尾巴。
    /// 进程停止时流被关闭——ReadAsync 抛 IOException / ObjectDisposedException 或返回 0，循环自然终点。
    /// </summary>
    private async Task ReadLogStreamAsync(Stream stream)
    {
        var accumulator = new LineAccumulator();
        var buffer = new byte[8192];
        try
        {
            while (true)
            {
                int read = await stream.ReadAsync(buffer).ConfigureAwait(false);
                if (read <= 0)
                {
                    break;
                }

                EmitLogLines(accumulator.Append(buffer.AsSpan(0, read)));
            }

            if (accumulator.FlushRemaining() is { } tail)
            {
                EmitLogLines(new[] { tail });
            }
        }
        catch (Exception error) when (error is IOException or ObjectDisposedException)
        {
            // 进程停止时管道关闭：读循环正常终点
        }
        catch (Exception error)
        {
            // IL3HVE 原稿 B8：扩至全异常并留痕——不得依赖「当前 OnLog 生产无订阅者」这一
            // 偶然事实（一旦挂上订阅者，其余异常即逃逸 unobserved）。日志流读取属后台、
            // 无用户成功预期，只留痕不弹 toast。
            FatalLog.Note("[core-log-stream] " + error.Message);
        }
    }

    /// <summary>切出的行过防洪门（两流读循环并发，闸串行化）后回调 OnLog。</summary>
    private void EmitLogLines(IReadOnlyList<string> lines)
    {
        lock (_logGateLock)
        {
            foreach (string accepted in _logGate.Accept(lines))
            {
                OnLog?.Invoke(accepted);
            }
        }
    }

    /// <summary>
    /// 工作目录推导：配置文件所在目录；目录名为 "config" 时取其父目录
    /// （源：resolveWorkingDirectoryURL；符号链接解析在 Windows 上省略）。
    /// </summary>
    internal static string ResolveWorkingDirectory(string configPath)
    {
        string directory = Path.GetFullPath(Path.GetDirectoryName(Path.GetFullPath(configPath))!);
        if (string.Equals(Path.GetFileName(directory), "config", StringComparison.OrdinalIgnoreCase))
        {
            string? parent = Path.GetDirectoryName(directory);
            if (parent != null)
            {
                return parent;
            }
        }

        return directory;
    }
}
