using System.Collections.Concurrent;
using System.IO;
using System.Net.Http;
using System.Net.Sockets;
using System.Security.Authentication;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using ClashBarX.Avalonia.Persistence;
using ClashBarX.Core.SystemProxy;
using Org.BouncyCastle.Security;
using Org.BouncyCastle.Tls;
using Org.BouncyCastle.Tls.Crypto.Impl.BC;

namespace ClashBarX.Avalonia.Services;

/// <summary>
/// 分组图标下载（源：ProxyGroupIconCache.swift 语义）：磁盘缓存 icons/sha256(url)、
/// 同 URL 在飞去重、命中刷新 mtime、超量按 mtime 淘汰。下载先走系统 HttpClient；
/// Win10 schannel 无 TLS 1.3 客户端，遇 TLS/握手类失败回退 BouncyCastle managed
/// TLS 1.3 直连，再失败且系统代理开启时走 CONNECT 隧道。BC 路径真做证书链+域名校验。
/// 返回原始字节（≤2MB、图像魔数校验），解码由调用方在 UI 线程完成。
/// </summary>
public static class ProxyGroupIconFetcher
{
    private const int MaxImageBytes = 2 * 1024 * 1024;
    private const int MaxCacheEntries = 128;
    private const long MaxCacheBytes = 20 * 1024 * 1024;
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(10);

    private static readonly HttpClient SystemHttp = new() { Timeout = Timeout };
    private static readonly ConcurrentDictionary<string, Lazy<Task<byte[]?>>> InFlight = new();
    private static readonly object DiskLock = new();

    /// <summary>取图标字节（缓存命中或下载；任何失败返回 null，不抛异常）。</summary>
    public static async Task<byte[]?> FetchAsync(string url)
    {
        Lazy<Task<byte[]?>> lazy = InFlight.GetOrAdd(
            url, static u => new Lazy<Task<byte[]?>>(() => FetchCoreAsync(u)));
        try
        {
            return await lazy.Value.ConfigureAwait(false);
        }
        finally
        {
            InFlight.TryRemove(url, out _);
        }
    }

    private static async Task<byte[]?> FetchCoreAsync(string url)
    {
        if (!Uri.TryCreate(url, UriKind.Absolute, out Uri? uri)
            || (uri.Scheme != Uri.UriSchemeHttps && uri.Scheme != Uri.UriSchemeHttp))
        {
            return null;
        }

        string cacheFile = CacheFilePath(url);
        byte[]? cached = TryReadCache(cacheFile);
        if (cached is not null)
        {
            return cached;
        }

        byte[]? data = await DownloadAsync(uri).ConfigureAwait(false);
        if (data is null)
        {
            return null;
        }

        Persist(cacheFile, data);
        return data;
    }

    // ---- 下载策略：系统 HttpClient → BC TLS1.3 直连 → BC TLS1.3 CONNECT 隧道 ----

    private static async Task<byte[]?> DownloadAsync(Uri uri)
    {
        try
        {
            return await DownloadViaSystemHttpAsync(uri).ConfigureAwait(false);
        }
        catch (Exception error) when (uri.Scheme == Uri.UriSchemeHttps && IsTlsHandshakeFailure(error))
        {
            // schannel 握手失败（典型：TLS1.3-only 站点 SEC_E_UNSUPPORTED_FUNCTION）→ BC 回退
        }
        catch
        {
            return null;
        }

        try
        {
            return await DownloadViaBcTlsAsync(uri, proxy: null).ConfigureAwait(false);
        }
        catch (IconCertificateException)
        {
            // 证书校验失败：放弃该 URL（隧道不改变证书，重试无意义）
            return null;
        }
        catch
        {
            // 直连失败（如链路被重置）：系统代理开启时走 CONNECT 隧道重试
        }

        (string Host, int Port)? proxy = ReadSystemHttpProxy();
        if (proxy is null)
        {
            return null;
        }

        try
        {
            return await DownloadViaBcTlsAsync(uri, proxy).ConfigureAwait(false);
        }
        catch
        {
            return null;
        }
    }

    /// <summary>TLS/握手类失败判定：异常链含 AuthenticationException 或传输层 IOException。</summary>
    private static bool IsTlsHandshakeFailure(Exception error)
    {
        for (Exception? e = error; e is not null; e = e.InnerException)
        {
            if (e is AuthenticationException or IOException)
            {
                return true;
            }
        }

        return false;
    }

