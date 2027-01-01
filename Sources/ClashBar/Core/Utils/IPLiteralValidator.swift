import Darwin
import Foundation

/// IP 字面量判定（IPv4／IPv6）的统一入口；域名与带端口文本一律不是字面量。
enum IPLiteralValidator {
    static func isLiteral(_ text: String) -> Bool {
        var ipv4 = in_addr()
        var ipv6 = in6_addr()
        return text.withCString { pointer in
            inet_pton(AF_INET, pointer, &ipv4) == 1 || inet_pton(AF_INET6, pointer, &ipv6) == 1
        }
    }

    /// IPv6 字面量（URL.host 对 IPv6 返回不带方括号的 `::1` 形态）。
    static func isIPv6Literal(_ text: String) -> Bool {
        var ipv6 = in6_addr()
        return text.withCString { inet_pton(AF_INET6, $0, &ipv6) == 1 }
    }
}

/// CONNECT 目标与 Host 头的主机形态：IPv6 字面量加方括号（`[::1]:443`），
/// 其余（域名／IPv4）原样。SNI 服务器名始终用不带括号的主机。
enum ConnectTargetFormatter {
    static func hostField(_ host: String) -> String {
        IPLiteralValidator.isIPv6Literal(host) ? "[\(host)]" : host
    }

    static func target(_ host: String, port: Int) -> String {
        "\(self.hostField(host)):\(port)"
    }

    /// Host 头字段：host 形态＋非默认端口（80／443 不带端口，其余携带）。
    static func hostHeader(_ host: String, port: Int) -> String {
        let field = self.hostField(host)
        return port == 80 || port == 443 ? field : "\(field):\(port)"
    }
}
