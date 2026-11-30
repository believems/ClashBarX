using ClashBarX.Core.CorpProxy;
using ClashBarX.Core.Tun;
using YamlDotNet.RepresentationModel;

namespace ClashBarX.Core.Tests.Tun;

/// <summary>
/// TUN 策略对齐规格（真机断网根因修复）：订阅自带 tun.enable: true 必须置 false；
/// 无 tun 节 / 已禁用返回 null 零开销直通；非法 YAML 抛错阻断（降级等于 TUN 生效）；
/// 锚点/合并键保留；与前置代理注入产物可叠加（组装链 corp → tun 顺序）。
/// </summary>
public class TunPolicyNormalizerTests
{
    private static YamlMappingNode Parse(string yaml)
    {
        var stream = new YamlStream();
        stream.Load(new StringReader(yaml));
        return (YamlMappingNode)stream.Documents[0].RootNode;
    }

    private static string TunEnable(string yaml)
    {
        YamlMappingNode root = Parse(yaml);
        var tun = (YamlMappingNode)root.Children[new YamlScalarNode("tun")];
        return ((YamlScalarNode)tun.Children[new YamlScalarNode("enable")]).Value!;
    }

    [Fact]
    public void 订阅自带tun_true时置false()
    {
        const string yaml = """
            mixed-port: 7890
            tun:
              enable: true
              stack: mixed
              auto-route: true
            proxies:
              - { name: demo, type: ss, server: 1.2.3.4, port: 8388 }
            """;

        string aligned = TunPolicyNormalizer.DisableTun(yaml)!;

        Assert.Equal("false", TunEnable(aligned));
        YamlMappingNode root = Parse(aligned);
        Assert.Equal("7890", ((YamlScalarNode)root.Children[new YamlScalarNode("mixed-port")]).Value!);
        var tun = (YamlMappingNode)root.Children[new YamlScalarNode("tun")];
        Assert.Equal("mixed", ((YamlScalarNode)tun.Children[new YamlScalarNode("stack")]).Value!);
        Assert.Equal("true", ((YamlScalarNode)tun.Children[new YamlScalarNode("auto-route")]).Value!);
    }

    [Fact]
    public void 流式tun写法与enable大写形态同样处理()
    {
        const string yaml = "tun: { enable: True, stack: system }\nmode: rule\n";

        string aligned = TunPolicyNormalizer.DisableTun(yaml)!;

        Assert.Equal("false", TunEnable(aligned));
        Assert.Contains("stack: system", aligned);
    }

    [Fact]
    public void 无tun节返回null直通()
    {
        const string yaml = "mixed-port: 7890\nproxies: []\n";

        Assert.Null(TunPolicyNormalizer.DisableTun(yaml));
    }

    [Fact]
    public void enable已为false返回null零开销()
    {
        const string yaml = """
            tun:
              enable: false
              stack: mixed
            """;

        Assert.Null(TunPolicyNormalizer.DisableTun(yaml));
    }

    [Fact]
    public void tun节非映射或enable非true不处理()
    {
        Assert.Null(TunPolicyNormalizer.DisableTun("tun: enable\n"));
        Assert.Null(TunPolicyNormalizer.DisableTun("tun:\n  enable: ready\n"));
    }

    [Fact]
    public void 非法yaml抛错供组装链阻断()
    {
        Assert.Throws<TunPolicyNormalizer.TunPolicyException>(() => TunPolicyNormalizer.DisableTun("proxies: ["));
        Assert.Throws<TunPolicyNormalizer.TunPolicyException>(() => TunPolicyNormalizer.DisableTun(""));
        Assert.Throws<TunPolicyNormalizer.TunPolicyException>(() =>
            TunPolicyNormalizer.DisableTun("- a\n- b\n"));
    }

    [Fact]
    public void 锚点与合并键保留()
    {
        const string yaml = """
            anchors: &tun_base
              stack: mixed
            tun:
              <<: *tun_base
              enable: true
            """;

        string aligned = TunPolicyNormalizer.DisableTun(yaml)!;

        Assert.Equal("false", TunEnable(aligned));
        Assert.Contains("&tun_base", aligned);
        Assert.Contains("<<: *tun_base", aligned);
    }

    [Fact]
    public void 与前置代理注入产物叠加保持注入结果()
    {
        const string yaml = """
            tun:
              enable: true
              stack: mixed
            proxies:
              - { name: hk-01, type: ss, server: 1.2.3.4, port: 8388 }
            """;
        var settings = new CorpProxySettings(true, "proxy.corp.local", 8080, "", "");

        string injected = CorpProxyInjector.Inject(yaml, settings)!;
        string aligned = TunPolicyNormalizer.DisableTun(injected)!;

        Assert.Equal("false", TunEnable(aligned));
        YamlMappingNode root = Parse(aligned);
        var proxies = (YamlSequenceNode)root.Children[new YamlScalarNode("proxies")];
        Assert.Equal(2, proxies.Children.Count);
        Assert.Equal(
            CorpProxyInjector.ProxyName,
            ((YamlScalarNode)((YamlMappingNode)proxies.Children[0]).Children[new YamlScalarNode("dialer-proxy")]).Value!);
        Assert.Equal(
            "proxy.corp.local",
            ((YamlScalarNode)((YamlMappingNode)proxies.Children[1]).Children[new YamlScalarNode("server")]).Value!);
    }
}
