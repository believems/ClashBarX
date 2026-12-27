using System.Net;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using ClashBarX.Core.Json;
using System.Diagnostics.CodeAnalysis;

namespace ClashBarX.Core.Mihomo;

/// <summary>
/// mihomo External Controller 的 HTTP 客户端（源：MihomoAPIService.swift）。
/// 行为规格：2xx 判定成功；GET 的传输层失败自动重试至多 3 次（间隔 250ms），其余方法不重试；
/// 每个端点独立超时；控制会话与长耗时会话分离（每主机连接数 6/12）。
/// </summary>
public sealed class MihomoApiClient : IMihomoApiClient
{
    /// <summary>重试间隔（源：send 循环里的 250ms Task.sleep）。</summary>
    private static readonly TimeSpan RetryInterval = TimeSpan.FromMilliseconds(250);

    /// <summary>进程级世代计数器：跨实例单调递增（构造与 UpdateCredentials 各进一格）。</summary>
    private static long s_generationCounter;

    private readonly object _credentialsLock = new();
    private string _controller;
    private string? _secret;
    private long _generation;

    private readonly HttpClient _controlClient;
    private readonly HttpClient _longRunningClient;
    private readonly HttpMessageHandler? _ownedControlHandler;
    private readonly HttpMessageHandler? _ownedLongRunningHandler;

    /// <summary>
    /// 构造客户端。<paramref name="handler"/> 供测试注入桩 handler；生产缺省按会话档位
    /// 自建 SocketsHttpHandler（无 cookie、不缓存、环回地址绕过代理）。
    /// </summary>
    public MihomoApiClient(string controller, string? secret = null, HttpMessageHandler? handler = null)
    {
        _controller = controller;
        _secret = secret;
        _generation = Interlocked.Increment(ref s_generationCounter);

        if (handler != null)
        {
            _controlClient = new HttpClient(handler, disposeHandler: false) { Timeout = Timeout.InfiniteTimeSpan };
            _longRunningClient = new HttpClient(handler, disposeHandler: false) { Timeout = Timeout.InfiniteTimeSpan };
        }
        else
        {
            var controlHandler = CreateDefaultHandler(maxConnectionsPerServer: 6);
            var longRunningHandler = CreateDefaultHandler(maxConnectionsPerServer: 12);
            _controlClient = new HttpClient(controlHandler) { Timeout = Timeout.InfiniteTimeSpan };
            _longRunningClient = new HttpClient(longRunningHandler) { Timeout = Timeout.InfiniteTimeSpan };
            _ownedControlHandler = controlHandler;
            _ownedLongRunningHandler = longRunningHandler;
        }
    }

    public string Controller
    {
        get { lock (_credentialsLock) return _controller; }
    }

    /// <summary>
    /// 世代令牌（W1，对齐 Mac A4「client === apiClient」护栏）：构造与每次 UpdateCredentials 递增。
    /// in-flight 响应落 UI 前比对捕获值——已前进即旧目标数据，整包丢弃。
    /// </summary>
    public long Generation => Volatile.Read(ref _generation);

    public void UpdateCredentials(string controller, string? secret)
    {
        lock (_credentialsLock)
        {
            _controller = controller;
            _secret = secret;
            _generation = Interlocked.Increment(ref s_generationCounter);
        }
    }

    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder/命名策略等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    public async Task<T> RequestAsync<T>(MihomoEndpoint endpoint, CancellationToken cancellationToken = default)
        where T : class, IJsonRoot
    {
        byte[] data = await SendAsync(endpoint, cancellationToken).ConfigureAwait(false);
        T? result = JsonSerializer.Deserialize<T>(data, JsonSharedOptions.Json);
        return result ?? throw MihomoApiException.InvalidResponse();
    }

    public Task RequestNoResponseAsync(MihomoEndpoint endpoint, CancellationToken cancellationToken = default) =>
        SendAsync(endpoint, cancellationToken);

    public IWebSocketConnection CreateWebSocketConnection(MihomoEndpoint endpoint)
    {
        MihomoWebSocketRequest request = BuildWebSocketRequest(endpoint);
        return new ClientWebSocketConnection(request);
    }

    public void Dispose()
    {
        _controlClient.Dispose();
        _longRunningClient.Dispose();
        _ownedControlHandler?.Dispose();
        _ownedLongRunningHandler?.Dispose();
    }

    // ---- 发送与重试 ----

    internal async Task<byte[]> SendAsync(MihomoEndpoint endpoint, CancellationToken externalCancellationToken)
    {
        HttpClient client = endpoint.UsesLongRunningSession ? _longRunningClient : _controlClient;
        // 源：maxAttempts = method == .get ? 3 : 1
        int maxAttempts = endpoint.Method == MihomoHttpMethod.Get ? 3 : 1;
        Exception? lastError = null;

        for (int attempt = 0; attempt < maxAttempts; attempt++)
        {
            try
            {
                return await SendOnceAsync(client, endpoint, externalCancellationToken).ConfigureAwait(false);
            }
            catch (Exception error)
            {
                lastError = error;
                if (!ShouldRetryInSend(error, endpoint, attempt) || attempt == maxAttempts - 1)
                {
                    throw;
                }

                await Task.Delay(RetryInterval, externalCancellationToken).ConfigureAwait(false);
            }
        }

        throw lastError ?? MihomoApiException.InvalidResponse();
    }

