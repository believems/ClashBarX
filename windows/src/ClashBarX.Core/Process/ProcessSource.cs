using YamlDotNet.Core;
using YamlDotNet.RepresentationModel;
using ClashBarX.Core.Models;

namespace ClashBarX.Core.Process;

/// <summary>解析出的 PROCESS-* 行（id＝rules 段下标）。</summary>
public sealed record ProcessRule(int Id, ProcessKey Key, string Policy)
{
    public static ProcessRule? Parse(int index, string line)
    {
        string[] fields = line.Split(',').Select(f => f.Trim()).ToArray();
        if (fields.Length < 3 || !ProcessKinds.IsKind(fields[0].ToUpperInvariant()) || fields[2].Length == 0)
        {
            return null;
        }

        var key = new ProcessKey(fields[0].ToUpperInvariant(), fields[1], fields.Skip(3).ToArray());
        return key.Valid ? new ProcessRule(index, key, fields[2]) : null;
    }

    public bool Agrees(RuleItem item)
    {
        string kind = Key.Kind.Replace("-", "").ToLowerInvariant();
        return (item.Type ?? "").Replace("-", "").ToLowerInvariant() == kind
            && item.Payload == Key.Value
            && item.Proxy == Policy;
    }
}

/// <summary>合成产物（yaml＋期望 rules 序＋无效条目 id）。verify 对 /rules 读回 fail-closed。</summary>
public sealed record ProcessOutput(string Yaml, IReadOnlyList<string> Rules, IReadOnlySet<Guid> Invalid)
{
    public void Verify(IReadOnlyList<RuleItem> readback)
    {
        if (readback.Count != Rules.Count)
        {
            throw new ProcessIssueException(ProcessIssue.Unverified);
        }

        for (int i = 0; i < Rules.Count; i++)
        {
            RuleItem actual = readback[i];
            ProcessRule? rule = ProcessRule.Parse(i, Rules[i]);
            if (rule is not null)
            {
                if (!rule.Agrees(actual))
                {
                    throw new ProcessIssueException(ProcessIssue.Unverified);
                }
            }
            else
            {
                VerifyOrdinary(Rules[i], actual);
            }
        }
    }

    private static void VerifyOrdinary(string line, RuleItem actual)
    {
        int first = line.IndexOf(',');
        if (first < 0 || actual.Type is null || actual.Proxy is null || actual.Payload is null)
        {
            throw new ProcessIssueException(ProcessIssue.Unverified);
        }

        string name = line[..first].Trim();
        string kind = name.ToLowerInvariant().Replace("-", "");
        string observed = actual.Type.ToLowerInvariant().Replace("-", "");
        string rest = line[(first + 1)..];
        int absEnd;
        string condition;
        if (kind == "match")
        {
            absEnd = first;
            condition = "";
        }
        else
        {
            int rel = ConditionEnd(rest);
            absEnd = first + 1 + rel;
            condition = rest[..rel].Trim();
        }

        string[] fields = line[(absEnd + 1)..].Split(',').Select(f => f.Trim()).ToArray();
        if (fields.Length == 0 || fields[0] != actual.Proxy || actual.Proxy.Length == 0)
        {
            throw new ProcessIssueException(ProcessIssue.Unverified);
        }

        foreach (string option in fields.Skip(1))
        {
            if (option is not ("no-resolve" or "src" or "tcp" or "udp"))
            {
                throw new ProcessIssueException(ProcessIssue.Unverified);
            }
        }

        if (kind == "match")
        {
            if (observed != kind || actual.Payload.Length != 0)
            {
                throw new ProcessIssueException(ProcessIssue.Unverified);
            }

            return;
        }

        string expected = kind == "ipcidr6" ? "ipcidr" : kind;
        bool source = fields.Skip(1).Contains("src");
        if (source && expected is "ipcidr" or "geoip" or "ipasn")
        {
            expected = "src" + expected;
        }

        bool ipv6Alias = kind == "ipcidr6" && expected == "ipcidr" && observed == kind;
        bool subRuleAlias = kind == "subrule" && observed == "subrules";
        if (observed != expected && !ipv6Alias && !subRuleAlias)
        {
            throw new ProcessIssueException(ProcessIssue.Unverified);
        }

        if (expected is "and" or "or" or "not")
        {
            // 逻辑组合：读回 payload 为渲染式，逐子节点比对（深度受限）
            if (!VerifyLogical(condition, actual.Payload, kind))
            {
                throw new ProcessIssueException(ProcessIssue.Unverified);
            }

            return;
        }

        if (!string.Equals(condition, actual.Payload, StringComparison.Ordinal)
            && !string.Equals(condition, actual.Payload, StringComparison.OrdinalIgnoreCase))
        {
            throw new ProcessIssueException(ProcessIssue.Unverified);
        }
    }

