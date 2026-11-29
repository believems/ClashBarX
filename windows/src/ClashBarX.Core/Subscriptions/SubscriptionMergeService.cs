using System.Text;
using YamlDotNet.Core;
using YamlDotNet.RepresentationModel;

namespace ClashBarX.Core.Subscriptions;

/// <summary>
/// 订阅合并管道（Issue #3，源：macOS SubscriptionMergeService）：远程模板订阅作 base，
/// 本地覆写层（merge-overrides/&lt;配置名&gt;.yaml）与之合并生成运行时配置。组装链每次
/// 生效前重跑——订阅更新 / 切换 / 启动共用一条管道，个性化永不丢失，模板更新中未被
/// 覆写的部分自动吸收。
///
/// 覆写文件与模板同为顶层 YAML 结构，总原则「覆写优先，未覆写跟随模板」：覆写文件里的
/// 任意顶层 key 替换 / 新增模板同名节——providers 重定向即整节接管 proxy-providers，
/// 锚点重写即覆写 area / use / download 等顶层锚点定义（带锚标签时模板内引用继续可用），
/// 分组 / DNS 等结构性个性化直接整节替换。enabled: false 关闭管道；inject-rulesets 是
/// 追加段（不做替换），每个规则集在六处联动注入：rule-providers / rules / sub-rules /
/// dns.fake-ip-filter / dns.nameserver-policy / sniffer.skip-domain。
///
/// 合并走文本拼接：先删模板中被覆写的同名顶层块（原位替换——锚点与其引用保持模板的
/// 相对顺序），再把模板没有的键追加到尾部，然后对全文做一次解析——锚点与 merge key
/// （&lt;&lt;: *providers）在拼接后的全文范围内解析，覆写块引用模板锚天然可行；覆写删除了
/// 仍被引用的锚时 YamlDotNet 抛 AnchorNotFoundException，按合并失败处理（消息点名锚名）。
/// </summary>
public sealed class SubscriptionMergeService
{
    private readonly string _overridesDirectory;
    private readonly string _runtimeDirectory;

    public SubscriptionMergeService(string overridesDirectory, string runtimeDirectory)
    {
        _overridesDirectory = overridesDirectory;
        _runtimeDirectory = runtimeDirectory;
    }

    /// <summary>新建覆写文件的初始模板（注释引导语义，保存时才落盘；源：emptyOverrideTemplate）。</summary>
    public const string EmptyOverrideTemplate = """
        # 订阅个性化覆写：与模板同构的顶层 YAML。
        # 总原则「覆写优先，未覆写跟随模板」——这里的任意顶层 key 替换/新增模板同名节，
        # 模板中未覆写的节原样保留（模板更新自动吸收）。
        # enabled: false 可临时关闭管道。
        #
        # providers 重定向（整节接管，模板占位 provider 全部移除）：
        # proxy-providers:
        #   my_link: { <<: *providers, url: 'https://example.com/sub', path: ./providers/my.yaml }
        # 锚点重写（带锚标签时模板内引用继续可用）：
        # use: &use { use: [my_link] }
        # 自定义规则集（六处联动：rule-providers / rules / sub-rules / fake-ip-filter /
        # nameserver-policy / skip-domain）：
        # inject-rulesets:
        #   - name: proxy@custom
        #     behavior: domain
        #     url: 'https://example.com/proxy.mrs'
        #     rules: ['SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy']
        #     sub-rules:
        #       sub-custom-proxy: ['MATCH,代理连接']
        #     fake-ip: fake-ip
        #     nameserver-policy: ['rcode://success']
        #     skip-domain: true

        """;

    /// <summary>覆写文件沿用原配置文件名（配置与个性化一一对应；源：overrideURL）。</summary>
    public string MergeOverridePath(string originalConfigPath) =>
        Path.Combine(_overridesDirectory, Path.GetFileName(originalConfigPath));

    /// <summary>运行时产物加 runtime- 前缀（与 rule override / corp 的派生文件命名一致；源：runtimeConfigURL）。</summary>
    public string RuntimeConfigPath(string originalConfigPath) =>
        Path.Combine(_runtimeDirectory, "runtime-" + Path.GetFileName(originalConfigPath));

    /// <summary>覆写文件是否存在（存在即视为该配置有个性化，UI 据此显示状态徽标；源：hasOverride）。</summary>
    public bool HasOverride(string originalConfigPath) => File.Exists(MergeOverridePath(originalConfigPath));

