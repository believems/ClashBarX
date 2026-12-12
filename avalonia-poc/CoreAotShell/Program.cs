using System.Text.Json;
using System.Text.Json.Nodes;
using ClashBarX.Core.CorpProxy;
using ClashBarX.Core.Json;
using ClashBarX.Core.Models;
using ClashBarX.Core.Subscriptions;
using ClashBarX.Core.Tun;
using YamlDotNet.RepresentationModel;

namespace CoreAotShell;

/// <summary>
/// 判据② 运行时实测：NativeAOT 下逐阶段跑 Core 的 YAML 合并管道与 JSON 路径。
/// 每阶段独立 try/catch——一个死点不挡后续阶段的取证。
/// </summary>
internal static class Program
{
    private const string GoldenOverride = """
        proxy-providers:
          user_link: { <<: *providers, url: 'https://user.example.com/link/token?clash=1', path: ./providers/user.yaml }
        area1: &area1 { use: [user_link] }
        area2: &area2 { use: [user_link] }
        area: &area { use: [user_link] }
        download: &download { use: [user_link] }
        use: &use { use: [user_link] }
        external-controller: 127.0.0.1:9090
        secret: 'REDACTED'
        inject-rulesets:
          - name: proxy@custom
            behavior: domain
            url: 'https://example.com/proxy.mrs'
            rules: ['SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy']
            sub-rules:
              sub-custom-proxy: ['MATCH,代理连接']
            fake-ip: fake-ip
            nameserver-policy: ['rcode://success']
            skip-domain: true
        """;

    private static int _failures;

