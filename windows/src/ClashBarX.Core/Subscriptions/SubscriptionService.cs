using System.IO;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Diagnostics.CodeAnalysis;

namespace ClashBarX.Core.Subscriptions;

/// <summary>
/// 订阅导入/管理（源：ConfigService.swift 的 ConfigImportService 与 Boss 的 M2 分解）：
/// 下载（UA 携带 clash.meta/版本、5MB 上限双保险）→ Clash 配置校验（proxies 任一键）→
/// 落盘 configs\{host}.yaml（host 优先命名防撞名）→ 原子写与同内容跳过 →
/// 订阅记录/选择/删除持久化。HttpMessageHandler 可注入供单测。
/// </summary>
public sealed class SubscriptionService
{
    /// <summary>单订阅大小上限（源：maxRemoteConfigBytes）。</summary>
    public const int MaxRemoteConfigBytes = 5 * 1024 * 1024;

    /// <summary>下载超时（源：timeoutIntervalForRequest 15s）。</summary>
    private static readonly TimeSpan DownloadTimeout = TimeSpan.FromSeconds(15);

    private readonly object _gate = new();
    private readonly HttpMessageHandler _handler;
    private readonly string _configsDirectory;
    private readonly string _storeFilePath;

    public SubscriptionService(
        string configsDirectory,
        string storeFilePath,
        HttpMessageHandler? handler = null)
    {
        _configsDirectory = configsDirectory;
        _storeFilePath = storeFilePath;
        _handler = handler ?? new SocketsHttpHandler
        {
            UseCookies = false,
            AllowAutoRedirect = true,
            AutomaticDecompression = System.Net.DecompressionMethods.None,
        };
    }

    /// <summary>
    /// 订阅下载代理决议（Issue #2 决策点 3，源：macOS corpProxySubscriptionEndpoint）：
    /// 返回非 null 时本次下载经该代理拨出；未启用前置代理时返回 null 走默认 handler。
    /// 由 App 层按当前设置注入，Core 不感知设置存储。
    /// </summary>
    public Func<System.Net.IWebProxy?>? ProxyResolver { get; set; }

    /// <summary>
    /// 自有写入通知（W2，对齐 Mac recordConfigWrite 语义）：导入/更新落盘成功后回调目标路径，
    /// 调用方登记 ConfigWriteLedger，目录监视按「自写→更新基线」处理，不触发重载。
    /// </summary>
    public event Action<string>? ConfigWritten;

    /// <summary>按次构造下载 handler：有企业代理时独立 handler（用完即弃），避免污染共享 handler。</summary>
    private HttpMessageHandler ResolveDownloadHandler()
    {
        System.Net.IWebProxy? proxy = ProxyResolver?.Invoke();
        return proxy is null
            ? _handler
            : new HttpClientHandler { Proxy = proxy, UseProxy = true };
    }

    /// <summary>当前订阅记录列表。</summary>
    public IReadOnlyList<SubscriptionInfo> List()
    {
        lock (_gate)
        {
            return LoadStoreNoLock().Subscriptions;
        }
    }

    /// <summary>当前选中的配置文件名（null = 未选择，调用方走默认配置）。</summary>
    public string? GetSelectedFileName()
    {
        lock (_gate)
        {
            return LoadStoreNoLock().SelectedFileName;
        }
    }