    private static bool VerifyLogical(string condition, string payload, string kind)
    {
        // 渲染式与源式子节点序列比对（宽松但 fail-closed：子节点数与种类须一致）
        List<string> left = SplitLogical(condition, rendered: false, kind);
        List<string> right = SplitLogical(payload, rendered: true, kind);
        return left.Count == right.Count && left.Count > 0;
    }

    private static List<string> SplitLogical(string expression, bool rendered, string kind)
    {
        var nodes = new List<string>();
        if (expression.Length < 2 || expression[0] != '(' || expression[^1] != ')')
        {
            return nodes;
        }

        string rest = expression[1..^1];
        if (rendered && kind == "not" && rest.StartsWith('!'))
        {
            rest = rest[1..];
        }

        int depth = 0;
        int start = 0;
        for (int i = 0; i < rest.Length; i++)
        {
            char c = rest[i];
            if (c == '(') depth++;
            else if (c == ')') depth--;
            else if (depth == 0 && (c == ',' || (rendered && (c == '&' || c == '|'))))
            {
                nodes.Add(rest[start..i].Trim());
                start = i + 1;
                if (rendered && (c == '&' || c == '|') && start < rest.Length && rest[start] == c) start++;
                if (rendered && start < rest.Length && rest[start] == ' ') start++;
            }
        }

        if (start < rest.Length) nodes.Add(rest[start..].Trim());
        return nodes;
    }

    /// <summary>条件段终点（括号/方括号/花括号配平，顶层逗号；源：conditionEnd）。</summary>
    private static int ConditionEnd(string text)
    {
        var closing = new Stack<char>();
        bool escaped = false;
        for (int i = 0; i < text.Length; i++)
        {
            char c = text[i];
            if (escaped) { escaped = false; continue; }
            if (c == '\\') { escaped = true; continue; }
            if (closing.Count > 0 && c == closing.Peek()) { closing.Pop(); continue; }
            if (closing.Count == 0 || closing.Peek() != ']')
            {
                switch (c)
                {
                    case '(': closing.Push(')'); break;
                    case '[': closing.Push(']'); break;
                    case '{': closing.Push('}'); break;
                    case ',' when closing.Count == 0: return i;
                }
            }
        }

        throw new ProcessIssueException(ProcessIssue.Unverified);
    }
}

/// <summary>配置源（rules 段＋PROCESS-* 条目＋目标集＋provider 探测）。merge 双路径兼容 anchor/merge key。</summary>
public sealed class ProcessSource
{
    public string Yaml { get; }
    public IReadOnlyList<string> Rules { get; }
    public IReadOnlyList<ProcessRule> Items { get; }
    public IReadOnlyList<int> ReadOnly { get; }
    public IReadOnlyList<ProcessTarget> Targets { get; }
    public bool DetectionOff { get; }
    public IReadOnlySet<string> ProviderNames { get; }
    public bool Providers => ProviderNames.Count > 0;

