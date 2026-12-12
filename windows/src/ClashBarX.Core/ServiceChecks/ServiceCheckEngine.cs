using System.Diagnostics;
using System.Net.Http;

namespace ClashBarX.Core.ServiceChecks;

/// <summary>
/// 常量（源：ServiceCheckConstants）：探测超时 8s 是本功能的独立口径
///（刻意与守护的 6s 分离，勿挂到守护常量）；刷新周期 60s。
/// </summary>
public static class ServiceCheckConstants
{
    /// <summary>单次探测总超时（源：probeTimeout = 8s，对齐 Mac request 8s / resource 10s 的下限）。</summary>
    public static readonly TimeSpan ProbeTimeout = TimeSpan.FromSeconds(8);

    /// <summary>面板打开期间的刷新周期（源：refreshInterval = 60s）。</summary>
    public static readonly TimeSpan RefreshInterval = TimeSpan.FromSeconds(60);
}

/// <summary>探测口抽象（可注入 mock；源：ServiceCheckProbing）。</summary>
public interface IServiceCheckProber
{
    Task<ServiceCheckStatus> ProbeAsync(Uri url, CancellationToken cancellationToken = default);
}

/// <summary>
/// HEAD 探测引擎（源：ServiceCheckEngine）：显式 UseProxy = true 走系统代理——
/// 测的是「经代理出口访问该站」的视角，勿 bypass；任意 HTTP 响应（含 4xx/5xx）
/// 即视为通（测连通不测业务，勿加 EnsureSuccessStatusCode）；外部取消归 Pending，
/// 内部 8s 超时归 Failed("Timeout")。超时用逐请求 CTS 实现，不设全局
/// HttpClient.Timeout——8s 只属于探测，不是 App 其他 HTTP 的口径。
/// </summary>
public sealed class ServiceCheckEngine : IServiceCheckProber, IDisposable
{
    private readonly HttpClient _client;

    public ServiceCheckEngine(HttpMessageHandler? handler = null)
    {
        // 显式声明走系统代理（源：URLSession ephemeral 默认遵循系统代理的对应形态）
        HttpMessageHandler effectiveHandler = handler ?? new HttpClientHandler { UseProxy = true };
        _client = new HttpClient(effectiveHandler, disposeHandler: handler is null);
    }

    public async Task<ServiceCheckStatus> ProbeAsync(Uri url, CancellationToken cancellationToken = default)
    {
        var watch = Stopwatch.StartNew();
        try
        {
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            timeout.CancelAfter(ServiceCheckConstants.ProbeTimeout);

            using var request = new HttpRequestMessage(HttpMethod.Head, url);
            using HttpResponseMessage response = await _client
                .SendAsync(request, HttpCompletionOption.ResponseHeadersRead, timeout.Token)
                .ConfigureAwait(false);

            // SendAsync 正常返回即 HTTP 响应（HttpClient 只处理 http/https，URL 已在表单校验限定）；
            // 任意状态码（含 4xx/5xx）都证明链路可达
            return ServiceCheckStatus.Ok((int)watch.ElapsedMilliseconds);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            return ServiceCheckStatus.Pending;   // 外部取消（关面板/重开探测），源：CancellationError → pending
        }
        catch (OperationCanceledException)
        {
            return ServiceCheckStatus.Failed("Timeout");   // 8s 探测超时
        }
        catch (HttpRequestException error) when (error.HttpRequestError == HttpRequestError.NameResolutionError)
        {
            return ServiceCheckStatus.Failed("Host not found");
        }
        catch (HttpRequestException error) when (error.HttpRequestError == HttpRequestError.ConnectionError)
        {
            return ServiceCheckStatus.Failed("Connection refused");
        }
        catch (HttpRequestException error)
        {
            return ServiceCheckStatus.Failed(error.Message);
        }
        catch (Exception error)
        {
            return ServiceCheckStatus.Failed(error.Message);
        }
    }

    public void Dispose() => _client.Dispose();
}