    /// <summary>覆写文件文本；不存在时返回 null（该配置未启用管道；源：loadOverrideYAML）。</summary>
    public string? LoadOverrideYaml(string originalConfigPath)
    {
        string path = MergeOverridePath(originalConfigPath);
        if (!File.Exists(path))
        {
            return null;
        }

        return ReadTextOrThrow(path, Path.GetFileName(path), SubscriptionMergeException.OverrideUnreadable);
    }

    /// <summary>原子写覆写文件（临时文件 + 覆盖移动；源：writeOverride）。</summary>
    public void WriteOverride(string text, string originalConfigPath)
    {
        Directory.CreateDirectory(_overridesDirectory);
        string target = MergeOverridePath(originalConfigPath);
        WriteAtomic(target, text);
    }

    /// <summary>删除该配置的覆写（关闭个性化；不存在时静默；源：deleteOverride）。</summary>
    public void DeleteOverride(string originalConfigPath)
    {
        string path = MergeOverridePath(originalConfigPath);
        if (File.Exists(path))
        {
            File.Delete(path);
        }
    }

    /// <summary>
    /// 合并并写盘运行时配置，返回产物路径；覆写不存在或管道关闭（enabled: false）时返回
    /// null（调用方沿用原配置；源：writeRuntimeConfig）。
    /// </summary>
    public string? WriteRuntimeConfig(string originalConfigPath)
    {
        string? overrideYaml = LoadOverrideYaml(originalConfigPath);
        if (overrideYaml is null || !IsEnabled(overrideYaml))
        {
            return null;
        }

        string fileName = Path.GetFileName(originalConfigPath);
        string templateYaml = ReadTextOrThrow(
            originalConfigPath, fileName, SubscriptionMergeException.TemplateUnreadable);

        string merged = Apply(overrideYaml, templateYaml);

        Directory.CreateDirectory(_runtimeDirectory);
        string target = RuntimeConfigPath(originalConfigPath);
        WriteAtomic(target, merged);
        return target;
    }

    private static void WriteAtomic(string target, string text)
    {
        string temporary = target + ".tmp";
        File.WriteAllText(temporary, text, new UTF8Encoding(false));
        File.Move(temporary, target, overwrite: true);
    }