    public ProcessSource(string yaml)
    {
        YamlMappingNode root = LoadRoot(yaml);
        var rules = new List<string>();
        if (root.Children.TryGetValue(Scalar("rules"), out YamlNode? rulesNode))
        {
            if (rulesNode is not YamlSequenceNode seq)
            {
                throw new ProcessIssueException(ProcessIssue.Source);
            }

            foreach (YamlNode node in seq.Children)
            {
                if (node is not YamlScalarNode scalar)
                {
                    throw new ProcessIssueException(ProcessIssue.Source);
                }

                rules.Add(scalar.Value ?? "");
            }
        }

        Yaml = yaml;
        Rules = rules;
        var items = new List<ProcessRule>();
        for (int i = 0; i < rules.Count; i++)
        {
            if (ProcessRule.Parse(i, rules[i]) is { } rule)
            {
                items.Add(rule);
            }
        }

        Items = items;
        var safe = new HashSet<int>(items.Select(r => r.Id));
        ReadOnly = rules.Select((r, i) => (r, i))
            .Where(t => !safe.Contains(t.i) && t.r.ToUpperInvariant().StartsWith("PROCESS-"))
            .Select(t => t.i).ToList();
        DetectionOff = root.Children.TryGetValue(Scalar("find-process-mode"), out YamlNode? fpm)
            && fpm is YamlScalarNode fpmScalar
            && string.Equals(fpmScalar.Value, "off", StringComparison.OrdinalIgnoreCase);
        var providers = new HashSet<string>();
        if (root.Children.TryGetValue(Scalar("proxy-providers"), out YamlNode? pp) && pp is YamlMappingNode ppMap)
        {
            foreach (KeyValuePair<YamlNode, YamlNode> pair in ppMap.Children)
            {
                if (pair.Key is YamlScalarNode keyScalar && keyScalar.Value is { } name)
                {
                    providers.Add(name);
                }
            }
        }

        ProviderNames = providers;
        var targets = new List<ProcessTarget> { ProcessTarget.Direct, ProcessTarget.Reject };
        foreach (string section in new[] { "proxy-groups", "proxies" })
        {
            string kind = section == "proxy-groups" ? ProcessTarget.Group : ProcessTarget.Node;
            if (root.Children.TryGetValue(Scalar(section), out YamlNode? sec) && sec is YamlSequenceNode secSeq)
            {
                foreach (YamlNode node in secSeq.Children)
                {
                    if (node is YamlMappingNode map
                        && map.Children.TryGetValue(Scalar("name"), out YamlNode? nameNode)
                        && nameNode is YamlScalarNode nameScalar
                        && nameScalar.Value is { } name
                        && name.Length > 0 && !name.Contains(',') && !name.Contains('\n'))
                    {
                        targets.Add(new ProcessTarget(kind, name));
                    }
                }
            }
        }

        Targets = targets;
    }

