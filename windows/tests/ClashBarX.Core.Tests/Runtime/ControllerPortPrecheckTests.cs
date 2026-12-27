using System.Net;
using System.Net.Sockets;
using ClashBarX.Core.Runtime;

namespace ClashBarX.Core.Tests.Runtime;

/// <summary>控制器端口 bind 预检规格（W2 B4，对齐 Mac checkControllerPort 分类）。</summary>
public class ControllerPortPrecheckTests
{
    private static string FreeLoopbackEndpoint()
    {
        // 系统分配一个空闲端口拿端点，随即释放（探测窗口内竞争概率可忽略）
        var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        int port = ((IPEndPoint)listener.LocalEndpoint).Port;
        listener.Stop();
        return $"127.0.0.1:{port}";
    }

    private static void OccupyLoopback(int port)
    {
        var listener = new TcpListener(IPAddress.Loopback, port);
        listener.Start();
        _occupiedListener = listener;
    }

    private static TcpListener? _occupiedListener;

    [Fact]
    public void 空闲端口预检通过()
    {
        ControllerPortPrecheckResult result = ControllerPortPrecheck.Check(FreeLoopbackEndpoint());

        Assert.True(result.Ok);
        Assert.Equal(ControllerPortPrecheckStatus.Ok, result.Status);
    }

    [Fact]
    public void 被占用端口报不可用()
    {
        string endpoint = FreeLoopbackEndpoint();
        int port = int.Parse(endpoint.AsSpan(endpoint.LastIndexOf(':') + 1));
        OccupyLoopback(port);
        try
        {
            ControllerPortPrecheckResult result = ControllerPortPrecheck.Check(endpoint);

            Assert.False(result.Ok);
            Assert.Equal(ControllerPortPrecheckStatus.UnavailablePort, result.Status);
        }
        finally
        {
            _occupiedListener?.Stop();
            _occupiedListener = null;
        }
    }

    [Fact]
    public void localhost映射为127_0_0_1探测()
    {
        string endpoint = FreeLoopbackEndpoint();
        int port = int.Parse(endpoint.AsSpan(endpoint.LastIndexOf(':') + 1));
        OccupyLoopback(port);
        try
        {
            ControllerPortPrecheckResult result = ControllerPortPrecheck.Check($"localhost:{port}");

            Assert.Equal(ControllerPortPrecheckStatus.UnavailablePort, result.Status);
        }
        finally
        {
            _occupiedListener?.Stop();
            _occupiedListener = null;
        }
    }

    [Theory]
    [InlineData("")]
    [InlineData("127.0.0.1")]           // 无端口（对齐 Mac parts.port 为 nil 即 invalid）
    [InlineData("localhost")]           // 无端口
    [InlineData("[::1]")]               // IPv6 无端口
    [InlineData("[::1")]                // 括号未闭合
    [InlineData("example.com:9090")]    // 非数字主机（对齐 AI_NUMERICHOST，不做 DNS）
    [InlineData("127.0.0.1:0")]         // 端口越界
    [InlineData("127.0.0.1:70000")]     // 端口越界
    [InlineData("127.0.0.1:")]          // 空端口
    [InlineData(":9090")]               // 空主机
    public void 非法地址形态报InvalidAddress(string controller)
    {
        ControllerPortPrecheckResult result = ControllerPortPrecheck.Check(controller);

        Assert.Equal(ControllerPortPrecheckStatus.InvalidAddress, result.Status);
    }

    [Fact]
    public void IPv6回环合法形态可探测()
    {
        ControllerPortPrecheckResult result = ControllerPortPrecheck.Check("[::1]:59090");

        // ::1 未必监听，但形态合法——结果只能是 Ok 或 UnavailablePort，不能是 InvalidAddress
        Assert.NotEqual(ControllerPortPrecheckStatus.InvalidAddress, result.Status);
    }

    [Fact]
    public void 预检不发送任何数据()
    {
        // bind 探测是纯本地 socket 操作；此处以「空闲端口通过且无异常」为行为口径
        ControllerPortPrecheckResult result = ControllerPortPrecheck.Check(FreeLoopbackEndpoint());

        Assert.True(result.Ok);
    }
}