    private static async Task<byte[]?> DownloadViaSystemHttpAsync(Uri uri)
    {
        using var cts = new CancellationTokenSource(Timeout);
        using HttpResponseMessage response = await SystemHttp
            .GetAsync(uri, HttpCompletionOption.ResponseHeadersRead, cts.Token).ConfigureAwait(false);
        int status = (int)response.StatusCode;
        if (status < 200 || status > 299)
        {
            return null;
        }

        if (response.Content.Headers.ContentLength > MaxImageBytes)
        {
            return null;
        }

        using Stream stream = await response.Content.ReadAsStreamAsync(cts.Token).ConfigureAwait(false);
        byte[] data = await ReadCappedAsync(stream, MaxImageBytes, cts.Token).ConfigureAwait(false);
        return IsImage(data) ? data : null;
    }

    private static async Task<byte[]?> DownloadViaBcTlsAsync(Uri uri, (string Host, int Port)? proxy)
    {
        using var socket = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
        socket.ReceiveTimeout = (int)Timeout.TotalMilliseconds;
        socket.SendTimeout = (int)Timeout.TotalMilliseconds;
        using var cts = new CancellationTokenSource(Timeout);
        await socket.ConnectAsync(proxy?.Host ?? uri.Host, proxy?.Port ?? uri.Port, cts.Token).ConfigureAwait(false);
        using var network = new NetworkStream(socket, ownsSocket: true);
        if (proxy is not null)
        {
            await ConnectTunnelAsync(network, uri.Host, uri.Port, cts.Token).ConfigureAwait(false);
        }

        var client = new IconTlsClient(uri.Host);
        var protocol = new TlsClientProtocol(network);
        try
        {
            protocol.Connect(client);
        }
        catch
        {
            if (client.Authentication.CertificateRejected)
            {
                throw new IconCertificateException();
            }

            throw;
        }

        return await ReadImageResponseAsync(protocol.Stream, uri, cts.Token).ConfigureAwait(false);
    }

    private static async Task ConnectTunnelAsync(Stream stream, string host, int port, CancellationToken ct)
    {
        byte[] request = Encoding.ASCII.GetBytes(
            $"CONNECT {host}:{port} HTTP/1.1\r\nHost: {host}:{port}\r\n\r\n");
        await stream.WriteAsync(request, ct).ConfigureAwait(false);
        await stream.FlushAsync(ct).ConfigureAwait(false);

        using var head = new MemoryStream();
        byte[] one = new byte[1];
        while (head.Length < 16 * 1024)
        {
            int read = await stream.ReadAsync(one, ct).ConfigureAwait(false);
            if (read <= 0)
            {
                break;
            }

            head.WriteByte(one[0]);
            byte[] buffer = head.GetBuffer();
            int length = (int)head.Length;
            if (length >= 4
                && buffer[length - 4] == '\r' && buffer[length - 3] == '\n'
                && buffer[length - 2] == '\r' && buffer[length - 1] == '\n')
            {
                break;
            }
        }

        string response = Encoding.ASCII.GetString(head.GetBuffer(), 0, (int)head.Length);
        string[] parts = response.Split("\r\n")[0].Split(' ');
        if (parts.Length < 2 || !int.TryParse(parts[1], out int status) || status < 200 || status > 299)
        {
            throw new IOException($"CONNECT tunnel rejected: {response.Split("\r\n")[0]}");
        }
    }

