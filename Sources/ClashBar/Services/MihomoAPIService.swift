import Foundation

protocol MihomoAPITransporting: Sendable {
    func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T
    func requestNoResponse(_ endpoint: Endpoint) async throws
}

enum HTTPMethod: String {
    case get = "GET"
    case put = "PUT"
    case post = "POST"
    case patch = "PATCH"
    case delete = "DELETE"
}

enum JSONValue: Sendable {
    case string(String)
    case int(Int)
    case bool(Bool)
    case double(Double)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    var foundationObject: Any {
        switch self {
        case let .string(value):
            value
        case let .int(value):
            value
        case let .bool(value):
            value
        case let .double(value):
            value
        case let .object(value):
            value.mapValues(\.foundationObject)
        case let .array(value):
            value.map(\.foundationObject)
        case .null:
            NSNull()
        }
    }
}

enum Endpoint {
    private static let proxyProvidersPath = "/providers/proxies"
    private static let ruleProvidersPath = "/providers/rules"
    private static let upgradeRequestBody: [String: String] = ["path": "", "payload": ""]

    case version
    case traffic
    case memory
    case logs(level: String?)

    case getConfigs
    case putConfigs(force: Bool, path: String, payload: String?)
    case patchConfigs(body: [String: JSONValue])

    case groupDelay(name: String, url: String, timeout: Int)

    case proxies
    /// v1.5 件L L1：单组详情（守护改选下发前重查组当前值）。
    case proxyDetail(name: String)
    case proxyDelay(name: String, url: String, timeout: Int)
    case switchProxy(name: String, target: String)

    case proxyProviders
    case proxyProvider(name: String)
    case updateProxyProvider(name: String)
    case proxyProviderHealthcheck(name: String, url: String, timeout: Int)
    case proxyProviderProxyHealthcheck(provider: String, proxy: String, url: String, timeout: Int)

    case rules
    case ruleProviders
    case updateRuleProvider(name: String)

    case connections(interval: Int?)
    case closeAllConnections
    case closeConnection(id: String)
    case flushFakeIPCache
    case flushDNSCache
    case restartCore
    case upgradeCore
    case upgradeGeo
    /// v1.5 件H：内存守护先触发内核垃圾回收（仅 debug 日志级别可用）。
    case triggerCoreGC
    /// v1.5 件K：升级内核内置面板界面。
    case upgradeUI

    var method: HTTPMethod {
        switch self {
        case .version, .traffic, .memory, .logs, .getConfigs, .groupDelay, .proxies, .proxyDetail, .proxyDelay,
             .proxyProviders, .proxyProvider, .proxyProviderHealthcheck, .proxyProviderProxyHealthcheck, .rules,
             .ruleProviders, .connections:
            .get
        case .putConfigs, .switchProxy, .updateProxyProvider, .updateRuleProvider, .triggerCoreGC:
            .put
        case .patchConfigs:
            .patch
        case .closeAllConnections, .closeConnection:
            .delete
        case .flushFakeIPCache, .flushDNSCache, .restartCore, .upgradeCore, .upgradeGeo, .upgradeUI:
            .post
        }
    }

