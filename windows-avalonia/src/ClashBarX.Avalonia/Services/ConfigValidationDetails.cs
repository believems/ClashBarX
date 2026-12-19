namespace ClashBarX.Avalonia.Services;

/// <summary>配置校验失败详情纯逻辑（IL3QHH，稿 §2.3：geo 资源类失败附加提示，
/// 特征表逐字对齐 Mac validationFailureLooksGeoRelated；详情空值归一）。</summary>
internal static class ConfigValidationDetails
{
    private static readonly string[] GeoNeedles =
    [
        "geoip", "geosite", "mmdb", "geox-url", "geodata",
        "country.mmdb", "geosite.dat", "geoip.dat", ".metadb", "geolite", "asn",
    ];

    internal static bool LooksGeoRelated(string details) =>
        GeoNeedles.Any(needle => details.Contains(needle, StringComparison.OrdinalIgnoreCase));

    internal static string Normalize(string? output) => (output ?? string.Empty).Trim();
}