    /// <summary>BC 隧道上的 HTTP/1.1 GET（Connection: close 读到 EOF；兼容 chunked）。</summary>
    private static async Task<byte[]?> ReadImageResponseAsync(Stream stream, Uri uri, CancellationToken ct)
    {
        byte[] request = Encoding.ASCII.GetBytes(
            $"GET {uri.PathAndQuery} HTTP/1.1\r\nHost: {uri.Host}\r\nConnection: close\r\n\r\n");
        await stream.WriteAsync(request, ct).ConfigureAwait(false);
        await stream.FlushAsync(ct).ConfigureAwait(false);

        using var raw = new MemoryStream();
        byte[] chunk = new byte[16 * 1024];
        int read;
        while ((read = await stream.ReadAsync(chunk, ct).ConfigureAwait(false)) > 0)
        {
            raw.Write(chunk, 0, read);
            if (raw.Length > MaxImageBytes + 64 * 1024)
            {
                return null;
            }
        }

        byte[] bytes = raw.ToArray();
        int headerEnd = IndexOfHeaderEnd(bytes);
        if (headerEnd < 0)
        {
            return null;
        }

        string headers = Encoding.ASCII.GetString(bytes, 0, headerEnd);
        string[] statusParts = headers.Split("\r\n")[0].Split(' ');
        if (statusParts.Length < 2 || !int.TryParse(statusParts[1], out int status) || status < 200 || status > 299)
        {
            return null;
        }

        byte[] body = bytes[(headerEnd + 4)..];
        if (headers.Contains("Transfer-Encoding: chunked", StringComparison.OrdinalIgnoreCase))
        {
            body = Dechunk(body);
        }

        return body.Length <= MaxImageBytes && IsImage(body) ? body : null;
    }

    private static async Task<byte[]> ReadCappedAsync(Stream stream, int cap, CancellationToken ct)
    {
        using var buffer = new MemoryStream();
        byte[] chunk = new byte[16 * 1024];
        int read;
        while ((read = await stream.ReadAsync(chunk, ct).ConfigureAwait(false)) > 0)
        {
            buffer.Write(chunk, 0, read);
            if (buffer.Length > cap)
            {
                return Array.Empty<byte>();
            }
        }

        return buffer.ToArray();
    }

    private static int IndexOfHeaderEnd(byte[] data)
    {
        for (int i = 0; i + 3 < data.Length; i++)
        {
            if (data[i] == '\r' && data[i + 1] == '\n' && data[i + 2] == '\r' && data[i + 3] == '\n')
            {
                return i;
            }
        }

        return -1;
    }

    private static byte[] Dechunk(byte[] data)
    {
        using var output = new MemoryStream();
        int pos = 0;
        while (pos < data.Length)
        {
            int lineEnd = Array.IndexOf(data, (byte)'\n', pos);
            if (lineEnd < 0)
            {
                break;
            }

            string sizeLine = Encoding.ASCII.GetString(data, pos, lineEnd - pos).Trim();
            int size = Convert.ToInt32(sizeLine.Split(';')[0], 16);
            pos = lineEnd + 1;
            if (size == 0)
            {
                break;
            }

            if (pos + size > data.Length)
            {
                return Array.Empty<byte>();
            }

            output.Write(data, pos, size);
            pos += size + 2;
        }

        return output.ToArray();
    }

    // ---- 系统代理读取（复用 WindowsSystemProxyController 的 WinINET 注册表读值） ----

    private static (string Host, int Port)? ReadSystemHttpProxy()
    {
        try
        {
            SystemProxySnapshot snapshot = new WindowsSystemProxyController(broadcast: false).Read();
            if (!snapshot.Enabled || string.IsNullOrWhiteSpace(snapshot.Server))
            {
                return null;
            }

            return ParseProxyServer(snapshot.Server);
        }
        catch
        {
            return null;
        }
    }

    /// <summary>ProxyServer 兼容纯 host:port 与 http=/https=/socks= 分段写法；CONNECT 只取 HTTP 代理。</summary>
    private static (string Host, int Port)? ParseProxyServer(string server)
    {
        string? plain = null;
        string? http = null;
        string? https = null;
        foreach (string part in server.Split(';', StringSplitOptions.RemoveEmptyEntries))
        {
            string item = part.Trim();
            int eq = item.IndexOf('=');
            if (eq > 0)
            {
                string scheme = item[..eq].Trim().ToLowerInvariant();
                string value = item[(eq + 1)..].Trim();
                if (scheme == "https")
                {
                    https = value;
                }
                else if (scheme == "http")
                {
                    http = value;
                }
            }
            else
            {
                plain = item;
            }
        }

        string? chosen = https ?? http ?? plain;
        if (string.IsNullOrEmpty(chosen))
        {
            return null;
        }

        if (chosen.Contains("://") && Uri.TryCreate(chosen, UriKind.Absolute, out Uri? proxyUri))
        {
            return proxyUri.Port > 0 ? (proxyUri.Host, proxyUri.Port) : null;
        }

        int colon = chosen.LastIndexOf(':');
        if (colon <= 0 || !int.TryParse(chosen[(colon + 1)..], out int port) || port is < 1 or > 65535)
        {
            return null;
        }

        return (chosen[..colon], port);
    }