    var path: String {
        switch self {
        case .version: "/version"
        case .traffic: "/traffic"
        case .memory: "/memory"
        case .logs: "/logs"
        case .getConfigs, .putConfigs, .patchConfigs: "/configs"
        case let .groupDelay(name, _, _): "/group/\(name.urlPathSegmentEscaped)/delay"
        case .proxies: "/proxies"
        case let .proxyDetail(name): "/proxies/\(name.urlPathSegmentEscaped)"
        case let .proxyDelay(name, _, _): "/proxies/\(name.urlPathSegmentEscaped)/delay"
        case let .switchProxy(name, _): "/proxies/\(name.urlPathSegmentEscaped)"
        case .proxyProviders:
            Self.proxyProvidersPath
        case let .proxyProvider(name), let .updateProxyProvider(name):
            self.proxyProviderPath(name)
        case let .proxyProviderHealthcheck(name, _, _):
            "\(self.proxyProviderPath(name))/healthcheck"
        case let .proxyProviderProxyHealthcheck(provider, proxy, _, _):
            "\(self.proxyProviderPath(provider))/\(proxy.urlPathSegmentEscaped)/healthcheck"
        case .rules: "/rules"
        case .ruleProviders:
            Self.ruleProvidersPath
        case let .updateRuleProvider(name):
            "\(Self.ruleProvidersPath)/\(name.urlPathSegmentEscaped)"
        case .connections, .closeAllConnections: "/connections"
        case let .closeConnection(id): "/connections/\(id.urlPathSegmentEscaped)"
        case .flushFakeIPCache: "/cache/fakeip/flush"
        case .triggerCoreGC: "/debug/gc"
        case .flushDNSCache: "/cache/dns/flush"
        case .restartCore: "/restart"
        case .upgradeCore: "/upgrade"
        case .upgradeGeo: "/upgrade/geo"
        case .upgradeUI: "/upgrade/ui"
        }
    }

    var queryItems: [URLQueryItem] {
        switch self {
        case let .logs(level):
            self.optionalQueryItem(name: "level", value: level)
        case let .putConfigs(force, _, _):
            force ? [URLQueryItem(name: "force", value: "true")] : []
        case let .groupDelay(_, url, timeout), let .proxyDelay(_, url, timeout):
            self.healthcheckQueryItems(url: url, timeout: timeout)
        case let .proxyProviderHealthcheck(_, url, timeout), let .proxyProviderProxyHealthcheck(_, _, url, timeout):
            self.healthcheckQueryItems(url: url, timeout: timeout)
        case let .connections(interval):
            self.optionalQueryItem(name: "interval", value: interval.map(String.init))
        default:
            []
        }
    }

    var body: Data? {
        switch self {
        case let .patchConfigs(body):
            try? JSONSerialization.data(withJSONObject: body.mapValues(\.foundationObject))
        case let .putConfigs(_, path, payload):
            if let payload {
                try? JSONSerialization.data(withJSONObject: ["payload": payload])
            } else {
                try? JSONSerialization.data(withJSONObject: ["path": path])
            }
        case let .switchProxy(_, target):
            try? JSONSerialization.data(withJSONObject: ["name": target])
        case .upgradeCore, .upgradeGeo, .upgradeUI:
            try? JSONSerialization.data(withJSONObject: Self.upgradeRequestBody)
        default:
            nil
        }
    }

    var timeoutInterval: TimeInterval {
        switch self {
        case .proxyProviderHealthcheck:
            180
        case let .groupDelay(_, _, timeout),
             let .proxyDelay(_, _, timeout),
             let .proxyProviderProxyHealthcheck(_, _, _, timeout):
            max(5, TimeInterval(timeout) / 1000.0 + 2)
        case .upgradeCore, .upgradeGeo, .upgradeUI:
            60
        case .switchProxy:
            // Selecting a dead node in a fallback group makes mihomo re-test it synchronously
            // (up to 5s) before answering.
            10
        case .triggerCoreGC:
            // FreeOSMemory stops the core world briefly; allow for that pause.
            10
        case .putConfigs, .updateProxyProvider, .updateRuleProvider:
            30
        case .proxies, .proxyDetail, .proxyProviders, .proxyProvider, .ruleProviders, .rules, .getConfigs,
             .patchConfigs:
            5
        default:
            2
        }
    }

    var usesLongRunningSession: Bool {
        switch self {
        case .groupDelay,
             .proxyDelay,
             .proxyProviderHealthcheck,
             .proxyProviderProxyHealthcheck,
             .putConfigs,
             .updateProxyProvider,
             .updateRuleProvider,
             .upgradeCore,
             .upgradeGeo,
             .upgradeUI:
            true
        default:
            false
        }
    }

    private func proxyProviderPath(_ name: String) -> String {
        "\(Self.proxyProvidersPath)/\(name.urlPathSegmentEscaped)"
    }

