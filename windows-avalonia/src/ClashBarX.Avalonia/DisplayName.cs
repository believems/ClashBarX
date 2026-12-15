namespace ClashBarX.Avalonia;

/// <summary>G7/规格：mihomo 接口原始值→经典显示名映射层（规则类型/节点类型/日志等级；
/// 禁止原始值直出，一律经此映射；不改 Core）。规则类型 PascalCase→大写连字符经典写法，
/// 节点类型 Shadowsocks→SS，日志等级小写→INFO/WARNING/ERROR。</summary>
internal static class DisplayName
{
    private static readonly Dictionary<string, string> RuleTypeMap = new(StringComparer.OrdinalIgnoreCase)
    {
        ["Domain"] = "DOMAIN",
        ["DomainSuffix"] = "DOMAIN-SUFFIX",
        ["DomainKeyword"] = "DOMAIN-KEYWORD",
        ["GeoIP"] = "GEOIP",
        ["GeoSite"] = "GEOSITE",
        ["IPCIDR"] = "IP-CIDR",
        ["IPASN"] = "IP-ASN",
        ["SrcIPCIDR"] = "SRC-IP-CIDR",
        ["DstPort"] = "DST-PORT",
        ["SrcPort"] = "SRC-PORT",
        ["InPort"] = "IN-PORT",
        ["InUser"] = "IN-USER",
        ["InName"] = "IN-NAME",
        ["ProcessName"] = "PROCESS-NAME",
        ["RuleSet"] = "RULE-SET",
        ["SubRule"] = "SUB-RULE",
        ["Network"] = "NETWORK",
        ["DSCP"] = "DSCP",
        ["Match"] = "MATCH",
    };

    public static string RuleType(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return string.Empty;
        }

        return RuleTypeMap.TryGetValue(raw, out string? mapped) ? mapped : ToUpperHyphen(raw);
    }

    public static string NodeType(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
        {
            return string.Empty;
        }

        return raw switch
        {
            "Shadowsocks" => "SS",
            "ShadowsocksR" => "SSR",
            _ => raw,
        };
    }

    public static string LogLevel(string? raw) =>
        string.IsNullOrWhiteSpace(raw) ? string.Empty : raw.ToUpperInvariant();

    /// <summary>PascalCase→UPPER-HYPHEN 兜底（DomainSuffix→DOMAIN-SUFFIX；连续大写缩写不拆）。</summary>
    private static string ToUpperHyphen(string raw)
    {
        var sb = new System.Text.StringBuilder(raw.Length + 4);
        for (int i = 0; i < raw.Length; i++)
        {
            char c = raw[i];
            if (char.IsUpper(c) && i > 0
                && (char.IsLower(raw[i - 1]) || (i + 1 < raw.Length && char.IsLower(raw[i + 1]))))
            {
                sb.Append('-');
            }

            sb.Append(char.ToUpperInvariant(c));
        }

        return sb.ToString();
    }
}