    private async Task<byte[]> SendOnceAsync(
        HttpClient client, MihomoEndpoint endpoint, CancellationToken externalCancellationToken)
    {
        (Uri uri, string? authorization) = BuildHttpTarget(endpoint);
        using var request = new HttpRequestMessage(endpoint.Method.ToHttpMethod(), uri);

        // 源：所有请求统一带 Content-Type: application/json（含无 body 的请求）。
        // .NET 的请求头集合会丢弃内容头，因此无 body 时也挂空内容（Content-Length: 0）。
        request.Content = new ByteArrayContent(endpoint.Body ?? Array.Empty<byte>());
        request.Content.Headers.TryAddWithoutValidation("Content-Type", "application/json");

        if (authorization != null)
        {
            request.Headers.TryAddWithoutValidation("Authorization", authorization);
        }

        using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(externalCancellationToken);
        timeoutCts.CancelAfter(endpoint.Timeout);
        try
        {
            using HttpResponseMessage response = await client
                .SendAsync(request, timeoutCts.Token)
                .ConfigureAwait(false);

            if (!response.IsSuccessStatusCode)
            {
                // 源：String(data:,utf8) ?? "unknown error"。读取中断链则向上传播（外层按 networkConnectionLost 重试）
                string message = await response.Content.ReadAsStringAsync(timeoutCts.Token).ConfigureAwait(false);
                return (int)response.StatusCode switch
                {
                    // W2 B8：401/403 专类（secret 不匹配 / 拒绝访问是配置错误，不是一般请求失败）
                    401 => throw MihomoApiException.AuthFailed(message),
                    403 => throw MihomoApiException.Forbidden(message),
                    _ => throw MihomoApiException.HttpError((int)response.StatusCode, message),
                };
            }

            byte[] body = await response.Content.ReadAsByteArrayAsync(timeoutCts.Token).ConfigureAwait(false);
            if (LooksLikeHtml(body))
            {
                // W2 B8：HTTP 200 但正文是 HTML（captive portal / 代理插页劫持）→ invalidResponse 细类，
                // 上层按「响应不可用」处理而非 JSON 解析错误
                throw MihomoApiException.InvalidResponseHtml(Encoding.UTF8.GetString(body));
            }

            return body;
        }
        catch (OperationCanceledException) when (!externalCancellationToken.IsCancellationRequested)
        {
            // 端点超时（外部取消不在此列，会原样向上传播）
            throw new TimeoutException(
                $"mihomo request timed out ({endpoint.Timeout.TotalSeconds:0.##}s): {endpoint.Method} {uri.PathAndQuery}");
        }
    }

    /// <summary>HTML 正文前缀探测（W2 B8：跳过前导空白后首个字符为 &lt; 即按 HTML 处理，只看前 512 字节）。</summary>
    internal static bool LooksLikeHtml(byte[] body)
    {
        int limit = Math.Min(body.Length, 512);
        for (int index = 0; index < limit; index++)
        {
            byte current = body[index];
            if (current is 0x20 or 0x09 or 0x0A or 0x0D)
            {
                continue;   // 前导空白
            }

            return current == (byte)'<';
        }

        return false;
    }

    internal static bool ShouldRetryInSend(Exception error, MihomoEndpoint endpoint, int attempt)
    {
        if (!ShouldRetryTransport(error))
        {
            return false;
        }

        // 源：超时仅当端点超时 < 5s 且是第一次尝试时才重试
        if (error is TimeoutException)
        {
            return endpoint.Timeout < TimeSpan.FromSeconds(5) && attempt == 0;
        }

        return true;
    }

    /// <summary>
    /// 可重试的传输层错误（源：shouldRetry 的 URLError code 白名单）：
    /// 连接失败 / DNS 解析失败 / 协议层中断 / 响应中途断链 / body 读取断链 / 超时。
    /// 业务错误（非 2xx）与非传输异常一律不可重试。
    /// </summary>
    internal static bool ShouldRetryTransport(Exception error) => error switch
    {
        TimeoutException => true,
        IOException => true,
        HttpRequestException httpRequestException => httpRequestException.HttpRequestError
            is HttpRequestError.ConnectionError
            or HttpRequestError.NameResolutionError
            or HttpRequestError.HttpProtocolError
            or HttpRequestError.ResponseEnded,
        _ => false,
    };

    private (Uri Uri, string? Authorization) BuildHttpTarget(MihomoEndpoint endpoint)
    {
        (string controller, string? secret) = SnapshotCredentials();
        string url = MihomoUrlBuilder.BuildHttpUrl(controller, endpoint);
        return (ParseUri(url), BuildAuthorizationHeader(secret));
    }

    internal MihomoWebSocketRequest BuildWebSocketRequest(MihomoEndpoint endpoint)
    {
        (string controller, string? secret) = SnapshotCredentials();
        string url = MihomoUrlBuilder.BuildWebSocketUrl(controller, endpoint);
        Uri uri = ParseUri(url);

        var headers = new Dictionary<string, string>();
        string? authorization = BuildAuthorizationHeader(secret);
        if (authorization != null)
        {
            headers["Authorization"] = authorization;
        }

        return new MihomoWebSocketRequest(uri, headers);
    }

    private (string Controller, string? Secret) SnapshotCredentials()
    {
        lock (_credentialsLock)
        {
            return (_controller, _secret);
        }
    }

    private static Uri ParseUri(string url)
    {
        try
        {
            return new Uri(url, UriKind.Absolute);
        }
        catch (UriFormatException)
        {
            throw MihomoApiException.InvalidUrl();
        }
    }

    private static string? BuildAuthorizationHeader(string? secret) =>
        string.IsNullOrEmpty(secret) ? null : $"Bearer {secret}";

    private static SocketsHttpHandler CreateDefaultHandler(int maxConnectionsPerServer) => new()
    {
        UseCookies = false,
        AllowAutoRedirect = false,
        AutomaticDecompression = DecompressionMethods.None,
        MaxConnectionsPerServer = maxConnectionsPerServer,
        PooledConnectionLifetime = TimeSpan.FromMinutes(10),
        Proxy = new LoopbackBypassWebProxy(),
        UseProxy = true,
    };
}
