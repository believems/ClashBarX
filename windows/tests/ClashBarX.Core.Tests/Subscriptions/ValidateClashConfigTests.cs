using System.Text;
using ClashBarX.Core.Subscriptions;

namespace ClashBarX.Core.Tests.Subscriptions;

/// <summary>Clash 配置校验强化规格（W2，对齐 Mac validateClashConfigData：HTML 拒 / JSON 键判 / 逐行键判）。</summary>
public class ValidateClashConfigTests
{
    private static void AssertValid(string content) =>
        SubscriptionService.ValidateClashConfig(Encoding.UTF8.GetBytes(content));

    private static SubscriptionException AssertInvalid(string content) =>
        Assert.Throws<SubscriptionException>(() =>
            SubscriptionService.ValidateClashConfig(Encoding.UTF8.GetBytes(content)));

    [Fact]
    public void 空内容拒绝()
    {
        Assert.Throws<SubscriptionException>(() => SubscriptionService.ValidateClashConfig([]));
    }

    [Fact]
    public void 标准YAML含proxies键通过()
    {
        AssertValid("proxies:\n  - name: node-a\n    type: ss\n");
    }

    [Fact]
    public void 逐行判定_proxies键在行首才认()
    {
        // 注释里提到 proxies 键不再误判通过（对齐 Mac「Ignore comments and error pages」）
        SubscriptionException error = AssertInvalid("# proxies: 注释\n# proxy-groups: 注释\nhello: world\n");
        Assert.Contains("缺少 proxies", error.Message);
    }

    [Fact]
    public void HTML页面拒绝()
    {
        SubscriptionException error = AssertInvalid(
            "<!DOCTYPE html>\n<html><body>404 not found</body></html>");
        Assert.Contains("HTML", error.Message);
    }

    [Fact]
    public void HTML错误页带BOM也拒绝()
    {
        SubscriptionException error = AssertInvalid(
            "﻿<html><body>proxy groups</body></html>");
        Assert.Contains("HTML", error.Message);
    }

    [Fact]
    public void JSON对象含proxies键通过()
    {
        AssertValid("{\"proxies\": [{\"name\": \"a\", \"type\": \"ss\"}]}");
    }

    [Fact]
    public void JSON对象缺键拒绝()
    {
        SubscriptionException error = AssertInvalid("{\"mixed-port\": 7890}");
        Assert.Contains("任一键", error.Message);
    }

    [Fact]
    public void 引号键的YAML行判定通过()
    {
        AssertValid("\"proxies\":\n  - name: a\n");
        AssertValid("'proxies':\n  - name: a\n");
    }

    [Fact]
    public void flow映射形态含键通过()
    {
        AssertValid("{proxies: [{name: a}], rules: []}");
    }

    [Fact]
    public void 内容预览截断200字符()
    {
        string longText = new('x', 500);
        SubscriptionException error = AssertInvalid(longText);
        Assert.Contains("内容预览", error.Message);
    }
}