    private func healthcheckQueryItems(url: String, timeout: Int) -> [URLQueryItem] {
        [
            URLQueryItem(name: "url", value: url),
            URLQueryItem(name: "timeout", value: "\(timeout)"),
        ]
    }

    private func optionalQueryItem(name: String, value: String?) -> [URLQueryItem] {
        guard let value, !value.isEmpty else { return [] }
        return [URLQueryItem(name: name, value: value)]
    }
}

enum APIError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case statusCode(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "Controller URL is invalid"
        case .invalidResponse:
            "Invalid API response"
        case let .statusCode(code, message):
            "API request failed (\(code)): \(message)"
        }
    }
}

final class MihomoAPIService: MihomoAPITransporting, @unchecked Sendable {
    private static let defaultWebSocketMaximumMessageSize = 4 * 1024 * 1024
    private let lock = NSLock()
    // 控制器会话（internal 供测试核验代理配置）：控制器流量是基础设施流量，
    // 一律直连、不经系统或应用代理——本机与远程机器的控制器同样适用（见 makeSession）。
    let controlSession: URLSession
    let longRunningSession: URLSession
    let webSocketSession: URLSession
    private let decoder = JSONDecoder()

    private(set) var controller: String
    private(set) var secret: String?

    init(
        controller: String,
        secret: String?,
        session: URLSession? = nil,
        longRunningSession: URLSession? = nil)
    {
        self.controller = controller
        self.secret = secret

        if let session {
            self.controlSession = session
        } else {
            self.controlSession = Self.makeSession(
                timeoutIntervalForRequest: 5,
                timeoutIntervalForResource: 240,
                httpMaximumConnectionsPerHost: 6)
        }

        if let longRunningSession {
            self.longRunningSession = longRunningSession
        } else if let session {
            self.longRunningSession = session
        } else {
            self.longRunningSession = Self.makeSession(
                timeoutIntervalForRequest: 30,
                timeoutIntervalForResource: 240,
                httpMaximumConnectionsPerHost: 12)
        }

        if let session {
            self.webSocketSession = session
        } else {
            self.webSocketSession = Self.makeSession(
                timeoutIntervalForRequest: 2,
                timeoutIntervalForResource: 604_800,
                httpMaximumConnectionsPerHost: 6)
        }
    }

    func updateCredentials(controller: String, secret: String?) {
        self.lock.withLock {
            self.controller = controller
            self.secret = secret
        }
    }

    func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T {
        let data = try await send(endpoint)
        return try self.decoder.decode(T.self, from: data)
    }

    func requestNoResponse(_ endpoint: Endpoint) async throws {
        _ = try await self.send(endpoint)
    }

    func makeWebSocketTask(for endpoint: Endpoint) throws -> URLSessionWebSocketTask {
        let request = try buildWebSocketRequest(for: endpoint)
        let task = self.webSocketSession.webSocketTask(with: request)
        task.maximumMessageSize = Self.defaultWebSocketMaximumMessageSize
        return task
    }

    private func send(_ endpoint: Endpoint) async throws -> Data {
        var lastError: Error?

        let maxAttempts = endpoint.method == .get ? 3 : 1
        let session = self.session(for: endpoint)

        for attempt in 0..<maxAttempts {
            do {
                let request = try buildRequest(for: endpoint)
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw APIError.invalidResponse
                }

                guard 200..<300 ~= http.statusCode else {
                    let detail = String(data: data.prefix(512), encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let message = detail.isEmpty || detail.hasPrefix("<")
                        ? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
                        : detail
                    throw APIError.statusCode(http.statusCode, message)
                }
                // A redirect to an HTML sign-in page can also finish with HTTP 200.
                if data.prefix(128).first(where: { $0 > 32 }) == UInt8(ascii: "<") {
                    throw APIError.invalidResponse
                }
                return data
            } catch {
                lastError = error
                guard Self.shouldRetryInSend(error: error, endpoint: endpoint, attempt: attempt),
                      attempt < maxAttempts - 1
                else {
                    throw error
                }
                try await Task.sleep(nanoseconds: 250_000_000)
            }
        }

        throw lastError ?? APIError.invalidResponse
    }

