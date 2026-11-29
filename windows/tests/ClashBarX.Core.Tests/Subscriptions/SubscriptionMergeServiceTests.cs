using ClashBarX.Core.Subscriptions;
using YamlDotNet.RepresentationModel;

namespace ClashBarX.Core.Tests.Subscriptions;

/// <summary>
/// 订阅合并管道规格（Issue #3，对齐 macOS SubscriptionMergeServiceTests 11 用例口径）：
/// 覆写优先合并、原位替换保锚序、规则集六处联动、开关与失败语义、锚点与 merge key 存活、
/// 真实 echs-top 模板黄金样例。
/// </summary>
public class SubscriptionMergeServiceTests
{
    /// <summary>echs-top 模板的脱敏精简结构：锚点 + merge key + 占位 provider + 六处联动的宿主节。</summary>
    private const string TemplateYaml = """
        providers: &providers { type: http, interval: 86400, proxy: 直接连接 }
        proxy-providers:
          link1: { <<: *providers, url: '订阅链接1', path: ./providers/link1.yaml }
          link2: { <<: *providers, url: '订阅链接2', path: ./providers/link2.yaml }
        area1: &area1 { use: [link1,link2] }
        download: &download { use: [link2] }
        use: &use { use: [link1] }
        mixed-port: 0
        external-controller: 127.0.0.1:9090
        dns:
          enable: true
          fake-ip-filter:
            - RULE-SET,ads,fake-ip
            - MATCH,fake-ip
          nameserver-policy:
            'rule-set:ai,download': ['rcode://success']
        sniffer:
          skip-domain: ['rule-set:ads,ai,download']
        rule-providers:
          ads: { type: http, behavior: domain, format: mrs, url: 'https://example.com/ads.mrs', path: ./rules/ads.mrs }
        rules:
          - RULE-SET,ads,REJECT
          - MATCH,代理连接
        sub-rules:
          sub-ai: ['MATCH,国外AI']
        """;

    // ---- 解析辅助 ----

    private static YamlMappingNode Parse(string yaml)
    {
        var stream = new YamlStream();
        stream.Load(new StringReader(yaml));
        return (YamlMappingNode)stream.Documents[0].RootNode;
    }

    private static YamlMappingNode Merge(string overrideYaml) =>
        Parse(SubscriptionMergeService.Apply(overrideYaml, TemplateYaml));

    private static YamlNode? Get(YamlNode node, string key) =>
        node is YamlMappingNode mapping && mapping.Children.TryGetValue(new YamlScalarNode(key), out YamlNode? value)
            ? value
            : null;

    private static string? ScalarOf(YamlNode? node) => node is YamlScalarNode scalar ? scalar.Value : null;

    private static YamlMappingNode MappingOf(YamlNode? node) => Assert.IsType<YamlMappingNode>(node);

    private static YamlSequenceNode SequenceOf(YamlNode? node) => Assert.IsType<YamlSequenceNode>(node);

    private static IReadOnlyList<string?> StringList(YamlNode? node) =>
        SequenceOf(node).Children.OfType<YamlScalarNode>().Select(item => item.Value).ToList();

    // ---- 覆写优先合并 ----

    [Fact]
    public void Providers整节接管()
    {
        const string overrideYaml = """
            proxy-providers:
              jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
            """;
        YamlMappingNode document = Merge(overrideYaml);
        YamlMappingNode providers = MappingOf(Get(document, "proxy-providers"));

        // 整节接管：模板占位 provider 全部消失，只剩用户自己的
        Assert.Single(providers.Children);
        YamlMappingNode jfLink = MappingOf(Get(providers, "jf_link"));
        Assert.Equal("https://user.example.com/sub", ScalarOf(Get(jfLink, "url")));
        Assert.Equal("./providers/jf.yaml", ScalarOf(Get(jfLink, "path")));
    }

