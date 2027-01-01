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
}
