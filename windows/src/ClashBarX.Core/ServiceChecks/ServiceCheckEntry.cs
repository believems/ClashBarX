using System.Text.Json.Serialization;

namespace ClashBarX.Core.ServiceChecks;

/// <summary>
/// 服务连通性条目（源：ServiceCheckEntry.swift）：显示名 + 完整 http/https 地址 + 启用开关
///（停用灰显不探测）。JSON 字段名经 CamelCase 策略输出，对齐 Mac Codable 形态
///（id/name/url/isEnabled）。
/// </summary>
public sealed record ServiceCheckEntry
{
    [JsonConstructor]
    public ServiceCheckEntry(Guid id, string name, Uri url, bool isEnabled)
    {
        Id = id;
        Name = name;
        Url = url;
        IsEnabled = isEnabled;
    }

    /// <summary>表单新增用（新 id）。</summary>
    public ServiceCheckEntry(string name, Uri url, bool isEnabled = true)
        : this(Guid.NewGuid(), name, url, isEnabled)
    {
    }

    public Guid Id { get; init; }

    public string Name { get; init; }

    public Uri Url { get; init; }

    public bool IsEnabled { get; init; }

    /// <summary>
    /// 表单输入校验（源：validated(name:urlString:)）：名称 trim 后非空 +
    /// URL 为完整 http/https 地址；非法输入返回 null（确认按钮 disabled 依赖它）。
    /// </summary>
    public static ServiceCheckEntry? TryValidate(string name, string urlString)
    {
        string trimmedName = name.Trim();
        if (trimmedName.Length == 0
            || !Uri.TryCreate(urlString.Trim(), UriKind.Absolute, out Uri? url)
            || (url.Scheme != Uri.UriSchemeHttp && url.Scheme != Uri.UriSchemeHttps))
        {
            return null;
        }

        return new ServiceCheckEntry(trimmedName, url);
    }
}