    private static string ReadTextOrThrow(
        string path, string fileName, Func<string, SubscriptionMergeException> error)
    {
        try
        {
            return File.ReadAllText(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or DecoderFallbackException)
        {
            throw error(fileName);
        }
    }

    // ---- 管道核心（源：Merging / Override parsing 扩展） ----

    /// <summary>覆写文件的 enabled 键；缺省视为启用（文件存在即意图，显式 false 才关闭；源：isEnabled）。</summary>
    public static bool IsEnabled(string overrideYaml)
    {
        foreach (string line in SplitLines(overrideYaml))
        {
            if (TopLevelKey(line) is not { } key || key != "enabled")
            {
                continue;
            }

            return InlineValue(line, key).ToLowerInvariant() != "false";
        }

        return true;
    }

    /// <summary>管道核心：覆写文本 + 模板文本 → 合并后的运行时配置文本（源：apply）。</summary>
    public static string Apply(string overrideYaml, string templateYaml)
    {
        OverrideSplit parsed = SplitOverride(overrideYaml);
        List<string> lines = SplitLines(templateYaml).ToList();
        TrimTrailingBlanks(lines);

        if (parsed.ReplacementBlocks.Count > 0)
        {
            var replacements = new List<(int Index, IReadOnlyList<string> Block)>();
            var additions = new List<IReadOnlyList<string>>();
            foreach (IReadOnlyList<string> block in parsed.ReplacementBlocks)
            {
                if (block.Count == 0 || TopLevelKey(block[0]) is not { } key)
                {
                    continue;
                }

                int index = TopLevelBlockIndex(key, lines);
                if (index >= 0)
                {
                    replacements.Add((index, block));
                }
                else
                {
                    additions.Add(block);
                }
            }

            // 原位替换：锚点与其引用保持模板的相对顺序（覆写 direct-dns 等被前部引用的锚时，
            // 模板后部对它的引用仍然可用）；从后往前处理，避免前面的替换让后续索引失效。
            foreach ((int index, IReadOnlyList<string> block) in replacements.OrderByDescending(item => item.Index))
            {
                int end = BlockEnd(lines, index);
                lines.RemoveRange(index, end - index);
                lines.InsertRange(index, block);
            }

            if (additions.Count > 0)
            {
                lines.Add("");
                foreach (IReadOnlyList<string> block in additions)
                {
                    lines.AddRange(block);
                }
            }
        }

        // 拼接产物始终过一次解析校验（悬空 alias 在这里拦截，错误信息比 mihomo -t 可读）；
        // 无规则集注入时输出保留原文形态的拼接文本，有注入时输出序列化文本。
        string joined = string.Join("\n", lines);
        YamlDocument document = ComposeJoined(joined);
        if (parsed.Rulesets.Count == 0)
        {
            return joined + "\n";
        }

        if (document.RootNode is not YamlMappingNode root)
        {
            throw SubscriptionMergeException.InvalidOverrideDocument("合并产物不是 YAML 映射");
        }

        InjectRulesets(root, parsed.Rulesets);
        return SerializeDocument(document);
    }

    /// <summary>覆写文件拆三层：enabled 开关、替换段（顶层块，块内原样保留）、规则集注入段（结构化提取）。</summary>
    private static OverrideSplit SplitOverride(string yaml)
    {
        IReadOnlyList<string> lines = SplitLines(yaml);
        bool enabled = true;
        var rulesetLines = new List<string>();
        var replacementBlocks = new List<IReadOnlyList<string>>();

        int index = 0;
        while (index < lines.Count)
        {
            string line = lines[index];
            if (IsBlankOrComment(line))
            {
                index++;
                continue;
            }

            if (TopLevelKey(line) is not { } key)
            {
                // 顶层块内的续行不会走到这里（块整体跳过）；出现孤行说明覆写文件结构异常。
                throw SubscriptionMergeException.InvalidOverrideDocument($"顶层出现无法识别的行：{line}");
            }

            if (key == "enabled")
            {
                enabled = InlineValue(line, key).ToLowerInvariant() != "false";
                index++;
                continue;
            }

            int end = BlockEnd(lines, index);
            var block = new List<string>(end - index);
            for (int offset = index; offset < end; offset++)
            {
                block.Add(lines[offset]);
            }

            if (key == "inject-rulesets")
            {
                rulesetLines.AddRange(block);
            }
            else
            {
                replacementBlocks.Add(block);
            }

            index = end;
        }

        List<MergeRulesetInjection> rulesets = ParseRulesets(rulesetLines);
        return new OverrideSplit(enabled, replacementBlocks, rulesets);
    }

    /// <summary>
    /// inject-rulesets 段独立解析（不参与模板拼接，段内不允许引用模板锚——独立解析天然隔离）。
    /// 块内容自带 inject-rulesets: 头行，解析后取该键的列表（裸列表也兼容）。
    /// </summary>
    private static List<MergeRulesetInjection> ParseRulesets(List<string> lines)
    {
        if (lines.Count == 0)
        {
            return new List<MergeRulesetInjection>();
        }

        string text = string.Join("\n", lines);
        YamlNode root = ComposeStandalone(text);
        YamlSequenceNode? sequence = null;
        if (root is YamlMappingNode mapping
            && mapping.Children.TryGetValue(Scalar("inject-rulesets"), out YamlNode? value)
            && value is YamlSequenceNode keyed)
        {
            sequence = keyed;
        }
        else if (root is YamlSequenceNode bare)
        {
            sequence = bare;
        }

        if (sequence is null)
        {
            throw SubscriptionMergeException.InvalidOverrideDocument("inject-rulesets 必须是列表");
        }

        var rulesets = new List<MergeRulesetInjection>();
        for (int offset = 0; offset < sequence.Children.Count; offset++)
        {
            YamlNode item = sequence.Children[offset];
            if (item is not YamlMappingNode entry)
            {
                throw SubscriptionMergeException.InvalidRuleset($"第 {offset + 1} 项不是映射");
            }

            string name = RequiredScalar(entry, "name", $"第 {offset + 1} 项缺少 name");
            string url = RequiredScalar(entry, "url", $"`{name}` 缺少 url");
            string behavior = OptionalScalar(entry, "behavior") ?? "domain";
            if (behavior is not ("domain" or "ipcidr"))
            {
                throw SubscriptionMergeException.InvalidRuleset($"`{name}` behavior 只能是 domain 或 ipcidr");
            }

            var injection = new MergeRulesetInjection(name, behavior, url)
            {
                Rules = StringList(entry, "rules"),
                SubRules = StringListMapping(entry, "sub-rules"),
                NameserverPolicy = entry.Children.TryGetValue(Scalar("nameserver-policy"), out YamlNode? policy)
                    && policy is YamlSequenceNode policySequence
                        ? policySequence.Children.OfType<YamlScalarNode>().Select(ScalarText).ToList()
                        : null,
            };

            if (OptionalScalar(entry, "fake-ip") is { } mode)
            {
                if (mode is not ("fake-ip" or "real-ip"))
                {
                    throw SubscriptionMergeException.InvalidRuleset($"`{name}` fake-ip 只能是 fake-ip 或 real-ip");
                }

                injection = injection with { FakeIPMode = mode };
            }

            if (OptionalScalar(entry, "skip-domain") == "true")
            {
                injection = injection with { SkipDomain = true };
            }

            rulesets.Add(injection);
        }

        return rulesets;
    }

    private static string RequiredScalar(YamlMappingNode entry, string key, string missing)
    {
        if (entry.Children.TryGetValue(Scalar(key), out YamlNode? node)
            && node is YamlScalarNode { Value: { Length: > 0 } value })
        {
            return value;
        }

        throw SubscriptionMergeException.InvalidRuleset(missing);
    }

    private static string? OptionalScalar(YamlMappingNode entry, string key) =>
        entry.Children.TryGetValue(Scalar(key), out YamlNode? node)
            && node is YamlScalarNode { Value: { Length: > 0 } value }
                ? value
                : null;

    private static IReadOnlyList<string> StringList(YamlMappingNode entry, string key) =>
        entry.Children.TryGetValue(Scalar(key), out YamlNode? node) && node is YamlSequenceNode sequence
            ? sequence.Children.OfType<YamlScalarNode>().Select(ScalarText).ToList()
            : new List<string>();

    private static IReadOnlyDictionary<string, IReadOnlyList<string>> StringListMapping(YamlMappingNode entry, string key)
    {
        var result = new Dictionary<string, IReadOnlyList<string>>();
        if (!entry.Children.TryGetValue(Scalar(key), out YamlNode? node) || node is not YamlMappingNode mapping)
        {
            return result;
        }

        foreach (KeyValuePair<YamlNode, YamlNode> pair in mapping.Children)
        {
            if (pair.Key is YamlScalarNode { Value: { Length: > 0 } name })
            {
                result[name] = pair.Value is YamlSequenceNode sequence
                    ? sequence.Children.OfType<YamlScalarNode>().Select(ScalarText).ToList()
                    : new List<string>();
            }
        }

        return result;
    }

    /// <summary>YamlDotNet 18 的 YamlScalarNode.Value 声明为可空；实际加载的标量值非空。</summary>
    private static string ScalarText(YamlScalarNode node) => node.Value ?? string.Empty;

    // ---- 规则集六处联动注入（全部在解析后的节点树上做；源：Ruleset injection 扩展） ----

    private static void InjectRulesets(YamlMappingNode root, IReadOnlyList<MergeRulesetInjection> rulesets)
    {
        foreach (MergeRulesetInjection injection in rulesets)
        {
            InjectRuleProvider(root, injection);
            InjectRules(root, injection);
            InjectSubRules(root, injection);
            InjectFakeIPFilter(root, injection);
            InjectNameserverPolicy(root, injection);
            InjectSkipDomain(root, injection);
        }
    }

    /// <summary>① rule-providers 加定义（同名以覆写为准：直接覆盖模板定义）。</summary>
    private static void InjectRuleProvider(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (!root.Children.TryGetValue(Scalar("rule-providers"), out YamlNode? node))
        {
            node = new YamlMappingNode();
            root.Children[Scalar("rule-providers")] = node;
        }

        if (node is not YamlMappingNode providers)
        {
            return;
        }

        var definition = new YamlMappingNode
        {
            { Scalar("type"), Scalar("http") },
            { Scalar("behavior"), Scalar(injection.Behavior) },
            { Scalar("format"), Scalar("mrs") },
            { Scalar("url"), Scalar(injection.Url) },
            { Scalar("path"), Scalar($"./rules/{injection.Name}.mrs") },
            { Scalar("interval"), Scalar("86400") },
        };
        providers.Children[Scalar(injection.Name)] = definition;
    }

    /// <summary>② rules 行插在首个 MATCH / FINAL 之前（无则追加末尾；精细顺序走整节替换）。</summary>
    private static void InjectRules(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (injection.Rules.Count == 0)
        {
            return;
        }

        if (!root.Children.TryGetValue(Scalar("rules"), out YamlNode? node))
        {
            node = new YamlSequenceNode();
            root.Children[Scalar("rules")] = node;
        }

        if (node is not YamlSequenceNode rules)
        {
            return;
        }

        int insertAt = rules.Children.Count;
        for (int offset = 0; offset < rules.Children.Count; offset++)
        {
            if (rules.Children[offset] is not YamlScalarNode { Value: { } value })
            {
                continue;
            }

            string upper = value.ToUpperInvariant();
            if (upper.StartsWith("MATCH,", StringComparison.Ordinal) || upper == "MATCH"
                || upper.StartsWith("FINAL,", StringComparison.Ordinal) || upper == "FINAL")
            {
                insertAt = offset;
                break;
            }
        }

        var nodes = injection.Rules.Select(rule => Scalar(rule)).ToList();
        for (int offset = 0; offset < nodes.Count; offset++)
        {
            rules.Children.Insert(insertAt + offset, nodes[offset]);
        }
    }

    /// <summary>③ sub-rules 加组（组名 → 规则行）。</summary>
    private static void InjectSubRules(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (injection.SubRules.Count == 0)
        {
            return;
        }

        if (!root.Children.TryGetValue(Scalar("sub-rules"), out YamlNode? node))
        {
            node = new YamlMappingNode();
            root.Children[Scalar("sub-rules")] = node;
        }

        if (node is not YamlMappingNode subRules)
        {
            return;
        }

        foreach (KeyValuePair<string, IReadOnlyList<string>> group in injection.SubRules)
        {
            subRules.Children[Scalar(group.Key)] =
                new YamlSequenceNode(group.Value.Select(rule => Scalar(rule)));
        }
    }

    /// <summary>④ dns.fake-ip-filter 追加 RULE-SET,&lt;名&gt;,&lt;mode&gt; 行。</summary>
    private static void InjectFakeIPFilter(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (injection.FakeIPMode is not { } mode)
        {
            return;
        }

        if (!root.Children.TryGetValue(Scalar("dns"), out YamlNode? dnsNode))
        {
            dnsNode = new YamlMappingNode();
            root.Children[Scalar("dns")] = dnsNode;
        }

        if (dnsNode is not YamlMappingNode dns)
        {
            return;
        }

        if (!dns.Children.TryGetValue(Scalar("fake-ip-filter"), out YamlNode? filterNode))
        {
            filterNode = new YamlSequenceNode();
            dns.Children[Scalar("fake-ip-filter")] = filterNode;
        }

        if (filterNode is not YamlSequenceNode filter)
        {
            return;
        }

        filter.Add(Scalar($"RULE-SET,{injection.Name},{mode}"));
    }

    /// <summary>⑤ dns.nameserver-policy 加键 rule-set:&lt;名&gt;（模板既有合并 key 形式不受影响）。</summary>
    private static void InjectNameserverPolicy(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (injection.NameserverPolicy is not { Count: > 0 } servers)
        {
            return;
        }

        if (!root.Children.TryGetValue(Scalar("dns"), out YamlNode? dnsNode))
        {
            dnsNode = new YamlMappingNode();
            root.Children[Scalar("dns")] = dnsNode;
        }

        if (dnsNode is not YamlMappingNode dns)
        {
            return;
        }

        if (!dns.Children.TryGetValue(Scalar("nameserver-policy"), out YamlNode? policyNode))
        {
            policyNode = new YamlMappingNode();
            dns.Children[Scalar("nameserver-policy")] = policyNode;
        }

        if (policyNode is not YamlMappingNode policy)
        {
            return;
        }

        policy.Children[Scalar($"rule-set:{injection.Name}")] =
            new YamlSequenceNode(servers.Select(server => Scalar(server)));
    }

    /// <summary>
    /// ⑥ sniffer.skip-domain 兼容两种形态：单字符串标量 / 列表内含逗号串——都往既有串尾追加裸名；
    /// 列表元素独立（不含逗号）时追加新元素。skip-domain 不存在时不创建（源语义）。
    /// </summary>
    private static void InjectSkipDomain(YamlMappingNode root, MergeRulesetInjection injection)
    {
        if (!injection.SkipDomain)
        {
            return;
        }

        if (!root.Children.TryGetValue(Scalar("sniffer"), out YamlNode? snifferNode)
            || snifferNode is not YamlMappingNode sniffer
            || !sniffer.Children.TryGetValue(Scalar("skip-domain"), out YamlNode? skipDomain))
        {
            return;
        }

        if (skipDomain is YamlScalarNode { Value: { } current })
        {
            if (!current.EndsWith(injection.Name, StringComparison.Ordinal))
            {
                sniffer.Children[Scalar("skip-domain")] = Scalar($"{current},{injection.Name}");
            }

            return;
        }

        if (skipDomain is YamlSequenceNode sequence)
        {
            bool appended = false;
            for (int offset = 0; offset < sequence.Children.Count; offset++)
            {
                if (appended || sequence.Children[offset] is not YamlScalarNode item
                    || item.Value is not { } text || !text.Contains(','))
                {
                    continue;
                }

                if (!text.EndsWith(injection.Name, StringComparison.Ordinal))
                {
                    // 序列索引器只读：先删后插回原位
                    sequence.Children.RemoveAt(offset);
                    sequence.Children.Insert(offset, Scalar($"{text},{injection.Name}"));
                }

                appended = true;
            }

            if (!appended)
            {
                sequence.Add(Scalar(injection.Name));
            }

            sniffer.Children[Scalar("skip-domain")] = sequence;
        }
    }

    // ---- 解析与序列化（源：composeJoined / Yams.serialize 的 YamlDotNet 对应物） ----

    /// <summary>
    /// 拼接全文过一次 YamlStream 解析：结构错误与悬空 alias 在这里拦截。
    /// YamlDotNet 对 undefined alias 严格——Load 直接抛 AnchorNotFoundException（消息含锚名），
    /// 归入悬空锚错误；其余 YamlException 归入结构错误。
    /// </summary>
    private static YamlDocument ComposeJoined(string text)
    {
        YamlStream stream = LoadStream(text);
        return stream.Documents.Count == 0
            ? throw SubscriptionMergeException.InvalidOverrideDocument("文档为空")
            : stream.Documents[0];
    }

    private static YamlNode ComposeStandalone(string text)
    {
        YamlStream stream = LoadStream(text);
        return stream.Documents.Count == 0
            ? throw SubscriptionMergeException.InvalidOverrideDocument("文档为空")
            : stream.Documents[0].RootNode;
    }

    private static YamlStream LoadStream(string text)
    {
        var stream = new YamlStream();
        try
        {
            stream.Load(new StringReader(text));
        }
        catch (AnchorNotFoundException error)
        {
            throw SubscriptionMergeException.UnresolvedAlias(error.Message);
        }
        catch (Exception error) when (error is YamlException or IOException)
        {
            throw SubscriptionMergeException.InvalidOverrideDocument(error.Message);
        }

        return stream;
    }

    private static string SerializeDocument(YamlDocument document)
    {
        var stream = new YamlStream(document);
        using var writer = new StringWriter();
        // assignAnchors 必须 false：true 会给每个节点编造数字锚（甚至插进 flow 映射内部），
        // 产出不可回读的 YAML；false 保留源文件原有锚点/别名/合并键且回读干净
        // （CorpProxyInjector 同口径先例）。
        stream.Save(writer, assignAnchors: false);
        return writer.ToString();
    }

    private static YamlScalarNode Scalar(string value) => new(value);

    // ---- 行辅助（源：Line helpers 扩展） ----

    /// <summary>规范化换行、去 BOM、按行拆分。</summary>
    private static IReadOnlyList<string> SplitLines(string text)
    {
        string normalized = text.Replace("\r\n", "\n");
        if (normalized.StartsWith('\uFEFF'))
        {
            normalized = normalized[1..];
        }

        return normalized.Split('\n');
    }

    /// <summary>顶层键名：key: / key: value / key: &amp;anchor {...}；列表项行与引号键行返回 null。</summary>
    private static string? TopLevelKey(string line)
    {
        if (IndentWidth(line) != 0 || line.StartsWith('-'))
        {
            return null;
        }

        string trimmed = line.Trim();
        if (trimmed.Length == 0 || trimmed.StartsWith('#'))
        {
            return null;
        }

        int colon = trimmed.IndexOf(':');
        if (colon < 0)
        {
            return null;
        }

        string after = trimmed[(colon + 1)..];
        if (after.Length > 0 && !after.StartsWith(' '))
        {
            return null;
        }

        string key = trimmed[..colon].Trim();
        return key.Length > 0 ? key : null;
    }

    /// <summary>顶层块范围：头行到下一个顶层键 / 文档分隔符之前；第 0 列的 - 列表项仍属本块。</summary>
    private static int BlockEnd(IReadOnlyList<string> lines, int start)
    {
        int end = start + 1;
        while (end < lines.Count)
        {
            string line = lines[end];
            if (IndentWidth(line) == 0 && !IsBlankOrComment(line))
            {
                if (line.StartsWith("---", StringComparison.Ordinal)
                    || line.StartsWith("...", StringComparison.Ordinal))
                {
                    break;
                }

                if (!line.StartsWith('-'))
                {
                    break;
                }
            }

            end++;
        }

        return Math.Min(end, lines.Count);
    }

    /// <summary>模板中顶层 key 的首个块头行号（不存在返回 -1）。</summary>
    private static int TopLevelBlockIndex(string key, IReadOnlyList<string> lines)
    {
        for (int index = 0; index < lines.Count; index++)
        {
            if (TopLevelKey(lines[index]) == key)
            {
                return index;
            }
        }

        return -1;
    }

    private static string InlineValue(string line, string key)
    {
        string value = line[(key.Length + 1)..];
        int commentIndex = value.IndexOf(" #", StringComparison.Ordinal);
        if (commentIndex >= 0)
        {
            value = value[..commentIndex];
        }

        return value.Trim();
    }

    private static bool IsBlankOrComment(string line)
    {
        string trimmed = line.Trim();
        return trimmed.Length == 0 || trimmed.StartsWith('#');
    }

    private static int IndentWidth(string line) => line.TakeWhile(ch => ch is ' ' or '\t').Count();

    private static void TrimTrailingBlanks(List<string> lines)
    {
        while (lines.Count > 0 && lines[^1].Trim().Length == 0)
        {
            lines.RemoveAt(lines.Count - 1);
        }
    }

    /// <summary>覆写文件拆解结果（enabled / 替换块 / 规则集注入）。</summary>
    private sealed record OverrideSplit(
        bool Enabled,
        IReadOnlyList<IReadOnlyList<string>> ReplacementBlocks,
        IReadOnlyList<MergeRulesetInjection> Rulesets);
}

/// <summary>订阅合并失败（源：SubscriptionMergeError 五态）。</summary>
public sealed class SubscriptionMergeException : Exception
{
    private SubscriptionMergeException(string message) : base(message) { }