    [Fact]
    public void 锚点重定义且未覆写节跟随模板()
    {
        const string overrideYaml = """
            area: { use: [jf_link] }
            use: { use: [jf_link] }
            authentication:
              - 'mihomo:secret'
            """;
        YamlMappingNode document = Merge(overrideYaml);

        // 锚点重定义：覆写的顶层键替换模板同名键（area 新增、use 替换），模板未列键原样保留
        Assert.Equal("jf_link", StringList(Get(MappingOf(Get(document, "area")), "use"))[0]);
        Assert.Equal("jf_link", StringList(Get(MappingOf(Get(document, "use")), "use"))[0]);
        Assert.Equal(2, StringList(Get(MappingOf(Get(document, "area1")), "use")).Count);
        Assert.Equal("0", ScalarOf(Get(document, "mixed-port")));
        Assert.Equal("mihomo:secret", StringList(Get(document, "authentication"))[0]);
    }

    /// <summary>原位替换保证锚序：覆写模板前部被引用的锚（download），其后引用不悬空。</summary>
    [Fact]
    public void 原位替换保锚序()
    {
        const string overrideYaml = """
            download: &download { use: [jf_link] }
            proxy-providers:
              jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
            use: { use: [jf_link] }
            """;

        // 拼接产物本身还要带一个对 *download 的引用来证明顺序可用
        string merged = SubscriptionMergeService.Apply(
            overrideYaml, TemplateYaml + "\nreference: *download\n");
        YamlMappingNode document = Parse(merged);
        Assert.Equal("jf_link", StringList(Get(MappingOf(Get(document, "download")), "use"))[0]);
    }

    // ---- 规则集六处联动 ----

    [Fact]
    public void 规则集六处联动全断言()
    {
        const string overrideYaml = """
            inject-rulesets:
              - name: proxy@custom
                behavior: domain
                url: 'https://example.com/custom.mrs'
                rules:
                  - 'SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy'
                sub-rules:
                  sub-custom-proxy:
                    - 'MATCH,代理连接'
                fake-ip: fake-ip
                nameserver-policy:
                  - 'rcode://success'
                skip-domain: true
            """;
        YamlMappingNode document = Merge(overrideYaml);

        // ① rule-providers 加定义
        YamlMappingNode provider = MappingOf(Get(document, "rule-providers") is { } node
            ? MappingOf(Get(MappingOf(node), "proxy@custom"))
            : null);
        Assert.Equal("http", ScalarOf(Get(provider, "type")));
        Assert.Equal("domain", ScalarOf(Get(provider, "behavior")));
        Assert.Equal("mrs", ScalarOf(Get(provider, "format")));
        Assert.Equal("https://example.com/custom.mrs", ScalarOf(Get(provider, "url")));
        Assert.Equal("./rules/proxy@custom.mrs", ScalarOf(Get(provider, "path")));
        Assert.Equal("86400", ScalarOf(Get(provider, "interval")));

        // ② rules 行插在首个 MATCH 之前
        Assert.Equal(
            new[] { "RULE-SET,ads,REJECT", "SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy", "MATCH,代理连接" },
            StringList(Get(document, "rules")));

        // ③ sub-rules 加组
        Assert.Equal(
            new[] { "MATCH,代理连接" },
            StringList(Get(MappingOf(Get(document, "sub-rules")), "sub-custom-proxy")));
        Assert.Single(StringList(Get(MappingOf(Get(document, "sub-rules")), "sub-ai")));

        // ④ fake-ip-filter 追加
        IReadOnlyList<string?> fakeIPFilter = StringList(Get(MappingOf(Get(document, "dns")), "fake-ip-filter"));
        Assert.Equal("RULE-SET,proxy@custom,fake-ip", fakeIPFilter[^1]);
        Assert.Equal(3, fakeIPFilter.Count);

        // ⑤ nameserver-policy 加键（模板的合并 key 形式保留）
        Assert.Equal(
            "rcode://success",
            StringList(Get(MappingOf(Get(MappingOf(Get(document, "dns")), "nameserver-policy")), "rule-set:proxy@custom"))[0]);

        // ⑥ skip-domain 逗号串内追加
        Assert.Equal(
            "rule-set:ads,ai,download,proxy@custom",
            StringList(Get(MappingOf(Get(document, "sniffer")), "skip-domain"))[0]);
    }