    // ---- 磁盘缓存（icons/sha256(url)；命中校验魔数与大小、刷新 mtime、超量淘汰） ----

    private static string CacheDirectory => Path.Combine(ClashBarXPaths.AppDataRoot(), "icons");

    private static string CacheFilePath(string url)
    {
        byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes(url));
        return Path.Combine(CacheDirectory, Convert.ToHexString(hash).ToLowerInvariant());
    }

    private static byte[]? TryReadCache(string path)
    {
        lock (DiskLock)
        {
            try
            {
                if (!File.Exists(path))
                {
                    return null;
                }

                byte[] data = File.ReadAllBytes(path);
                if (data.Length > MaxImageBytes || !IsImage(data))
                {
                    File.Delete(path);
                    return null;
                }

                File.SetLastWriteTimeUtc(path, DateTime.UtcNow);
                return data;
            }
            catch (IOException)
            {
                return null;
            }
            catch (UnauthorizedAccessException)
            {
                return null;
            }
        }
    }

    private static void Persist(string path, byte[] data)
    {
        lock (DiskLock)
        {
            try
            {
                Directory.CreateDirectory(CacheDirectory);
                string temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
                File.WriteAllBytes(temp, data);
                File.Move(temp, path, overwrite: true);
                TrimCache();
            }
            catch (IOException)
            {
            }
            catch (UnauthorizedAccessException)
            {
            }
        }
    }

    private static void TrimCache()
    {
        var entries = new List<(string Path, DateTime Modified, long Size)>();
        long totalBytes = 0;
        foreach (string file in Directory.EnumerateFiles(CacheDirectory))
        {
            var info = new FileInfo(file);
            entries.Add((file, info.LastWriteTimeUtc, info.Length));
            totalBytes += info.Length;
        }

        if (entries.Count <= MaxCacheEntries && totalBytes <= MaxCacheBytes)
        {
            return;
        }

        entries.Sort((a, b) => a.Modified.CompareTo(b.Modified));
        int remainingCount = entries.Count;
        foreach ((string path, _, long size) in entries)
        {
            if (remainingCount <= MaxCacheEntries && totalBytes <= MaxCacheBytes)
            {
                break;
            }

            try
            {
                File.Delete(path);
                remainingCount--;
                totalBytes -= size;
            }
            catch (IOException)
            {
            }
            catch (UnauthorizedAccessException)
            {
            }
        }
    }

    /// <summary>图像魔数：PNG / JPEG / GIF / WebP。</summary>
    private static bool IsImage(byte[] data)
    {
        if (data.Length >= 8 && data[0] == 0x89 && data[1] == 0x50 && data[2] == 0x4E && data[3] == 0x47)
        {
            return true;
        }

        if (data.Length >= 3 && data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF)
        {
            return true;
        }

        if (data.Length >= 6 && data[0] == 'G' && data[1] == 'I' && data[2] == 'F' && data[3] == '8'
            && (data[4] == '7' || data[4] == '9') && data[5] == 'a')
        {
            return true;
        }

        return data.Length >= 12
            && data[0] == 'R' && data[1] == 'I' && data[2] == 'F' && data[3] == 'F'
            && data[8] == 'W' && data[9] == 'E' && data[10] == 'B' && data[11] == 'P';
    }

    // ---- BC TLS 1.3 客户端（SNI + 真证书校验） ----

    private sealed class IconCertificateException : Exception
    {
    }

    private sealed class IconTlsClient : DefaultTlsClient
    {
        private readonly string _host;

        public IconTlsClient(string host) : base(new BcTlsCrypto(new SecureRandom()))
        {
            _host = host;
            Authentication = new IconTlsAuthentication(host);
        }

        public IconTlsAuthentication Authentication { get; }

        // 回退链路只为 TLS1.3-only 站点而设：仅提议 1.3，避免降级到 schannel 本可完成的旧版本
        public override ProtocolVersion[] GetProtocolVersions() => new[] { ProtocolVersion.TLSv13 };

        public override int[] GetCipherSuites() => new[]
        {
            CipherSuite.TLS_AES_128_GCM_SHA256,
            CipherSuite.TLS_AES_256_GCM_SHA384,
            CipherSuite.TLS_CHACHA20_POLY1305_SHA256,
        };

        public override int GetHandshakeTimeoutMillis() => (int)Timeout.TotalMilliseconds;

        public override IDictionary<int, byte[]> GetClientExtensions()
        {
            IDictionary<int, byte[]> extensions = base.GetClientExtensions() ?? new Dictionary<int, byte[]>();
            TlsExtensionsUtilities.AddServerNameExtensionClient(extensions, new List<ServerName>
            {
                new ServerName(NameType.host_name, Encoding.ASCII.GetBytes(_host)),
            });
            return extensions;
        }

        public override TlsAuthentication GetAuthentication() => Authentication;
    }

    private sealed class IconTlsAuthentication : TlsAuthentication
    {
        private readonly string _host;

        public IconTlsAuthentication(string host)
        {
            _host = host;
        }

        public bool CertificateRejected { get; private set; }

        public void NotifyServerCertificate(TlsServerCertificate serverCertificate)
        {
            if (!ValidateCertificateChain(serverCertificate.Certificate, _host))
            {
                CertificateRejected = true;
                throw new TlsFatalAlert(AlertDescription.bad_certificate);
            }
        }

        public TlsCredentials? GetClientCredentials(Org.BouncyCastle.Tls.CertificateRequest certificateRequest) => null;
    }

    /// <summary>
    /// SslClientAuthenticationOptions 语义等价：BC 证书链 DER 转 X509Certificate2，
    /// X509Chain 校验（在线吊销、排除根、serverAuth EKU）＋ leaf SAN/CN 域名匹配。
    /// </summary>
    private static bool ValidateCertificateChain(Org.BouncyCastle.Tls.Certificate chain, string host)
    {
        if (chain.Length == 0)
        {
            return false;
        }

        var certificates = new List<X509Certificate2>();
        try
        {
            for (int i = 0; i < chain.Length; i++)
            {
                certificates.Add(new X509Certificate2(chain.GetCertificateAt(i).GetEncoded()));
            }

            using var x509Chain = new X509Chain();
            x509Chain.ChainPolicy.RevocationMode = X509RevocationMode.Online;
            x509Chain.ChainPolicy.RevocationFlag = X509RevocationFlag.ExcludeRoot;
            x509Chain.ChainPolicy.VerificationFlags = X509VerificationFlags.NoFlag;
            x509Chain.ChainPolicy.ApplicationPolicy.Add(new Oid("1.3.6.1.5.5.7.3.1"));
            for (int i = 1; i < certificates.Count; i++)
            {
                x509Chain.ChainPolicy.ExtraStore.Add(certificates[i]);
            }

            return x509Chain.Build(certificates[0]) && HostnameMatches(certificates[0], host);
        }
        catch (CryptographicException)
        {
            return false;
        }
        finally
        {
            foreach (X509Certificate2 certificate in certificates)
            {
                certificate.Dispose();
            }
        }
    }

    private static bool HostnameMatches(X509Certificate2 certificate, string host)
    {
        foreach (X509Extension extension in certificate.Extensions)
        {
            if (extension.Oid?.Value != "2.5.29.17")
            {
                continue;
            }

            var san = extension as X509SubjectAlternativeNameExtension
                ?? new X509SubjectAlternativeNameExtension(extension.RawData);
            bool hasDnsName = false;
            foreach (string dnsName in san.EnumerateDnsNames())
            {
                hasDnsName = true;
                if (DnsNameMatches(dnsName, host))
                {
                    return true;
                }
            }

            // SAN 含 DNS 项时按 RFC 6125 忽略 CN
            if (hasDnsName)
            {
                return false;
            }
        }

        return DnsNameMatches(certificate.GetNameInfo(X509NameType.SimpleName, false), host);
    }

    private static bool DnsNameMatches(string pattern, string host)
    {
        if (string.IsNullOrEmpty(pattern))
        {
            return false;
        }

        pattern = pattern.TrimEnd('.');
        host = host.TrimEnd('.');
        if (pattern.StartsWith("*.", StringComparison.Ordinal))
        {
            string suffix = pattern[1..];
            if (!host.EndsWith(suffix, StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }

            string prefix = host[..^suffix.Length];
            return prefix.Length > 0 && !prefix.Contains('.');
        }

        return string.Equals(pattern, host, StringComparison.OrdinalIgnoreCase);
    }
}