    public static SubscriptionMergeException OverrideUnreadable(string configName) =>
        new($"订阅合并：覆写文件无法按 UTF-8 文本读取：{configName}");

    public static SubscriptionMergeException TemplateUnreadable(string configName) =>
        new($"订阅合并：模板配置无法按 UTF-8 文本读取：{configName}");

    public static SubscriptionMergeException InvalidOverrideDocument(string reason) =>
        new($"订阅合并：覆写文件结构无效——{reason}");

    public static SubscriptionMergeException InvalidRuleset(string reason) =>
        new($"订阅合并：inject-rulesets 条目无效——{reason}");

    public static SubscriptionMergeException UnresolvedAlias(string reason) =>
        new($"订阅合并：合并后存在悬空 alias——{reason}");
}

/// <summary>一个规则集注入的全部意图（覆写文件 inject-rulesets 段的结构化形态；源：MergeRulesetInjection）。</summary>
public sealed record MergeRulesetInjection(string Name, string Behavior, string Url)
{
    /// <summary>注入到顶层 rules 的行（插在首个 MATCH 之前，按声明顺序）。</summary>
    public IReadOnlyList<string> Rules { get; init; } = Array.Empty<string>();

    /// <summary>注入到 sub-rules 的组（组名 → 规则行）。</summary>
    public IReadOnlyDictionary<string, IReadOnlyList<string>> SubRules { get; init; }
        = new Dictionary<string, IReadOnlyList<string>>();

    /// <summary>fake-ip / real-ip：追加 dns.fake-ip-filter 行；null 不注入。</summary>
    public string? FakeIPMode { get; init; }

    /// <summary>dns.nameserver-policy["rule-set:&lt;name&gt;"] 的值；null 不注入。</summary>
    public IReadOnlyList<string>? NameserverPolicy { get; init; }

    /// <summary>往 sniffer.skip-domain 追加该规则集名。</summary>
    public bool SkipDomain { get; init; }
}