    /// <summary>同名规则集以覆写为准：模板定义被覆盖。</summary>
    [Fact]
    public void 同名规则集覆盖模板定义()
    {
        const string overrideYaml = """
            inject-rulesets:
              - name: ads
                behavior: domain
                url: 'https://example.com/my-ads.mrs'
            """;
        YamlMappingNode document = Merge(overrideYaml);
        Assert.Equal(
            "https://example.com/my-ads.mrs",
            ScalarOf(Get(MappingOf(Get(MappingOf(Get(document, "rule-providers")), "ads")), "url")));
    }

    /// <summary>skip-domain 是纯字符串（非列表）时也追加。</summary>
    [Fact]
    public void SkipDomain纯字符串追加()
    {
        const string template = """
            sniffer:
              skip-domain: 'rule-set:ads'
            """;
        const string overrideYaml = """
            inject-rulesets:
              - name: proxy@custom
                behavior: domain
                url: 'https://example.com/custom.mrs'
                skip-domain: true
            """;
        string merged = SubscriptionMergeService.Apply(overrideYaml, template);
        Assert.Equal("rule-set:ads,proxy@custom", ScalarOf(Get(MappingOf(Get(Parse(merged), "sniffer")), "skip-domain")));
    }

    // ---- 开关与失败语义 ----

    [Fact]
    public void Enabled开关缺省视为启用()
    {
        Assert.True(SubscriptionMergeService.IsEnabled("proxy-groups: []\n"));
        Assert.True(SubscriptionMergeService.IsEnabled("enabled: true\nproxy-groups: []\n"));
        Assert.False(SubscriptionMergeService.IsEnabled("enabled: false\nproxy-groups: []\n"));
    }

    /// <summary>覆写删掉了仍被引用的锚（providers 无锚定义 + 模板 link1 仍引用 *providers）→ 合并失败。</summary>
    [Fact]
    public void 悬空alias抛错并点名锚名()
    {
        const string overrideYaml = """
            providers: { type: http }
            """;
        SubscriptionMergeException error = Assert.Throws<SubscriptionMergeException>(
            () => SubscriptionMergeService.Apply(overrideYaml, TemplateYaml));
        Assert.Contains("providers", error.Message);
    }

    /// <summary>inject-rulesets 段缺 name / url 时报结构错误。</summary>
    [Fact]
    public void InjectRulesets缺name或url抛结构错()
    {
        Assert.Throws<SubscriptionMergeException>(
            () => SubscriptionMergeService.Apply("inject-rulesets:\n  - behavior: domain\n", TemplateYaml));
        Assert.Throws<SubscriptionMergeException>(
            () => SubscriptionMergeService.Apply("inject-rulesets:\n  - name: x\n", TemplateYaml));
    }

    // ---- 锚点行为锁定 ----

    /// <summary>锚点 + merge key 经管道输出后仍可被回读（产物可交给 mihomo -t 校验）。</summary>
    [Fact]
    public void 锚点与mergekey经管道存活()
    {
        const string overrideYaml = """
            proxy-providers:
              jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
            """;
        string merged = SubscriptionMergeService.Apply(overrideYaml, TemplateYaml);
        YamlMappingNode document = Parse(merged);

        // 无论回读后 merge key 是否展开，provider 的自有字段都在
        YamlMappingNode jfLink = MappingOf(Get(MappingOf(Get(document, "proxy-providers")), "jf_link"));
        Assert.Equal("https://user.example.com/sub", ScalarOf(Get(jfLink, "url")));
    }

    // ---- 黄金样例（真实 echs-top 模板） ----