    private static int Main()
    {
        Console.WriteLine($"CoreAotShell 运行模式: {(IsAot() ? "NativeAOT" : "JIT(非AOT对照)")}");

        Console.WriteLine(new string('=', 72));

        string fixtureDir = Path.Combine(AppContext.BaseDirectory, "Fixtures");
        string templateYaml = File.ReadAllText(Path.Combine(fixtureDir, "echs-template.yaml"));

        Stage("1-YamlDotNet 解析真实模板全结构", () =>
        {
            var stream = new YamlStream();
            stream.Load(new StringReader(templateYaml));
            if (stream.Documents.Count == 0)
            {
                throw new InvalidOperationException("模板解析出 0 个文档");
            }
        });

        Stage("2-YamlDotNet 黄金合并（锚点+merge key+整节接管）", () =>
        {
            string merged = SubscriptionMergeService.Apply(GoldenOverride, templateYaml);
            var stream = new YamlStream();
            stream.Load(new StringReader(merged));
            var root = (YamlMappingNode)stream.Documents[0].RootNode;
            var providers = (YamlMappingNode)root.Children[new YamlScalarNode("proxy-providers")];
            if (providers.Children.Count != 1 || !providers.Children.ContainsKey(new YamlScalarNode("user_link")))
            {
                throw new InvalidOperationException("providers 整节接管结果不符");
            }
        });

        Stage("3-YamlDotNet 文件级管道（覆写落盘+运行时产物）", () =>
        {
            string baseDir = Path.Combine(Path.GetTempPath(), "coreaot-shell-" + Guid.NewGuid().ToString("N"));
            string configs = Path.Combine(baseDir, "configs");
            string overrides = Path.Combine(baseDir, "merge-overrides");
            string runtime = Path.Combine(baseDir, "runtime");
            Directory.CreateDirectory(configs);
            string configPath = Path.Combine(configs, "echs-template.yaml");
            File.WriteAllText(configPath, templateYaml);

            var service = new SubscriptionMergeService(overrides, runtime);
            service.WriteOverride(GoldenOverride, configPath);
            string? runtimePath = service.WriteRuntimeConfig(configPath);
            if (runtimePath is null || !File.Exists(runtimePath))
            {
                throw new InvalidOperationException("运行时产物未生成");
            }

            string mergedText = File.ReadAllText(runtimePath);
            if (!mergedText.Contains("user_link") || !mergedText.Contains("rule-providers"))
            {
                throw new InvalidOperationException("运行时产物内容不符");
            }
        });

        Stage("4-YamlDotNet TUN 规整（DOM 改写+回写）", () =>
        {
            string? result = TunPolicyNormalizer.DisableTun(templateYaml);
            if (result is null)
            {
                throw new InvalidOperationException("TUN 规整返回 null");
            }

            var stream = new YamlStream();
            stream.Load(new StringReader(result));
            var root = (YamlMappingNode)stream.Documents[0].RootNode;
            var tun = (YamlMappingNode)root.Children[new YamlScalarNode("tun")];
            if (tun.Children[new YamlScalarNode("enable")].ToString() != "false")
            {
                throw new InvalidOperationException("tun.enable 未置 false");
            }
        });

        Stage("5-YamlDotNet 企业代理注入（DOM 构建文档+序列化）", () =>
        {
            if (!CorpProxyInjector.NeedsInjection(templateYaml))
            {
                throw new InvalidOperationException("模板应具备注入对象");
            }

            string? result = CorpProxyInjector.Inject(
                templateYaml, new CorpProxySettings(true, "proxy.corp.example", 8080, "user", "pass"));
            if (result is null)
            {
                throw new InvalidOperationException("注入返回 null");
            }

            var stream = new YamlStream();
            stream.Load(new StringReader(result));
            var root = (YamlMappingNode)stream.Documents[0].RootNode;
            var proxies = (YamlSequenceNode)root.Children[new YamlScalarNode("proxies")];
            bool found = proxies.Children.OfType<YamlMappingNode>().Any(item =>
                item.Children.TryGetValue(new YamlScalarNode("name"), out YamlNode? name)
                && name.ToString() == CorpProxyInjector.ProxyName);
            if (!found)
            {
                throw new InvalidOperationException("注入产物缺少代理节点");
            }
        });

        Stage("6-STJ 反射模式反序列化（预期 AOT 死点）", () =>
        {
            LogLine? line = JsonSerializer.Deserialize<LogLine>(
                "{\"type\":\"info\",\"payload\":\"hello\"}", JsonSharedOptions.Json);
            if (line?.Payload != "hello")
            {
                throw new InvalidOperationException("内容不符");
            }
        });

        Stage("7-STJ 反射模式序列化 record（预期 AOT 死点）", () =>
        {
            byte[] bytes = JsonSerializer.SerializeToUtf8Bytes(
                new VersionInfo("1.10.0"), JsonSharedOptions.Json);
            if (bytes.Length == 0)
            {
                throw new InvalidOperationException("空输出");
            }
        });

        Stage("8-STJ 反射模式 JsonObject payload（MihomoEndpoint 路径）", () =>
        {
            var node = new JsonObject { ["path"] = "a.yaml" };
            byte[] bytes = JsonSerializer.SerializeToUtf8Bytes(node, JsonSharedOptions.Json);
            if (bytes.Length == 0)
            {
                throw new InvalidOperationException("空输出");
            }
        });

        Stage("9-STJ source-gen 基础类型往返", () =>
        {
            var options = new JsonSerializerOptions(JsonSharedOptions.Json)
            {
                TypeInfoResolver = PocJsonContext.Default,
            };
            var line = JsonSerializer.Deserialize<LogLine>(
                "{\"type\":\"info\",\"payload\":\"hello\"}", options);
            var roundTripped = JsonSerializer.Deserialize<VersionInfo>(
                JsonSerializer.Serialize(new VersionInfo("1.10.0"), options), options);
            if (line?.Payload != "hello" || roundTripped?.Version != "1.10.0")
            {
                throw new InvalidOperationException("往返内容不符");
            }
        });

        Stage("10-STJ source-gen 自定义转换器协作", () =>
        {
            var options = new JsonSerializerOptions(JsonSharedOptions.Json)
            {
                TypeInfoResolver = PocJsonContext.Default,
            };
            var measurement = JsonSerializer.Deserialize<DelayMeasurement>("{\"delay\":42}", options);
            if (measurement?.Value != 42)
            {
                throw new InvalidOperationException("自定义转换器结果不符");
            }
        });

        Stage("11-STJ source-gen record 图 + JsonObject payload", () =>
        {
            var options = new JsonSerializerOptions(JsonSharedOptions.Json)
            {
                TypeInfoResolver = PocJsonContext.Default,
            };
            var store = new SubscriptionStore(
                new[] { new SubscriptionInfo("https://s.example/sub", "sub.yaml", DateTimeOffset.UtcNow, null) },
                "sub.yaml");
            var store2 = JsonSerializer.Deserialize<SubscriptionStore>(
                JsonSerializer.Serialize(store, options), options);
            var node = new JsonObject { ["path"] = "a.yaml" };
            byte[] nodeBytes = JsonSerializer.SerializeToUtf8Bytes(node, options);
            if (store2?.SelectedFileName != "sub.yaml"
                || store2.Subscriptions.Count != 1
                || nodeBytes.Length == 0)
            {
                throw new InvalidOperationException("往返内容不符");
            }
        });

        Console.WriteLine(new string('=', 72));
        Console.WriteLine(_failures == 0 ? "全部阶段 PASS" : $"{_failures} 个阶段 FAIL");
        return _failures == 0 ? 0 : 1;
    }

    private static void Stage(string name, Action body)
    {
        try
        {
            body();
            Console.WriteLine($"[PASS] {name}");
        }
        catch (Exception ex)
        {
            _failures++;
            Console.WriteLine($"[FAIL] {name}");
            Console.WriteLine($"       {ex.GetType().FullName}: {ex.Message}");
        }
    }

    private static bool IsAot() =>
        !System.Runtime.CompilerServices.RuntimeFeature.IsDynamicCodeSupported;
}
