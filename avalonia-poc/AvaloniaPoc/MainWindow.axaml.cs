using System.Text.Json;
using Avalonia.Controls;
using ClashBarX.Core.Json;
using ClashBarX.Core.Models;
using ClashBarX.Core.Subscriptions;

namespace AvaloniaPoc;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        CoreResult.Text = RunCoreProbe();
    }

    /// <summary>判据①+②：真实调用 Core 订阅合并管道（防 AOT 裁剪），AOT 运行时死点在此如实显示。</summary>
    private static string RunCoreProbe()
    {
        try
        {
            string templateYaml = File.ReadAllText(
                Path.Combine(AppContext.BaseDirectory, "Fixtures", "echs-template.yaml"));
            const string overrideYaml = """
                proxy-providers:
                  user_link: { <<: *providers, url: 'https://user.example.com/link', path: ./providers/user.yaml }
                use: &use { use: [user_link] }
                """;
            string merged = SubscriptionMergeService.Apply(overrideYaml, templateYaml);

            var options = new System.Text.Json.JsonSerializerOptions(JsonSharedOptions.Json)
            {
                TypeInfoResolver = PocJsonContext.Default,
            };
            var store = new SubscriptionStore(
                new[] { new SubscriptionInfo("https://s.example/sub", "sub.yaml", DateTimeOffset.UtcNow, null) },
                "sub.yaml");
            var roundTripped = System.Text.Json.JsonSerializer.Deserialize<SubscriptionStore>(
                System.Text.Json.JsonSerializer.Serialize(store, options), options);

            return merged.Contains("user_link") && roundTripped?.SelectedFileName == "sub.yaml"
                ? $"Core 订阅合并 + JSON source-gen 往返 OK（产物 {merged.Length} 字符）"
                : "Core 探针结果不符";
        }
        catch (Exception ex)
        {
            return $"Core 探针 FAIL: {ex.GetType().Name}: {ex.Message}";
        }
    }
}
