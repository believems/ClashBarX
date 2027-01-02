import Darwin
import Foundation
import Network
import ProxyHelperShared
import XCTest
@testable import ClashBar

// 件L L2.2 探测会话与调度共用的替身（测试 target 内共享）。

/// 会话测试替身集合：假进程工厂、假控制器、假三态验证器、假端口检查。
final class RegionProbeHarness {
    let nodes: [RegionProbeTargetNode]
    /// 完备且无回环的合成主核摘要（DNS 示例值用文档段地址，M-13）。
    let environment = RegionProbeEnvironmentSummary(
        dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["192.0.2.53"]),
        corpProxy: .absent)
    let processLog: FakeProcessLog
    let controller: FakeProbeController
    let verifier: FakeListenerVerifier
    let portChecker = FakePortChecker()
    let dependencies: RegionProbeSessionDependencies

    /// deriveControllerFromConfig：控制器全部应答从实际提交的配置推导
    /// （多批场景组名按批内索引重排，显式映射不再适用）。
    init(
        nodeNames: [String],
        fixedCredential: RegionProbeCredential,
        deriveControllerFromConfig: Bool = false)
    {
        self.nodes = nodeNames.map { name in
            RegionProbeTargetNode(
                name: name,
                nodeJSON: #"{"name":"\#(name)","type":"http","server":"127.0.0.1","port":18080}"#,
                identity: "id-\(name)")
        }
        let processLog = FakeProcessLog()
        self.processLog = processLog
        let controller = FakeProbeController(
            nodeNames: deriveControllerFromConfig ? [] : nodeNames,
            configProvider: {
                processLog.processes.last?.launchedConfigs.last
            })
        self.controller = controller
        let verifier = FakeListenerVerifier(correctCredential: fixedCredential)
        self.verifier = verifier
        self.dependencies = RegionProbeSessionDependencies(
            makeProcess: { processLog.make() },
            makeController: { _, _ in controller },
            listenerVerifier: verifier,
            portChecker: self.portChecker,
            credentialGenerator: FixedCredentialGenerator(credential: fixedCredential),
            equivalenceJudge: nil,
            allocateControllerPort: { 19000 })
    }
}

/// 假进程：记录 launch/terminate 次数与配置内容；可注入启动失败与 geodata 供给。
final class FakeProbeProcess: RegionProbeCoreProcessControlling, @unchecked Sendable {
    private nonisolated(unsafe) static var nextPID: Int32 = 4300

    private let lock = NSLock()
    private let pid: Int32
    private var running = false
    var launchError: Error?
    /// geodata 供给应答（缺省空＝主核目录无 geodata）。
    var geodataSupply = RegionProbeGeodataSupply()
    private(set) var launchCount = 0
    private(set) var terminatedCount = 0
    private(set) var launchedConfigs: [String] = []
    private(set) var geodataDirectories: [URL?] = []
    /// r19 B39②③：运行日志 warning／error 行应答（拨号错误归类与落盘脱敏测试注入）。
    var warningErrorLogLines: [String] = []

    init() {
        self.pid = Self.nextPID
        Self.nextPID += 1
    }

    func launch(
        binary: URL,
        configYAML: String,
        preflight: Bool,
        geodataDirectory: URL?) async throws -> RegionProbeGeodataSupply
    {
        try self.lock.withLock {
            if let launchError = self.launchError { throw launchError }
            self.launchCount += 1
            self.launchedConfigs.append(configYAML)
            self.geodataDirectories.append(geodataDirectory)
            self.running = true
            return self.geodataSupply
        }
    }

    var processIdentifier: Int32? {
        self.lock.withLock { self.running ? self.pid : nil }
    }

    var isRunning: Bool {
        self.lock.withLock { self.running }
    }

    func readWarningErrorLogLines() -> [String] {
        self.lock.withLock { self.warningErrorLogLines }
    }

    func terminate() async {
        self.lock.withLock {
            self.terminatedCount += 1
            self.running = false
        }
    }
}

/// 假进程工厂（会话换端口重试时会重建进程）。
final class FakeProcessLog: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [FakeProbeProcess] = []
    var launchError: Error?
    /// geodata 供给应答（缺省空＝主核目录无 geodata）。
    var geodataSupply = RegionProbeGeodataSupply()
    /// r19 B39②③：注入运行日志 warning／error 行（每个新假进程都携带）。
    var warningErrorLogLines: [String] = []

    /// 从第 N 个进程（0 基）起注入启动失败（I-1：重试轮起核失败）。
    var failFromProcessIndex: Int?

    var totalLaunchCount: Int {
        self.lock.withLock { self.items.reduce(0) { $0 + $1.launchCount } }
    }

    var processes: [FakeProbeProcess] {
        self.lock.withLock { self.items }
    }

    func make() -> FakeProbeProcess {
        self.lock.withLock {
            let process = FakeProbeProcess()
            process.warningErrorLogLines = self.warningErrorLogLines
            if let launchError = self.launchError {
                process.launchError = launchError
            } else if let failFrom = self.failFromProcessIndex, self.items.count >= failFrom {
                process.launchError = RegionProbeCoreProcessError.launchFailed
            }
            process.geodataSupply = self.geodataSupply
            self.items.append(process)
            return process
        }
    }
}

