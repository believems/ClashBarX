using YamlDotNet.Core;
using YamlDotNet.RepresentationModel;

namespace ClashBarX.Core.Tun;

/// <summary>
/// TUN 策略对齐（冷启动安全护栏）：mihomo 的 tun.enable 只跟随 App 的 TUN 开关
/// （运行态由启动恢复链 PATCH）。订阅/模板配置自带 tun.enable: true 时，内核冷启动即
/// 抢全局路由，而此时节点尚未就绪（provider 拉取失败即流量黑洞）会把用户断网——
/// 组装链在启动前强制置 false，App 管理的开关语义不被订阅内容绕过。
/// YAML 对象模型与 CorpProxyInjector 同口径（YamlDotNet 通用图，锚点/别名/合并键保留，
/// assignAnchors: false）。
/// </summary>
public static class TunPolicyNormalizer
{
    private const string TunKey = "tun";
    private const string EnableKey = "enable";

    /// <summary>TUN 对齐失败原因（解析失败必须阻断而非降级——降级沿用原配置即 TUN 生效）。</summary>
    public sealed class TunPolicyException : Exception
    {
        public TunPolicyException(string message) : base(message)
        {
        }
    }

    /// <summary>
    /// tun.enable 为 true 时返回置 false 后的新配置文本；无 tun 节或 enable 非 true 返回 null
    /// （沿用原配置，零开销直通）。配置不是合法 YAML mapping 时抛 <see cref="TunPolicyException"/>
    /// （安全关键：调用方阻断启动，见 ResolveCoreLaunchConfig 的失败语义）。
    /// </summary>
    public static string? DisableTun(string configYaml)
    {
        YamlMappingNode root = LoadRootOrThrow(configYaml);
        if (!root.Children.TryGetValue(Scalar(TunKey), out YamlNode? node)
            || node is not YamlMappingNode tun)
        {
            return null;
        }

        if (!tun.Children.TryGetValue(Scalar(EnableKey), out YamlNode? enable)
            || enable is not YamlScalarNode scalar
            || !string.Equals(scalar.Value, "true", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        tun.Children[Scalar(EnableKey)] = Scalar("false");
        return Serialize(root);
    }

    private static YamlMappingNode LoadRootOrThrow(string configYaml)
    {
        if (string.IsNullOrWhiteSpace(configYaml))
        {
            throw new TunPolicyException("Configuration is empty");
        }

        try
        {
            var stream = new YamlStream();
            using var reader = new StringReader(configYaml);
            stream.Load(reader);
            return stream.Documents.Count == 1 && stream.Documents[0].RootNode is YamlMappingNode root
                ? root
                : throw new TunPolicyException("Configuration is not a valid YAML mapping");
        }
        catch (YamlException error)
        {
            throw new TunPolicyException(error.Message);
        }
    }

    private static string Serialize(YamlMappingNode root)
    {
        var stream = new YamlStream(new YamlDocument(root));
        using var writer = new StringWriter();
        // assignAnchors 必须 false：同 CorpProxyInjector——true 会编造数字锚产出不可回读的 YAML
        stream.Save(writer, assignAnchors: false);
        return writer.ToString();
    }

    private static YamlScalarNode Scalar(string value) => new(value);
}