    /// <summary>
    /// 导入订阅：下载 → 校验 → 落盘 configs\{host}.yaml → 记录。同 URL 重复导入执行刷新。
    /// </summary>
    public async Task<SubscriptionInfo> AddAsync(
        Uri remoteUrl,
        string? userAgent = null,
        CancellationToken cancellationToken = default)
    {
        if (remoteUrl.Scheme != "http" && remoteUrl.Scheme != "https")
        {
            throw new SubscriptionException("订阅地址必须是 http/https 链接");
        }

        byte[] data = await DownloadRemoteConfigAsync(remoteUrl, userAgent, cancellationToken).ConfigureAwait(false);
        ValidateClashConfig(data);

        string fileName = InferRemoteConfigFileName(remoteUrl);
        string targetPath = Path.Combine(_configsDirectory, fileName);
        bool changed = WriteConfigData(data, targetPath);
        if (changed)
        {
            ConfigWritten?.Invoke(targetPath);   // W2：自有写入登记（落盘后签名快照）
        }

        lock (_gate)
        {
            SubscriptionStore store = LoadStoreNoLock();
            var existing = store.Subscriptions.FirstOrDefault(item => item.FileName == fileName);
            SubscriptionInfo updated = existing is null
                ? new SubscriptionInfo(remoteUrl.ToString(), fileName, DateTimeOffset.UtcNow, DateTimeOffset.UtcNow)
                : existing with
                {
                    Url = remoteUrl.ToString(),
                    LastSuccessAt = DateTimeOffset.UtcNow,
                };
            _ = updated;

            var subscriptions = new List<SubscriptionInfo>();
            foreach (SubscriptionInfo item in store.Subscriptions)
            {
                subscriptions.Add(item.FileName == fileName ? updated : item);
            }

            if (existing is null)
            {
                subscriptions.Add(updated);
            }

            SaveStoreNoLock(new SubscriptionStore(subscriptions, store.SelectedFileName));
            return updated;
        }
    }

    /// <summary>原子更新单订阅的自动更新时刻状态（IL3QH9，稿 I4：同 _gate 锁读改写整表落盘，
    /// 并发写不丢字段）；记录不存在时不动存储（Remove 同型 fail-safe）。</summary>
    public void UpdateAutoUpdateState(string fileName, DateTimeOffset? lastAttemptAt, DateTimeOffset? nextDueAt)
    {
        lock (_gate)
        {
            SubscriptionStore store = LoadStoreNoLock();
            if (!store.Subscriptions.Any(item => item.FileName == fileName))
            {
                return;
            }

            var subscriptions = store.Subscriptions
                .Select(item => item.FileName == fileName
                    ? item with { LastAutoUpdateAttemptAt = lastAttemptAt, NextAutoUpdateDueAt = nextDueAt }
                    : item)
                .ToList();
            SaveStoreNoLock(new SubscriptionStore(subscriptions, store.SelectedFileName));
        }
    }

    /// <summary>设置单订阅的自动更新策略（IL3QH9 D1/D4：导入 UI 与右键开关的落盘入口）。
    /// 只动开关与间隔（钳制 ≥1），不触碰到期时刻——到期由 UpdateAutoUpdateState 专管；
    /// 启用且无到期时刻时 IsDue 视为立即到期（Mac nil→due 同型）。</summary>
    public void SetAutoUpdatePolicy(string fileName, bool enabled, int intervalHours)
    {
        lock (_gate)
        {
            SubscriptionStore store = LoadStoreNoLock();
            if (!store.Subscriptions.Any(item => item.FileName == fileName))
            {
                return;
            }

            var subscriptions = store.Subscriptions
                .Select(item => item.FileName == fileName
                    ? item with
                    {
                        AutoUpdateEnabled = enabled,
                        AutoUpdateIntervalHours = SubscriptionAutoUpdatePolicy.ClampIntervalHours(intervalHours),
                    }
                    : item)
                .ToList();
            SaveStoreNoLock(new SubscriptionStore(subscriptions, store.SelectedFileName));
        }
    }

    /// <summary>移除订阅：删配置文件与记录；若是当前选中则一并清除选择。</summary>
    public void Remove(string fileName)
    {
        lock (_gate)
        {
            SubscriptionStore store = LoadStoreNoLock();
            SubscriptionInfo? target = store.Subscriptions.FirstOrDefault(item => item.FileName == fileName);
            if (target is null)
            {
                return;
            }

            try
            {
                File.Delete(Path.Combine(_configsDirectory, fileName));
            }
            catch (IOException)
            {
                // 文件缺失/占用不阻断记录清理
            }

            var remaining = store.Subscriptions.Where(item => item.FileName != fileName).ToList();
            string? selected = store.SelectedFileName == fileName ? null : store.SelectedFileName;
            SaveStoreNoLock(new SubscriptionStore(remaining, selected));
        }
    }

