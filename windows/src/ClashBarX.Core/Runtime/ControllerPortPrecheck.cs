using System.Net;
using System.Net.Sockets;

namespace ClashBarX.Core.Runtime;

/// <summary>控制器端口预检结果分类（W2 B4，对齐 Mac LocalControllerError）。</summary>
public enum ControllerPortPrecheckStatus
{
    Ok,
    InvalidAddress,
    UnavailablePort,
}

/// <summary>控制器端口预检结果：分类＋细节（Detail 面向日志/toast，不含任何凭据）。</summary>
public sealed record ControllerPortPrecheckResult(ControllerPortPrecheckStatus Status, string? Detail = null)
{
    public bool Ok => Status == ControllerPortPrecheckStatus.Ok;

    public static ControllerPortPrecheckResult Success() => new(ControllerPortPrecheckStatus.Ok, null);
}

/// <summary>
/// 控制器端口 bind 预检（W2，对齐 Mac CoreService.checkControllerPort）：
/// 解析 host:port（仅数字地址、localhost→127.0.0.1、显式端口 1..65535，无端口即非法——
/// 对齐 Mac parts.port 为 nil 即 invalidAddress）后试绑定；占用/拒绝分类上报。
/// 全程仅本地 bind 探测，不向控制器发送任何凭据。
/// Windows 语义适配（对齐 Mac SO_REUSEADDR 的「试绑不受 TIME_WAIT 干扰」意图）：
/// Windows 上 SO_REUSEADDR 允许绑过既有监听、会使占用探测失效，改设 SO_EXCLUSIVEADDRUSE
/// 保证占用判定忠实。
/// </summary>
public static class ControllerPortPrecheck
{
    public static ControllerPortPrecheckResult Check(string controller)
    {
        if (!TrySplitController(controller, out string host, out int port))
        {
            return new(ControllerPortPrecheckStatus.InvalidAddress, $"控制器地址无法解析：{controller}");
        }

        if (host.Equals("localhost", StringComparison.OrdinalIgnoreCase))
        {
            host = "127.0.0.1";
        }

        // 仅数字地址（对齐 AI_NUMERICHOST：预检不做 DNS，主机名形态按非法处理）
        if (!IPAddress.TryParse(host, out IPAddress? address))
        {
            return new(ControllerPortPrecheckStatus.InvalidAddress, $"控制器地址非数字主机形态：{host}");
        }

        try
        {
            using var socket = new Socket(address.AddressFamily, SocketType.Stream, ProtocolType.Tcp);
            if (OperatingSystem.IsWindows())
            {
                socket.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ExclusiveAddressUse, true);
            }

            socket.Bind(new IPEndPoint(address, port));
            return ControllerPortPrecheckResult.Success();
        }
        catch (SocketException error)
        {
            return new(ControllerPortPrecheckStatus.UnavailablePort, $"控制器端口不可绑定（{error.SocketErrorCode}）：{host}:{port}");
        }
    }

    /// <summary>host:port 拆分（显式端口必须有；IPv6 走 [host]:port 形态）。</summary>
    private static bool TrySplitController(string controller, out string host, out int port)
    {
        host = string.Empty;
        port = 0;
        if (string.IsNullOrWhiteSpace(controller))
        {
            return false;
        }

        if (controller.StartsWith('['))
        {
            int close = controller.IndexOf(']');
            if (close < 0 || close + 2 > controller.Length || controller[close + 1] != ':')
            {
                return false;
            }

            host = controller[1..close];
            return int.TryParse(controller[(close + 2)..], out port) && port is >= 1 and <= 65535 && host.Length > 0;
        }

        int colon = controller.LastIndexOf(':');
        if (colon <= 0 || colon == controller.Length - 1)
        {
            return false;
        }

        host = controller[..colon];
        return int.TryParse(controller[(colon + 1)..], out port) && port is >= 1 and <= 65535;
    }
}
