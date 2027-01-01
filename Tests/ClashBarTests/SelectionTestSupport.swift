import AppKit
import Foundation
import Network
import XCTest
@testable import ClashBar

// v1.5 件L/F 测试共用支持：可路由的 URLProtocol 桩、模型装配与脚本化隧道探测器。

/// 按「方法＋路径」路由的 URLProtocol 桩：`handler` 决定每个请求的应答；
/// 全部请求被记录，供断言「哪些组被下发过改选」。
final class SelectionRouterURLProtocol: URLProtocol {
    /// 桩错误（在 URLSession 线程上被消费，须为 Sendable；测试方经此模拟超时等）。
    enum RouterError: Error, Sendable {
        case timeout
        case badServer
    }

    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) -> Result<(Int, Data), RouterError>)?
    private static let stateLock = NSLock()
    private nonisolated(unsafe) static var recorded: [RecordedRequest] = []

    struct RecordedRequest: Equatable {
        let method: String
        let path: String
        let body: String?
    }

    static func reset(_ handler: (@Sendable (URLRequest) -> Result<(Int, Data), RouterError>)? = nil) {
        self.stateLock.lock()
        self.recorded = []
        self.stateLock.unlock()
        Self.handler = handler
    }

    static func recordedRequests() -> [RecordedRequest] {
        self.stateLock.lock()
        defer { Self.stateLock.unlock() }
        return self.recorded
    }

    static func recorded(method: String, path: String) -> [RecordedRequest] {
        self.recordedRequests().filter { $0.method == method && $0.path == path }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"
        let body = self.request.httpBody.flatMap { String(data: $0, encoding: .utf8) }
        Self.stateLock.lock()
        Self.recorded.append(RecordedRequest(method: method, path: url.path, body: body))
        Self.stateLock.unlock()

        guard let handler = Self.handler else {
            client.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        switch handler(self.request) {
        case let .success((status, data)):
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"])!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client.urlProtocol(self, didLoad: data)
            client.urlProtocolDidFinishLoading(self)
        case .failure(.timeout):
            client.urlProtocol(self, didFailWithError: URLError(.timedOut))
        case .failure(.badServer):
            client.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
        }
    }
}

/// 脚本化隧道探测器（测试注入）：按序返回结果，并可选向调用方投递伪造证据。
final class ScriptedTunnelProber: TunnelProbing, @unchecked Sendable {
    private let lock = NSLock()
    private var outcomes: [TunnelProbeOutcome]
    private var evidenceQueue: [TunnelProbeEvidence?]
    private var probedRequests: [TunnelProbeRequest] = []

    init(outcomes: [TunnelProbeOutcome], evidence: [TunnelProbeEvidence?] = []) {
        self.outcomes = outcomes
        self.evidenceQueue = evidence
    }

    var requests: [TunnelProbeRequest] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.probedRequests
    }

    private func dequeueOutcome() -> TunnelProbeOutcome {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.outcomes.isEmpty ? .tunnelFailed : self.outcomes.removeFirst()
    }

    private func dequeueEvidence() -> TunnelProbeEvidence? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.evidenceQueue.isEmpty ? nil : self.evidenceQueue.removeFirst()
    }

    private func recordRequest(_ request: TunnelProbeRequest) {
        self.lock.lock()
        self.probedRequests.append(request)
        self.lock.unlock()
    }

    func probe(
        _ request: TunnelProbeRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> TunnelProbeOutcome
    {
        self.recordRequest(request)
        let outcome = self.dequeueOutcome()
        if let evidence = self.dequeueEvidence() {
            await duringTunnel(evidence)
        }
        return outcome
    }
}

/// 运行态内核替身（isRuntimeRunning＝true）。
final class RunningStubCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .running(pid: 4321) }
    var isRunning: Bool { true }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}
    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 4321)
    }

    func stop() {}
    func stopAsync() async {}
    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool { true }
    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 4321)
    }
}

@MainActor
enum SelectionTestSupport {
    /// 装配带路由桩与脚本化探测器的模型；config 目录内预置一个配置文件（手选账本挂它）。
    static func makeModel(
        tunnelProber: (any TunnelProbing)? = nil,
        core: (any MihomoControlling)? = nil) throws -> (model: AppViewModel, home: URL, configPath: String)
    {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let configPath = directories.configDirectoryURL.appendingPathComponent("sample.yaml").path
        let sampleYAML = """
        proxies:
          - name: node-a
            type: socks5
            server: 127.0.0.1
            port: 1080
        proxy-groups:
          - name: GOOGLE
            type: select
            proxies: [美国, 日本]
            default-selected: 日本
          - name: 国外AI
            type: select
            proxies: [美国AI, 日本AI]
          - name: Auto
            type: url-test
            proxies: [node-a]
        """
        try sampleYAML.data(using: .utf8)!.write(to: URL(fileURLWithPath: configPath))

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)