    /// <summary>选择配置（供内核下次启动/切换使用）；文件须存在于 configs 目录。</summary>
    public void Select(string fileName)
    {
        lock (_gate)
        {
            if (!File.Exists(Path.Combine(_configsDirectory, fileName)))
            {
                throw new SubscriptionException($"配置文件不存在：{fileName}");
            }

            SubscriptionStore store = LoadStoreNoLock();
            SaveStoreNoLock(new SubscriptionStore(store.Subscriptions, fileName));
        }
    }

    /// <summary>选中配置的完整路径（未选择时 null）。</summary>
    public string? GetSelectedConfigPath()
    {
        string? fileName = GetSelectedFileName();
        if (fileName is null)
        {
            return null;
        }

        string path = Path.Combine(_configsDirectory, fileName);
        return File.Exists(path) ? path : null;
    }

    /// <summary>configs 目录下的配置文件清单（*.yaml / *.yml，按文件名排序）。</summary>
    public IReadOnlyList<string> ListConfigFiles()
    {
        if (!Directory.Exists(_configsDirectory))
        {
            return Array.Empty<string>();
        }

        return Directory.EnumerateFiles(_configsDirectory)
            .Where(path =>
            {
                string ext = Path.GetExtension(path).ToLowerInvariant();
                return ext is ".yaml" or ".yml";
            })
            .Select(Path.GetFileName)
            .OrderBy(name => name, StringComparer.OrdinalIgnoreCase)
            .ToList()!;

    }

    /// <summary>订阅文件名取 host（源：inferredRemoteConfigFileName；「:」替换为「-」防撞名）。</summary>
    internal static string InferRemoteConfigFileName(Uri remoteUrl)
    {
        string host = remoteUrl.Host.Trim();
        // .NET 的 IPv6 host 带方括号（Swift 不带），统一剥掉后再替换冒号
        if (host.StartsWith('[') && host.EndsWith(']'))
        {
            host = host[1..^1];
        }

        if (host.Length == 0)
        {
            return "remote-config.yaml";
        }

        return $"{host.Replace(':', '-')}.yaml";
    }

    /// <summary>
    /// 下载订阅（源：downloadRemoteConfigData）：UA 可注入；Content-Length 预检 + 流式计数双保险。
    /// </summary>
    private async Task<byte[]> DownloadRemoteConfigAsync(
        Uri remoteUrl, string? userAgent, CancellationToken cancellationToken)
    {
        HttpMessageHandler handler = ResolveDownloadHandler();
        using var client = new HttpClient(handler, disposeHandler: handler != _handler) { Timeout = DownloadTimeout };
        if (!string.IsNullOrWhiteSpace(userAgent))
        {
            client.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", userAgent.Trim());
        }

        using HttpResponseMessage response = await client
            .GetAsync(remoteUrl, HttpCompletionOption.ResponseHeadersRead, cancellationToken)
            .ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            throw new SubscriptionException($"订阅服务器返回错误（{(int)response.StatusCode}）");
        }

        if (response.Content.Headers.ContentLength is long declared && declared > MaxRemoteConfigBytes)
        {
            throw new SubscriptionException($"订阅内容超出大小上限（{MaxRemoteConfigBytes} 字节）");
        }

        await using Stream stream = await response.Content.ReadAsStreamAsync(cancellationToken).ConfigureAwait(false);
        using var buffer = new MemoryStream();
        var chunk = new byte[16 * 1024];
        while (true)
        {
            int read = await stream.ReadAsync(chunk, cancellationToken).ConfigureAwait(false);
            if (read == 0)
            {
                break;
            }

            buffer.Write(chunk, 0, read);
            if (buffer.Length > MaxRemoteConfigBytes)
            {
                throw new SubscriptionException($"订阅内容超出大小上限（{MaxRemoteConfigBytes} 字节）");
            }
        }

