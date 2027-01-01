import Foundation

// MARK: - 站点模型

/// 自定义出口 IP 回显站点（持久化为 URL 字符串数组，id 仅为会话内列表标识）。
struct ExitCheckSite: Equatable, Codable, Identifiable, Sendable {
    let id: UUID
    let urlString: String

    init(id: UUID = UUID(), urlString: String) {
        self.id = id
        self.urlString = urlString
    }
}

/// 一次检测中自定义站点的结果（IP 为解析值，路径由关联回填到报告的 routePaths）。
struct ExitCheckSiteResult: Equatable, Sendable {
    let urlString: String
    let host: String
    let ip: String?
}

// MARK: - 校验

enum ExitCheckSiteValidationError: Error, Equatable, Sendable {
    case malformed
    case notHTTPS
    case containsCredentials
    case containsFragment
    case duplicate
    case limitReached
}

/// 自定义站点地址校验与归一化（纯函数）：只接受 https、不含用户名密码与片段、去重。
enum ExitCheckSiteValidator {
    static func validate(_ input: String, existing: [String]) -> Result<String, ExitCheckSiteValidationError> {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let rawHost = url.host?.trimmedNonEmpty, !rawHost.isEmpty
        else { return .failure(.malformed) }
        guard url.scheme?.lowercased() == "https" else { return .failure(.notHTTPS) }
        guard url.user == nil, url.password == nil else { return .failure(.containsCredentials) }
        guard url.fragment == nil else { return .failure(.containsFragment) }

        let normalized = Self.normalize(url: url, host: rawHost)
        guard !existing.contains(normalized) else { return .failure(.duplicate) }
        return .success(normalized)
    }

    /// 归一化：小写 scheme/host、去默认端口 443、空路径补 `/`；查询串保留。
    private static func normalize(url: URL, host: String) -> String {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host.lowercased()
        if let port = url.port, port != 443 {
            components.port = port
        }
        let path = url.path.isEmpty ? "/" : (url.path.hasPrefix("/") ? url.path : "/" + url.path)
        components.path = path
        components.query = url.query
        return components.url?.absoluteString ?? url.absoluteString
    }
}

// MARK: - 响应解析

/// 站点回显响应解析（纯函数）：纯文本 IP、JSON 的 `ip` 字段、`ip=` 键值三形态；
/// 响应上限 16KB，解析不出合法 IP 字面量返回 nil。
enum ExitCheckSiteResponseParser {
    static let maximumBodyBytes = 16 * 1024

    static func ip(from body: Data) -> String? {
        guard !body.isEmpty, body.count <= self.maximumBodyBytes,
              let text = String(data: body, encoding: .utf8) else { return nil }
        return Self.ip(fromText: text)
    }

    static func ip(fromText text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let jsonIP = Self.ipFromJSON(trimmed), IPLiteralValidator.isLiteral(jsonIP) {
            return jsonIP
        }
        if let keyIP = Self.ipFromKeyValueLines(trimmed), IPLiteralValidator.isLiteral(keyIP) {
            return keyIP
        }
        if IPLiteralValidator.isLiteral(trimmed) {
            return trimmed
        }
        return nil
    }

    private static func ipFromJSON(_ text: String) -> String? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any]
        else { return nil }
        return dictionary["ip"] as? String
    }

    private static func ipFromKeyValueLines(_ text: String) -> String? {
        for line in text.components(separatedBy: .newlines) {
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            guard let separator = trimmedLine.firstIndex(of: "=") else { continue }
            let key = trimmedLine[..<separator].trimmingCharacters(in: .whitespaces)
            guard key == "ip" else { continue }
            let value = trimmedLine[trimmedLine.index(after: separator)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { return value }
        }
        return nil
    }
}