/// 假控制器：优先按显式配置应答；否则从最近一次提交的配置解析该组 filter 的目标
/// （模拟内核按 filter 匹配成员；会话内组名按批内索引分配，须按实际配置应答）。
/// versionResult 为 nil 时模拟不就绪。
final class FakeProbeController: RegionProbeControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var members: [String: [String]] = [:]
    private let configProvider: @Sendable () -> String?
    var versionResult: String? = "v-test"

    init(nodeNames: [String], configProvider: @escaping @Sendable () -> String? = { nil }) {
        for (index, name) in nodeNames.enumerated() {
            self.members["CBX-RP-G\(index)"] = [name]
        }
        self.configProvider = configProvider
    }

    var membersByGroup: [String: [String]] {
        get { self.lock.withLock { self.members } }
        set { self.lock.withLock { self.members = newValue } }
    }

    func version() async throws -> String {
        guard let version = self.lock.withLock({ self.versionResult }) else {
            throw URLError(.timedOut)
        }
        return version
    }

    func groupMembers(_ groupName: String) async throws -> [String]? {
        if let configured = self.lock.withLock({ self.members[groupName] }) { return configured }
        guard let config = self.configProvider() else { return nil }
        return Self.filterTarget(in: config, group: groupName).map { [$0] }
    }

    /// 简化解析：组段 `- name: '<group>'` 后的 `filter: '^<目标>$'`。
    static func filterTarget(in config: String, group: String) -> String? {
        var inGroup = false
        for rawLine in config.split(separator: "\n") {
            let line = String(rawLine)
            if line.hasPrefix("  - name: ") {
                inGroup = line.hasSuffix("NQ\(group)NQ".replacingOccurrences(of: "NQ", with: "'"))
                continue
            }
            if inGroup, line.hasPrefix("    filter: ") {
                var value = String(line.dropFirst("    filter: ".count))
                value = value.trimmingCharacters(in: CharacterSet(charactersIn: "'"))
                if value.hasPrefix("^"), value.hasSuffix("$") {
                    let inner = String(value.dropFirst().dropLast())
                    return inner.replacingOccurrences(of: "\\", with: "")
                }
            }
        }
        return nil
    }
}

/// 假三态验证器：默认按会话语义应答（nil→407、错凭据→403、正确凭据→200）；
/// foreignPorts 模拟端口被外部进程占用（任何 CONNECT 都 200，与凭据无关）；
/// delay 模拟慢监听（驱动取消路径，I-7）；correctAuthRequestCount 记录正确凭据
/// 探测次数（I-2：等价性不可证时不得发起）。
final class FakeListenerVerifier: RegionProbeListenerVerifying, @unchecked Sendable {
    private let lock = NSLock()
    private let correctAuthorization: String?
    var foreignPorts: Set<Int> = []
    var allForeign = false
    var delay: TimeInterval = 0
    private var correctAuthRequests = 0

    init(correctCredential: RegionProbeCredential?) {
        self.correctAuthorization = correctCredential?.proxyAuthorizationHeader
    }

    var correctAuthRequestCount: Int {
        self.lock.withLock { self.correctAuthRequests }
    }

    func connectStatusCode(
        port: Int,
        authorization: String?,
        target: String,
        timeout: TimeInterval) async -> Int?
    {
        if self.delay > 0 {
            try? await Task.sleep(for: .seconds(self.delay))
        }
        if self.lock.withLock({ self.allForeign || self.foreignPorts.contains(port) }) {
            return 200
        }
        if authorization == nil { return 407 }
        if authorization == RegionExitProbeSession.wrongAuthorizationHeader { return 403 }
        if authorization == self.correctAuthorization {
            self.lock.withLock { self.correctAuthRequests += 1 }
            return 200
        }
        return 403
    }
}

/// 假端口检查（类：避免结构体拷贝导致测试期改动不影响已捕获引用）。
final class FakePortChecker: RegionProbePortChecking, @unchecked Sendable {
    private let lock = NSLock()
    var allUnavailable = false
    var unavailable: Set<Int> = []

    func isLocallyAvailable(_ port: Int) -> Bool {
        self.lock.withLock { !self.allUnavailable && !self.unavailable.contains(port) }
    }
}

