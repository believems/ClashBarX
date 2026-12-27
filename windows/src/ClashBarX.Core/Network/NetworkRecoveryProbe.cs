using System.Net;

namespace ClashBarX.Core.Network;

/// <summary>
/// v1.4.0 W3（上游 bcb7fe25 移植，源：Services/NetworkMonitorService.swift NetworkRecoveryProbe）：
/// 绕过系统代理的直连探测——恢复流程先确认真互联网可达再动内核，坏订阅不再引发无限重启。
/// 判定三态：204 成／200 且 body 含 &lt;body&gt;Success&lt;/body&gt;（大小写不敏感）成／其他败。
/// 不跟随重定向（captive portal 的 302 不算可达，对齐 Mac http.url == url 语义）。
/// </summary>
public static class NetworkRecoveryProbe
{
    public static readonly string[] Endpoints =
    {
        "https://www.gstatic.com/generate_204",
        "https://captive.apple.com/hotspot-detect.html",
    };

    /// <summary>请求超时 3s、资源总超时 5s（源：timeoutIntervalForRequest 3 / resource 5）。</summary>
    public static readonly TimeSpan RequestTimeout = TimeSpan.FromSeconds(3);
    public static readonly TimeSpan ResourceTimeout = TimeSpan.FromSeconds(5);

    /// <summary>三态判定（源：isSuccessful(status:data:)）。204 成；200+Success 成；其他败。</summary>
    public static bool IsSuccessful(int status, string? body)
    {
        if (status == 204)
        {
            return true;
        }

        return status == 200
            && body is not null
            && body.Contains("<body>Success</body>", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>直连可达探测（源：canReachInternet）。注入 handler 供测试；默认绕系统代理、不跟随重定向。</summary>
    public static async Task<bool> CanReachInternetAsync(
        HttpMessageHandler? handler = null,
        CancellationToken cancellationToken = default)
    {
        // 本地代理可能仍配置着而核已停——必须绕代理直连（源：connectionProxyDictionary = [:]）
        HttpMessageHandler effectiveHandler = handler ?? new SocketsHttpHandler
        {
            UseProxy = false,
            Proxy = null,
            AllowAutoRedirect = false,
        };

        try
        {
            using var client = new HttpClient(effectiveHandler, disposeHandler: handler is null)
            {
                Timeout = ResourceTimeout,
            };

            foreach (string endpoint in Endpoints)
            {
                if (cancellationToken.IsCancellationRequested || !Uri.TryCreate(endpoint, UriKind.Absolute, out Uri? url))
                {
                    return false;
                }

                try
                {
                    using var request = new HttpRequestMessage(HttpMethod.Get, url);
                    using var timeoutSource = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
                    timeoutSource.CancelAfter(RequestTimeout);

                    using HttpResponseMessage response = await client
                        .SendAsync(request, HttpCompletionOption.ResponseContentRead, timeoutSource.Token)
                        .ConfigureAwait(false);
                    string body = await response.Content.ReadAsStringAsync(timeoutSource.Token).ConfigureAwait(false);
                    if (IsSuccessful((int)response.StatusCode, body))
                    {
                        return true;
                    }
                }
                catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
                {
                    // 单端点超时换下一端点
                }
                catch (HttpRequestException)
                {
                    // 单端点传输错误换下一端点
                }
            }

            return false;
        }
        catch (Exception error) when (error is HttpRequestException or TaskCanceledException)
        {
            return false;
        }
    }
}