    private static func shouldRetryInSend(error: Error, endpoint: Endpoint, attempt: Int) -> Bool {
        guard self.shouldRetry(error: error) else { return false }
        if let urlError = error as? URLError, urlError.code == .timedOut {
            return endpoint.timeoutInterval < 5 && attempt == 0
        }
        return true
    }

    static func shouldRetry(error: Error) -> Bool {
        guard let urlError = error as? URLError else { return false }
        switch urlError.code {
        case .timedOut,
             .networkConnectionLost,
             .cannotConnectToHost,
             .notConnectedToInternet,
             .dnsLookupFailed,
             .cannotFindHost,
             .resourceUnavailable:
            return true
        default:
            return false
        }
    }

    private func session(for endpoint: Endpoint) -> URLSession {
        endpoint.usesLongRunningSession ? self.longRunningSession : self.controlSession
    }

    private static func makeSession(
        timeoutIntervalForRequest: TimeInterval,
        timeoutIntervalForResource: TimeInterval,
        httpMaximumConnectionsPerHost: Int) -> URLSession
    {
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: timeoutIntervalForRequest,
            timeoutIntervalForResource: timeoutIntervalForResource,
            httpMaximumConnectionsPerHost: httpMaximumConnectionsPerHost))
        // 控制器流量（含 Bearer secret）一律直连、不经系统或应用代理——本机回环与
        // 远程机器的控制器同样适用：控制密钥不经过任何代理（设计稿 r16）。
        // 此前依赖系统代理例外表默认包含本机地址；用户在应用或系统层把本机地址移出
        // 例外表（或使用企业代理）时，带密钥的请求会被发往代理服务器。
        configuration.connectionProxyDictionary = [:]
        return URLSession(configuration: configuration)
    }

    private func buildRequest(for endpoint: Endpoint) throws -> URLRequest {
        let (controller, secret) = self.lock.withLock {
            (self.controller, self.secret)
        }
        let url = try endpointURL(for: endpoint, controller: controller, webSocket: false)
        var request = self.authorizedRequest(url: url, secret: secret)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        request.timeoutInterval = endpoint.timeoutInterval
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func buildWebSocketRequest(for endpoint: Endpoint) throws -> URLRequest {
        let (controller, secret) = self.lock.withLock {
            (self.controller, self.secret)
        }
        let url = try endpointURL(for: endpoint, controller: controller, webSocket: true)
        return self.authorizedRequest(url: url, secret: secret)
    }

    private func endpointURL(for endpoint: Endpoint, controller: String, webSocket: Bool) throws -> URL {
        guard var components = URLComponents(string: normalizedControllerAddress(controller, webSocket: webSocket))
        else {
            throw APIError.invalidURL
        }
        // Endpoint.path 的动态段已编码，按已编码形态写入，否则会被再编码一次（% → %25）。
        components.percentEncodedPath = endpoint.path
        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else { throw APIError.invalidURL }
        return url
    }

    private func authorizedRequest(url: URL, secret: String?) -> URLRequest {
        var request = URLRequest(url: url)
        if let secret, !secret.isEmpty {
            request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func normalizedControllerAddress(_ controller: String, webSocket: Bool) -> String {
        let hasHTTPScheme = controller.hasPrefix("http://") || controller.hasPrefix("https://")

        if !webSocket {
            return hasHTTPScheme ? controller : "http://\(controller)"
        }

        if controller.hasPrefix("ws://") || controller.hasPrefix("wss://") {
            return controller
        }
        if hasHTTPScheme {
            return controller
                .replacingOccurrences(of: "https://", with: "wss://")
                .replacingOccurrences(of: "http://", with: "ws://")
        }
        return "ws://\(controller)"
    }
}

extension String {
    fileprivate var urlPathSegmentEscaped: String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        return addingPercentEncoding(withAllowedCharacters: allowed) ?? self
    }
}

struct RuleTestResult: Sendable {
    enum Match: Sendable {
        case matched, other, unknown
    }

    let match: Match
    let rule: String?
    let chain: [String]?
    let statusCode: Int?
    let requestError: String?
}

private struct RuleTestConnections: Decodable {
    private let connectionsValue: [ConnectionSummary]?
    var connections: [ConnectionSummary] { self.connectionsValue ?? [] }

    private enum CodingKeys: String, CodingKey {
        case connectionsValue = "connections"
    }
}

enum RuleTestError: LocalizedError {
    case invalidURL, noProxyPort, wrongMode

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Enter a complete HTTP or HTTPS URL without credentials."
        case .noProxyPort: "The local core has no HTTP or mixed proxy port enabled."
        case .wrongMode: "Switch the core to rule mode before testing rules."
        }
    }
}