/// 固定凭据生成（替身）。
struct FixedCredentialGenerator: RegionProbeCredentialGenerating {
    let credential: RegionProbeCredential

    func makeListenerCredential() -> RegionProbeCredential {
        self.credential
    }

    func makeControllerSecret() -> String {
        "fixed-secret"
    }
}

// MARK: - 回环网络基建与替身（集成与系统行为测试共享）

/// v1.5 件L L2.3d：真实内核集成测试的内核来源。环境变量 CLASHBARX_TEST_MIHOMO 覆盖，
/// 默认指向无特权副本 /private/tmp/cbx-mihomo-unpriv/mihomo——不读生产二进制
/// （~/.config/clashbarx 下的托管内核属生产数据，测试不得触碰）。
enum RealCoreKernelSource {
    static let defaultUnprivilegedPath = "/private/tmp/cbx-mihomo-unpriv/mihomo"

    static func kernelURL() -> URL? {
        let override = ProcessInfo.processInfo.environment["CLASHBARX_TEST_MIHOMO"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let path = (override?.isEmpty == false ? override : nil) ?? Self.defaultUnprivilegedPath
        let url = URL(fileURLWithPath: path)
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }
}

/// 回环测试基建：自选端口、就绪探测、仅回环监听复核（lsof）。
enum LoopbackTestSupport {
    static func freeLoopbackPorts(from base: Int, count: Int) throws -> [Int] {
        var found: [Int] = []
        var port = base
        while found.count < count, port < 65535 {
            let fd = socket(AF_INET, SOCK_STREAM, 0)
            guard fd >= 0 else { throw POSIXError(.EIO) }
            defer { Darwin.close(fd) }
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = UInt16(port).bigEndian
            address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
            let bound = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if bound == 0 { found.append(port) }
            port += 1
        }
        guard found.count == count else { throw POSIXError(.EADDRINUSE) }
        return found
    }

    static func waitForTCP(port: Int, timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let fd = socket(AF_INET, SOCK_STREAM, 0)
            defer { Darwin.close(fd) }
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = UInt16(port).bigEndian
            address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if connected == 0 { return }
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(50))
        }
        throw URLError(.timedOut)
    }

    /// lsof 复核端口只回环监听（无通配绑定）。
    static func assertBindsLoopbackOnly(port: Int) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        process.arguments = ["-nP", "-iTCP:\(port)", "-sTCP:LISTEN"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        XCTAssertTrue(
            output.contains("127.0.0.1:\(port)"),
            "mock must listen on 127.0.0.1 only, lsof: \(output)")
        XCTAssertFalse(output.contains("*:"), "wildcard binding is not allowed, lsof: \(output)")
    }
}

/// CONNECT 请求头记录器：事件驱动——收到即用 continuation 唤醒等待者。NSLock 盒子。
final class ConnectHeadRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var heads: [String] = []
    private var waiters: [CheckedContinuation<String?, Never>] = []

    var connectHeads: [String] {
        self.lock.withLock { self.heads }
    }

    func record(_ head: String) {
        let waiter: CheckedContinuation<String?, Never>? = self.lock.withLock {
            self.heads.append(head)
            return self.waiters.isEmpty ? nil : self.waiters.removeFirst()
        }
        waiter?.resume(returning: head)
    }

    /// 事件驱动等待首个 CONNECT 头：到达即返回（无轮询）；超时返回 nil 仅作诊断兜底。
    func awaitFirstHead(timeout: TimeInterval) async -> String? {
        if let head = self.lock.withLock({ self.heads.first }) { return head }
        return await withTaskGroup(of: String?.self) { group -> String? in
            group.addTask {
                await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
                    self.enqueueWaiter(continuation)
                }
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(timeout))
                self.failWaiters()
                return nil
            }
            let result = await group.next() ?? nil
            group.cancelAll()
            if let result { return result }
            return self.lock.withLock { self.heads.first }
        }
    }

    private func enqueueWaiter(_ continuation: CheckedContinuation<String?, Never>) {
        let alreadySatisfied: Bool = self.lock.withLock {
            if let first = self.heads.first {
                continuation.resume(returning: first)
                return true
            }
            self.waiters.append(continuation)
            return false
        }
        _ = alreadySatisfied
    }

    /// 超时兜底：唤醒全部等待者（nil）。
    private func failWaiters() {
        let drained: [CheckedContinuation<String?, Never>] = self.lock.withLock {
            let waiters = self.waiters
            self.waiters = []
            return waiters
        }
        for continuation in drained {
            continuation.resume(returning: nil)
        }
    }
}