        return buffer.ToArray();
    }

    /// <summary>
    /// Clash 配置校验（W2 强化，对齐 Mac validateClashConfigData 逐行键判定语义）：
    /// UTF-8 → 剥 BOM/首尾空白 → HTML 前缀拒（&lt; 起始＝错误页/插页，注释里提到 proxies 键不再误判）→
    /// JSON 形态（{ 起始）按对象键判定 → 其余按「key: 行」判定（proxies / proxy-groups / proxy-providers）。
    /// </summary>
    internal static void ValidateClashConfig(byte[] data)
    {
        if (data.Length == 0)
        {
            throw new SubscriptionException("订阅响应为空");
        }

        string text;
        try
        {
            text = Encoding.UTF8.GetString(data);
        }
        catch (ArgumentException)
        {
            throw new SubscriptionException("订阅内容不是有效的 UTF-8 文本");
        }

        string content = text.TrimStart('\uFEFF').Trim();
        if (content.StartsWith('<'))
        {
            throw new SubscriptionException(
                "订阅内容是 HTML 页面而非 Clash 配置（网络劫持或错误页，缺少 proxies/proxy-groups/proxy-providers 任一键）。内容预览："
                + Preview(content));
        }

        string[] keys = { "proxies", "proxy-groups", "proxy-providers" };
        if (content.StartsWith('{'))
        {
            // JSON 形态：解析成功按对象键判定；解析失败（YAML flow mapping 无引号键）按行判定兜底
            JsonObject? item;
            try
            {
                item = JsonNode.Parse(content) as JsonObject;
            }
            catch (JsonException)
            {
                item = null;
            }

            if (item is not null)
            {
                if (keys.Any(item.ContainsKey))
                {
                    return;
                }

                throw new SubscriptionException(
                    "订阅内容是 JSON 但不含 proxies/proxy-groups/proxy-providers 任一键");
            }
        }

        bool flowMapping = content.StartsWith('{') && content.EndsWith('}');
        string body = flowMapping ? content[1..^1] : content;
        char[] separators = flowMapping ? new[] { '\n', '\r', ',' } : new[] { '\n', '\r' };
        bool hasKey = body.Split(separators)
            .Any(line =>
            {
                int colon = line.IndexOf(':');
                if (colon <= 0)
                {
                    return false;
                }

                string key = line[..colon].Trim();
                return keys.Any(candidate =>
                    key == candidate || key == $"\"{candidate}\"" || key == $"'{candidate}'");
            });
        if (!hasKey)
        {
            throw new SubscriptionException(
                $"订阅内容不是有效的 Clash 配置（缺少 proxies 键）。内容预览：{Preview(text)}");
        }
    }

    private static string Preview(string text) => text.Length > 200 ? text[..200] : text;

    /// <summary>原子写并做同内容跳过（源：writeConfigData；返回是否实际写入）。</summary>
    internal bool WriteConfigData(byte[] data, string targetPath)
    {
        try
        {
            if (File.Exists(targetPath) && File.ReadAllBytes(targetPath).AsSpan().SequenceEqual(data))
            {
                return false;
            }
        }
        catch (IOException)
        {
            // 读取失败按需要写入处理
        }

        Directory.CreateDirectory(Path.GetDirectoryName(targetPath)!);
        string temporaryPath = targetPath + ".tmp";
        File.WriteAllBytes(temporaryPath, data);
        File.Move(temporaryPath, targetPath, overwrite: true);
        return true;
    }

    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder/命名策略等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private SubscriptionStore LoadStoreNoLock()
    {
        try
        {
            if (!File.Exists(_storeFilePath))
            {
                return SubscriptionStore.Empty;
            }

            SubscriptionStore? store = JsonSerializer.Deserialize<SubscriptionStore>(
                File.ReadAllText(_storeFilePath), SubscriptionStoreJson.Options);
            return store ?? SubscriptionStore.Empty;
        }
        catch (JsonException)
        {
            return SubscriptionStore.Empty;
        }
        catch (IOException)
        {
            return SubscriptionStore.Empty;
        }
    }

    [UnconditionalSuppressMessage("Trimming", "IL2026:RequiresUnreferencedCode",
        Justification = "JsonSerializerOptions 已配 ClashBarJsonContext source-gen resolver（批1 架构，JIT/AOT 同路径，未登记类型 JIT 即抛）；Encoder/命名策略等行为仅存在于 options，context 重载无法等价表达")]
    [UnconditionalSuppressMessage("Aot", "IL3050:RequiresDynamicCode",
        Justification = "同上：resolver 为 source-gen，无运行时代码生成")]
    private void SaveStoreNoLock(SubscriptionStore store)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(_storeFilePath)!);
        File.WriteAllText(
            _storeFilePath,
            JsonSerializer.Serialize(store, SubscriptionStoreJson.Options));
    }
}