enum RuleTester {
    private static let maxConcurrentRules = 20

    @MainActor
    static func runBatch(
        _ changes: [CustomRuleChange],
        measure: @escaping @Sendable (CustomRuleChange) async throws -> RuleTestResult,
        started: (UUID) -> Void,
        finished: (UUID, RuleTestResult) -> Void) async
    {
        await withTaskGroup(of: (UUID, RuleTestResult).self) { group in
            var remaining = changes.makeIterator()
            for _ in 0..<self.maxConcurrentRules {
                guard !Task.isCancelled, let change = remaining.next() else { break }
                if group.addTaskUnlessCancelled(operation: { await measureRule(change, using: measure) }) {
                    started(change.id)
                }
            }
            while let (id, result) = await group.next() {
                guard !Task.isCancelled else { return }
                finished(id, result)
                if let change = remaining.next(),
                   group.addTaskUnlessCancelled(operation: { await measureRule(change, using: measure) })
                {
                    started(change.id)
                }
            }
        }
    }

    private static func measureRule(
        _ change: CustomRuleChange,
        using measure: @Sendable (CustomRuleChange) async throws -> RuleTestResult) async
    -> (UUID, RuleTestResult) {
        do {
            try Task.checkCancellation()
            return try await (change.id, measure(change))
        } catch {
            return (change.id, RuleTestResult(
                match: .unknown,
                rule: nil,
                chain: nil,
                statusCode: nil,
                requestError: error.localizedDescription))
        }
    }

    static func canTest(_ change: CustomRuleChange) -> Bool {
        change.isEnabled && self.supports(change) && change.testURL.flatMap(self.validURL) != nil
    }

    static func supports(_ change: CustomRuleChange) -> Bool {
        guard change.operation != .delete else { return false }
        let type = change.value.split(separator: ",", maxSplits: 1).first?.uppercased()
        return ["DOMAIN", "DOMAIN-SUFFIX", "DOMAIN-KEYWORD", "IP-CIDR", "IP-CIDR6", "GEOIP"].contains(type ?? "")
    }