    /// <summary>
    /// 真实模板（Fixtures/echs-template.yaml，2026-07-02 版全结构）+ 复刻用户手工合并实例
    /// 语义的脱敏覆写：providers 整节接管、锚点重定义（带锚标签，模板内引用继续可用）、
    /// 运行字段、@custom 自建规则集六处注入。管道必须完整吃下真实世界模板。
    /// </summary>
    [Fact]
    public void 黄金样例真实模板全结构()
    {
        string templateYaml = File.ReadAllText(
            Path.Combine(AppContext.BaseDirectory, "Fixtures", "echs-template.yaml"));

        const string overrideYaml = """
            proxy-providers:
              user_link: { <<: *providers, url: 'https://user.example.com/link/token?clash=1', path: ./providers/user.yaml }
            area1: &area1 { use: [user_link] }
            area2: &area2 { use: [user_link] }
            area: &area { use: [user_link] }
            download: &download { use: [user_link] }
            use: &use { use: [user_link] }
            external-controller: 127.0.0.1:9090
            secret: 'REDACTED'
            authentication:
              - 'mihomo:REDACTED'
            skip-auth-prefixes:
              - 192.168.0.0/16
              - 127.0.0.1/8
            inject-rulesets:
              - name: proxy@custom
                behavior: domain
                url: 'https://example.com/proxy.mrs'
                rules:
                  - 'SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy'
                sub-rules:
                  sub-custom-proxy:
                    - 'MATCH,代理连接'
                fake-ip: fake-ip
                nameserver-policy:
                  - 'rcode://success'
                skip-domain: true
              - name: block@custom
                behavior: domain
                url: 'https://example.com/block.mrs'
                rules:
                  - 'RULE-SET,block@custom,REJECT'
                skip-domain: true
            """;

        string merged = SubscriptionMergeService.Apply(overrideYaml, templateYaml);
        YamlMappingNode document = Parse(merged);

        // providers 整节接管：模板 4 个占位 provider 消失，只剩用户自己的
        YamlMappingNode providers = MappingOf(Get(document, "proxy-providers"));
        Assert.Single(providers.Children);
        Assert.Equal(
            "https://user.example.com/link/token?clash=1",
            ScalarOf(Get(MappingOf(Get(providers, "user_link")), "url")));

        // 锚点重定义：use 列表全部指向用户 provider，模板锚引用（download 被轮询下载组引用）不悬空
        Assert.Equal("user_link", StringList(Get(MappingOf(Get(document, "area")), "use"))[0]);
        Assert.Equal("user_link", StringList(Get(MappingOf(Get(document, "download")), "use"))[0]);
        Assert.Equal("user_link", StringList(Get(MappingOf(Get(document, "use")), "use"))[0]);

        // 运行字段覆写生效
        Assert.Equal("127.0.0.1:9090", ScalarOf(Get(document, "external-controller")));
        Assert.Equal("REDACTED", ScalarOf(Get(document, "secret")));
        Assert.Equal(2, StringList(Get(document, "skip-auth-prefixes")).Count);

        // 未覆写节跟随模板：分组结构、quic 锚、GLOBAL 组原样保留
        Assert.Equal(35, SequenceOf(Get(document, "proxy-groups")).Children.Count);
        Assert.StartsWith("AND,((NETWORK,udp),(DST-PORT,443))", ScalarOf(Get(document, "quic")));
        Assert.Equal(4, SequenceOf(Get(document, "proxies")).Children.Count);

        // @custom 规则集六处注入
        Assert.Equal(
            "https://example.com/proxy.mrs",
            ScalarOf(Get(MappingOf(Get(MappingOf(Get(document, "rule-providers")), "proxy@custom")), "url")));
        Assert.Equal(
            "./rules/block@custom.mrs",
            ScalarOf(Get(MappingOf(Get(MappingOf(Get(document, "rule-providers")), "block@custom")), "path")));
        Assert.Equal(17, MappingOf(Get(document, "rule-providers")).Children.Count);
        IReadOnlyList<string?> rules = StringList(Get(document, "rules"));
        Assert.Contains(rules, rule => rule!.StartsWith("SUB-RULE,(RULE-SET,proxy@custom)"));
        Assert.Contains(rules, rule => rule!.StartsWith("RULE-SET,block@custom,REJECT"));
        Assert.Equal("MATCH,代理连接", rules[^1]);
        Assert.Equal(
            new[] { "MATCH,代理连接" },
            StringList(Get(MappingOf(Get(document, "sub-rules")), "sub-custom-proxy")));
        Assert.Equal(
            "RULE-SET,proxy@custom,fake-ip",
            StringList(Get(MappingOf(Get(document, "dns")), "fake-ip-filter"))[^1]);
        Assert.Equal(
            "rcode://success",
            StringList(Get(MappingOf(Get(MappingOf(Get(document, "dns")), "nameserver-policy")), "rule-set:proxy@custom"))[0]);
        Assert.EndsWith(
            ",proxy@custom,block@custom",
            StringList(Get(MappingOf(Get(document, "sniffer")), "skip-domain"))[0]);
    }
}