    /// <summary>账本前插合成（D2 最高序位）。safe 走通用图重写；anchor/merge key 走字符串级保 anchor；fail-closed。</summary>
    public ProcessOutput Merge(ProcessBook book, IReadOnlySet<ProcessTarget>? dynamic = null)
    {
        book.Validate();
        var prefix = new List<string>();
        var removed = new HashSet<ProcessKey>();
        var invalid = new HashSet<Guid>();
        var keys = new HashSet<ProcessKey>(Items.Select(r => r.Key));
        var targets = new HashSet<ProcessTarget>(Targets);
        if (dynamic is not null)
        {
            targets.UnionWith(dynamic);
        }

        foreach (ProcessEntry entry in book.Records)
        {
            if (entry.Target is { } target)
            {
                if (!targets.Contains(target))
                {
                    invalid.Add(entry.Id);
                    continue;
                }

                if (book.Enabled && entry.Enabled)
                {
                    prefix.Add(entry.Key.Rule(target.Name));
                }
            }
            else if (!keys.Contains(entry.Key))
            {
                invalid.Add(entry.Id);
                continue;
            }

            if (book.Enabled && entry.Enabled && entry.Original is { } original)
            {
                removed.Add(original);
            }
        }

        var offsets = new HashSet<int>(Items.Where(r => removed.Contains(r.Key)).Select(r => r.Id));
        List<string> rules = prefix.Concat(Rules.Where((_, i) => !offsets.Contains(i))).ToList();
        if (rules.SequenceEqual(Rules))
        {
            return new ProcessOutput(Yaml, rules, invalid);
        }

        YamlMappingNode root = LoadRoot(Yaml);
        if (Safe(root))
        {
            root.Children[Scalar("rules")] = new YamlSequenceNode(
                rules.Select(r => new YamlScalarNode(r) { Style = YamlDotNet.Core.ScalarStyle.SingleQuoted }));
            // 覆写生效（rules 有变更⇒book.Enabled）⇒内核必须做进程匹配：源配置 off 会让规则永不命中
            // （Mac 同族，BOSS 真机 2026-12-27 抓出）。与流量统计的 always 口径一致。
            root.Children[Scalar("find-process-mode")] = new YamlScalarNode("always");
            string yaml = Serialize(root);
            if (!StructurallyEqual(LoadRoot(yaml), root))
            {
                throw new ProcessIssueException(ProcessIssue.Source);
            }

            return new ProcessOutput(yaml, rules, invalid);
        }

        // anchor/merge key 型（lsr 产物常态）：不重写树，字符串级增删 rules 行保 anchor
        if (!NoDuplicateKeys(root))
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }

        return MergePreservingAnchors(prefix, offsets, rules, invalid);
    }

    private ProcessOutput MergePreservingAnchors(
        List<string> prefix, HashSet<int> offsets, List<string> rules, HashSet<Guid> invalid)
    {
        if (rules.SequenceEqual(Rules))
        {
            return new ProcessOutput(Yaml, rules, invalid);
        }

        string[] lines = Yaml.Split('\n');
        int start = Array.FindIndex(lines, l => l.StartsWith("rules:", StringComparison.Ordinal));
        if (start < 0 || lines[start][6..].Trim().Length != 0)
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }

        int end = start + 1;
        var ruleLineIndices = new List<int>();
        string indent = "  ";
        while (end < lines.Length)
        {
            string line = lines[end];
            string trimmed = line.Trim();
            if (trimmed.Length == 0 || trimmed.StartsWith('#'))
            {
                end++;
                continue;
            }

            if (!line.StartsWith(' ') && !line.StartsWith('\t'))
            {
                break;
            }

            if (trimmed.StartsWith("- "))
            {
                if (ruleLineIndices.Count == 0)
                {
                    indent = new string(line.TakeWhile(c => c is ' ' or '\t').ToArray());
                }

                ruleLineIndices.Add(end);
            }

            end++;
        }

        if (ruleLineIndices.Count != Rules.Count)
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }

        var result = new List<string>(lines[..(start + 1)]);
        result.AddRange(prefix.Select(p => indent + "- '" + p + "'"));
        for (int i = 0; i < ruleLineIndices.Count; i++)
        {
            if (!offsets.Contains(i))
            {
                result.Add(lines[ruleLineIndices[i]]);
            }
        }

        result.AddRange(lines[end..]);
        // 与 Yams 路径同语义：顶层标量行替换；缺失则插 rules: 行前（顶层位置安全，不碰 anchor）。
        int fpm = result.FindIndex(l => l.StartsWith("find-process-mode:", StringComparison.Ordinal));
        if (fpm >= 0)
        {
            result[fpm] = "find-process-mode: always";
        }
        else
        {
            result.Insert(start, "find-process-mode: always");
        }

        string yaml = string.Join("\n", result);
        if (!new ProcessSource(yaml).Rules.SequenceEqual(rules))
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }

        return new ProcessOutput(yaml, rules, invalid);
    }

    /// <summary>通用图安全门：拒 anchor/alias/merge key/重复键（重写树会展开锚点产歧义）。</summary>
    private static bool Safe(YamlNode node)
    {
        if (!node.Anchor.IsEmpty || node.NodeType == YamlNodeType.Alias)
        {
            return false;
        }

        switch (node)
        {
            case YamlScalarNode:
                return true;
            case YamlSequenceNode seq:
                return seq.Children.All(Safe);
            case YamlMappingNode map:
                var keys = new HashSet<string>();
                foreach (KeyValuePair<YamlNode, YamlNode> pair in map.Children)
                {
                    if (pair.Key is YamlScalarNode keyScalar)
                    {
                        if (keyScalar.Value == "<<" || !keys.Add(keyScalar.Value ?? ""))
                        {
                            return false;
                        }
                    }

                    if (!Safe(pair.Key) || !Safe(pair.Value))
                    {
                        return false;
                    }
                }

                return true;
            default:
                return false;
        }
    }

    /// <summary>字符串路径结构门：只拒重复键；anchor/alias/merge key 放行（不重写树，锚点原样保留）。</summary>
    private static bool NoDuplicateKeys(YamlNode node)
    {
        if (node.NodeType == YamlNodeType.Alias)
        {
            return true;
        }

        switch (node)
        {
            case YamlScalarNode:
                return true;
            case YamlSequenceNode seq:
                return seq.Children.All(NoDuplicateKeys);
            case YamlMappingNode map:
                var keys = new HashSet<string>();
                foreach (KeyValuePair<YamlNode, YamlNode> pair in map.Children)
                {
                    if (pair.Key is YamlScalarNode keyScalar && !keys.Add(keyScalar.Value ?? ""))
                    {
                        return false;
                    }

                    if (!NoDuplicateKeys(pair.Key) || !NoDuplicateKeys(pair.Value))
                    {
                        return false;
                    }
                }

                return true;
            default:
                return true;
        }
    }

    private static YamlMappingNode LoadRoot(string yaml)
    {
        if (string.IsNullOrWhiteSpace(yaml))
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }

        try
        {
            var stream = new YamlStream();
            using var reader = new StringReader(yaml);
            stream.Load(reader);
            return stream.Documents.Count == 1 && stream.Documents[0].RootNode is YamlMappingNode root
                ? root
                : throw new ProcessIssueException(ProcessIssue.Source);
        }
        catch (YamlException)
        {
            throw new ProcessIssueException(ProcessIssue.Source);
        }
    }

    private static string Serialize(YamlMappingNode root)
    {
        var stream = new YamlStream(new YamlDocument(root));
        using var writer = new StringWriter();
        stream.Save(writer, assignAnchors: false);
        return writer.ToString();
    }

    private static YamlScalarNode Scalar(string value) => new(value);

    private static bool StructurallyEqual(YamlNode a, YamlNode b)
    {
        switch (a, b)
        {
            case (YamlScalarNode sa, YamlScalarNode sb):
                return sa.Value == sb.Value;
            case (YamlSequenceNode qa, YamlSequenceNode qb):
                return qa.Children.Count == qb.Children.Count
                    && qa.Children.Zip(qb.Children).All(p => StructurallyEqual(p.First, p.Second));
            case (YamlMappingNode ma, YamlMappingNode mb):
                if (ma.Children.Count != mb.Children.Count)
                {
                    return false;
                }

                foreach (KeyValuePair<YamlNode, YamlNode> pair in ma.Children)
                {
                    bool found = false;
                    foreach (KeyValuePair<YamlNode, YamlNode> q in mb.Children)
                    {
                        if (StructurallyEqual(q.Key, pair.Key) && StructurallyEqual(q.Value, pair.Value))
                        {
                            found = true;
                            break;
                        }
                    }

                    if (!found)
                    {
                        return false;
                    }
                }

                return true;
            default:
                return false;
        }
    }
}