    static func validURL(_ value: String) -> URL? {
        guard let components = URLComponents(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
              components.host?.isEmpty == false, components.user == nil, components.password == nil,
              let url = components.url else { return nil }
        return url
    }

    static func match(rule: String, connection: ConnectionSummary?) -> RuleTestResult.Match {
        guard let connection, let actualType = connection.rule,
              let payload = connection.rulePayload else { return .unknown }
        let parts = rule.split(separator: ",", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard parts.count >= 3 else { return .unknown }
        let normalize: (String) -> String = { $0.uppercased().filter { $0.isLetter || $0.isNumber } }
        guard normalize(parts[0]) == normalize(actualType),
              parts[1].caseInsensitiveCompare(payload) == .orderedSame
        else {
            return .other
        }
        guard let chains = connection.chains, !chains.isEmpty else { return .unknown }
        return chains.contains(parts[2]) ? .matched : .other
    }

    static func run(change: CustomRuleChange, client: MihomoAPIService) async throws -> RuleTestResult {
        guard let url = change.testURL.flatMap(validURL), let host = url.host else { throw RuleTestError.invalidURL }
        let config: ConfigSnapshot = try await client.request(.getConfigs)
        guard config.mode?.lowercased() == "rule" else { throw RuleTestError.wrongMode }
        guard let proxyPort = [config.mixedPort, config.port].compactMap(\.self).first(where: { $0 > 0 }) else {
            throw RuleTestError.noProxyPort
        }
        let baseline: RuleTestConnections = try await client.request(.connections(interval: nil))
        let existingIDs = Set(baseline.connections.map(\.id))
        for _ in 0..<3 {
            if let result = try await ProbeSourcePorts.shared.withPort({ sourcePort in
                try await runCurl(
                    rule: change.value,
                    url: url,
                    host: host,
                    client: client,
                    proxyPort: proxyPort,
                    sourcePort: sourcePort,
                    existingIDs: existingIDs)
            }) {
                return result
            }
        }
        return RuleTestResult(
            match: .unknown,
            rule: nil,
            chain: nil,
            statusCode: nil,
            requestError: "Cannot bind the local probe port.")
    }

    // swiftlint:disable:next function_parameter_count
    private static func runCurl(
        rule: String,
        url: URL,
        host: String,
        client: MihomoAPIService,
        proxyPort: Int,
        sourcePort: Int,
        existingIDs: Set<String>) async throws -> RuleTestResult?
    {
        try Task.checkCancellation()
        let start = Date().timeIntervalSince1970
        let output = Pipe()
        let errors = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        process.arguments = [
            "--disable",
            "--silent",
            "--show-error",
            "--proxy",
            "http://127.0.0.1:\(proxyPort)",
            "--noproxy",
            "",
            "--local-port",
            String(sourcePort),
            "--connect-timeout",
            "4",
            "--max-time",
            "8",
            "--max-filesize",
            "1048576",
            "--range",
            "0-0",
            "--output",
            "/dev/null",
            "--write-out",
            "%{http_code}",
            "--",
            url.absoluteString,
        ]
        process.standardOutput = output
        process.standardError = errors
        let terminationObserver = ServiceProbeProcess.terminateOnAppExit(process)
        defer { NotificationCenter.default.removeObserver(terminationObserver) }
        try process.run()
        var observed: ConnectionSummary?
        do {
            while process.isRunning {
                try Task.checkCancellation()
                if let snapshot: RuleTestConnections = try? await client.request(.connections(interval: nil)) {
                    let candidates = snapshot.connections.filter {
                        !existingIDs.contains($0.id) && $0.metadata?.sourceIP == "127.0.0.1" && $0.metadata?
                            .sourcePort == sourcePort &&
                            $0.metadata?.host?.caseInsensitiveCompare(host) == .orderedSame &&
                            ($0.startTimestamp.map { $0 >= start - 1 } ?? false)
                    }
                    if candidates.count == 1 { observed = candidates[0] }
                }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            try Task.checkCancellation()
        } catch {
            if process.isRunning { process.terminate() }
            await ServiceProbeProcess.waitForExit(process)
            throw error
        }
        await ServiceProbeProcess.waitForExit(process)
        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        // swiftlint:disable:next optional_data_string_conversion
        let status = Int(String(decoding: outputData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
        let code = status.flatMap { $0 > 0 ? $0 : nil }
        let exit = process.terminationStatus
        if exit == 45 { return nil }
        if exit == 7 { observed = nil }
        // swiftlint:disable:next optional_data_string_conversion
        let message = String(decoding: errorData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let requestError = exit == 0 || (exit == 63 && code != nil) ? nil :
            (exit == 28 ? "Request timed out" : (message.isEmpty ? "curl exited with code \(exit)" : message))
        let actualRule = observed.map { [$0.rule, $0.rulePayload].compactMap(\.self).joined(separator: ", ") }
        return RuleTestResult(
            match: self.match(rule: rule, connection: observed),
            rule: actualRule,
            chain: observed?.chains,
            statusCode: code,
            requestError: requestError)
    }
}