        let configManager = ConfigDirectoryManager(workingDirectoryManager: directories)
        let configService = ConfigService(
            configManager: configManager,
            configImportService: ConfigImportService())
        configService.setConfigDirectory(directories.configDirectoryURL)

        let dependencies = AppDependencies(
            processManager: core ?? RunningStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")),
            tunnelProber: tunnelProber ?? ScriptedTunnelProber(outcomes: [.businessSucceeded]))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return (model, home, configPath)
    }

    /// /proxies 应答 JSON（组名 → now/all/type/fixed/history）。
    nonisolated static func proxiesJSON(_ groups: [(
        name: String,
        type: String,
        now: String?,
        all: [String],
        fixed: String?,
        history: [Int]?)]) -> Data
    {
        var entries: [String] = []
        for group in groups {
            var fields = [
                "\"name\": \"\(group.name)\"",
                "\"type\": \"\(group.type)\"",
                "\"all\": [\(group.all.map { "\"\($0)\"" }.joined(separator: ", "))]",
            ]
            if let now = group.now { fields.append("\"now\": \"\(now)\"") }
            if let fixed = group.fixed { fields.append("\"fixed\": \"\(fixed)\"") }
            if let history = group.history {
                let historyEntries = history.map { "{\"delay\": \($0)}" }.joined(separator: ", ")
                fields.append("\"history\": [\(historyEntries)]")
            }
            entries.append("\"\(group.name)\": {\(fields.joined(separator: ", "))}")
        }
        return "{\"proxies\": {\(entries.joined(separator: ", "))}}".data(using: .utf8)!
    }

    /// 读取请求体（httpBody 为空时经 body stream 读取）。
    nonisolated static func requestBody(_ request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }

    /// 从 PUT /proxies/{G} 请求体提取目标（{"name": "B"}）。
    nonisolated static func switchTargetFromBody(_ request: URLRequest) -> String? {
        guard let data = requestBody(request),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return nil }
        return object["name"] as? String
    }

    /// 有状态组选择盒：PUT 后更新 now，供 /proxies 与单组详情应答使用。
    final class GroupSelectionState: @unchecked Sendable {
        private let lock = NSLock()
        private var nowByGroup: [String: String]

        init(groups: [(name: String, type: String, now: String?, all: [String])]) {
            var map: [String: String] = [:]
            for group in groups {
                if let now = group.now { map[group.name] = now }
            }
            self.nowByGroup = map
        }

        func now(for group: String) -> String? {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.nowByGroup[group]
        }

        func setNow(_ now: String, for group: String) {
            self.lock.lock()
            self.nowByGroup[group] = now
            self.lock.unlock()
        }
    }

    /// GET /proxies/{name} 的裸组对象 JSON。
    nonisolated static func bareGroupJSON(name: String, type: String, now: String?, all: [String]) -> Data {
        var fields = [
            "\"name\": \"\(name)\"",
            "\"type\": \"\(type)\"",
            "\"all\": [\(all.map { "\"\($0)\"" }.joined(separator: ", "))]",
        ]
        if let now { fields.append("\"now\": \"\(now)\"") }
        return "{\(fields.joined(separator: ", "))}".data(using: .utf8)!
    }

    /// /connections 应答 JSON（含隧道关联所需元数据）。
    nonisolated static func connectionsJSON(_ routes: [(
        id: String,
        chains: [String],
        sourcePort: Int?,
        host: String?,
        destinationPort: Int?,
        inboundName: String?,
        type: String?)]) -> Data
    {
        let objects = routes.map { route in
            var metadata = ["\"network\": \"tcp\""]
            if let sourcePort = route.sourcePort {
                metadata.append("\"sourceIP\": \"127.0.0.1\"")
                metadata.append("\"sourcePort\": \"\(sourcePort)\"")
            }
            if let host = route.host { metadata.append("\"host\": \"\(host)\"") }
            if let destinationPort = route
                .destinationPort { metadata.append("\"destinationPort\": \"\(destinationPort)\"") }
            if let inboundName = route.inboundName { metadata.append("\"inboundName\": \"\(inboundName)\"") }
            if let type = route.type { metadata.append("\"type\": \"\(type)\"") }
            let chains = route.chains.map { "\"\($0)\"" }.joined(separator: ", ")
            return "{\"id\": \"\(route.id)\", \"chains\": [\(chains)], \"metadata\": {\(metadata.joined(separator: ", "))}}"
        }
        return "{\"connections\": [\(objects.joined(separator: ", "))]}".data(using: .utf8)!
    }
}