/// 回环 HTTP 代理（模拟订阅节点上游）：CONNECT 按目标回环中继并记录请求头；代理
/// 形态（绝对 URI）请求转发给目标。仅绑定 127.0.0.1、只收回环目标（沙箱绝不外联）。
final class MockLoopbackHTTPProxy: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.clashbarx.test.mock-proxy")
    private let listener: NWListener
    private let port: Int
    /// CONNECT 请求头记录（https 凭据头转发实测）。
    let recorder = ConnectHeadRecorder()

    init(port: Int) throws {
        self.port = port
        guard let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else {
            throw URLError(.badURL)
        }
        // 仅绑定 127.0.0.1（不占通配地址，外机不可见）。
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: endpoint)
        self.listener = try NWListener(using: parameters)
        self.listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return }
            connection.start(queue: self.queue)
            MockProxyRelay(client: connection, queue: self.queue, recorder: self.recorder).start()
        }
        self.listener.start(queue: self.queue)
    }

    var listeningPort: Int { self.port }

    func stop() {
        self.listener.cancel()
    }
}

/// 单连接的代理中继：CONNECT 握手后双向透传；绝对 URI 请求转发。
final class MockProxyRelay: @unchecked Sendable {
    private let client: NWConnection
    private let queue: DispatchQueue
    private let recorder: ConnectHeadRecorder
    private var handshakeBuffer = Data()

    init(client: NWConnection, queue: DispatchQueue, recorder: ConnectHeadRecorder) {
        self.client = client
        self.queue = queue
        self.recorder = recorder
    }

    func start() {
        self.receiveHandshake()
    }

    private func receiveHandshake() {
        self.client.receive(minimumIncompleteLength: 1, maximumLength: 16384) { data, _, isComplete, error in
            if let data { self.handshakeBuffer.append(data) }
            if let range = self.handshakeBuffer.range(of: Data("\r\n\r\n".utf8)) {
                let head = String(decoding: self.handshakeBuffer[..<range.lowerBound], as: UTF8.self)
                let rest = Data(self.handshakeBuffer[range.upperBound...])
                self.handle(head: head, rest: rest)
                return
            }
            if error != nil || isComplete {
                self.client.cancel()
                return
            }
            self.receiveHandshake()
        }
    }

    private func handle(head: String, rest: Data) {
        let firstLine = head.split(separator: "\r\n").first.map(String.init) ?? ""
        let target: String
        if firstLine.hasPrefix("CONNECT ") {
            self.recorder.record(head)
            target = String(firstLine.dropFirst("CONNECT ".count).split(separator: " ").first ?? "")
        } else if firstLine.contains(" http://") {
            // 代理形态：GET http://host:port/path → 目标取 URI 的 host:port。
            let uri = firstLine.split(separator: " ").dropFirst().first.map(String.init) ?? ""
            target = String(uri.dropFirst("http://".count).split(separator: "/").first ?? "")
        } else {
            self.client.cancel()
            return
        }
        let parts = target.split(separator: ":")
        guard parts.count == 2, let host = parts.first, let port = UInt16(parts.last ?? ""),
              let upstreamPort = NWEndpoint.Port(rawValue: port)
        else {
            self.client.cancel()
            return
        }
        // 模拟中继只接受回环目标（沙箱绝不触外网）。
        guard ["127.0.0.1", "::1", "localhost"].contains(String(host)) else {
            self.client.cancel()
            return
        }
        let upstream = NWConnection(
            to: .hostPort(host: NWEndpoint.Host(String(host)), port: upstreamPort),
            using: .tcp)
        upstream.stateUpdateHandler = { state in
            switch state {
            case .ready:
                if firstLine.hasPrefix("CONNECT ") {
                    self.client.send(
                        content: Data("HTTP/1.1 200 Connection established\r\n\r\n".utf8),
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in
                            self.relay(from: self.client, to: upstream)
                            self.relay(from: upstream, to: self.client)
                        })
                } else {
                    // 转发请求（改写为源形式）并双向中继。
                    let rewritten = head.replacingOccurrences(
                        of: firstLine,
                        with: firstLine.replacingOccurrences(of: " http://\(target)", with: ""))
                    var outbound = Data(rewritten.utf8)
                    outbound.append(Data("\r\n\r\n".utf8))
                    outbound.append(rest)
                    upstream.send(
                        content: outbound,
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in
                            self.relay(from: self.client, to: upstream)
                            self.relay(from: upstream, to: self.client)
                        })
                }
            case .failed, .cancelled:
                self.client.cancel()
            default:
                break
            }
        }
        upstream.start(queue: self.queue)
    }

    private func relay(from: NWConnection, to: NWConnection) {
        from.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
            if let data, !data.isEmpty {
                to.send(
                    content: data,
                    contentContext: .defaultMessage,
                    isComplete: true,
                    completion: .contentProcessed { _ in })
            }
            if error == nil, !isComplete {
                self.relay(from: from, to: to)
            } else {
                from.cancel()
                to.cancel()
            }
        }
    }
}
