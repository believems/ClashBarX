import Foundation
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

/// 假进程：记录 launch/terminate 次数与配置内容；可注入启动失败。
final class FakeProbeProcess: RegionProbeCoreProcessControlling, @unchecked Sendable {
    private nonisolated(unsafe) static var nextPID: Int32 = 4300

    private let lock = NSLock()
    private let pid: Int32
    private var running = false
    var launchError: Error?
    private(set) var launchCount = 0
    private(set) var terminatedCount = 0
    private(set) var launchedConfigs: [String] = []

    init() {
        self.pid = Self.nextPID
        Self.nextPID += 1
    }

    func launch(binary: URL, configYAML: String, preflight: Bool) async throws {
        try self.lock.withLock {
            if let launchError = self.launchError { throw launchError }
            self.launchCount += 1
            self.launchedConfigs.append(configYAML)
            self.running = true
        }
    }

    var processIdentifier: Int32? {
        self.lock.withLock { self.running ? self.pid : nil }
    }

    var isRunning: Bool {
        self.lock.withLock { self.running }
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
            if let launchError = self.launchError {
                process.launchError = launchError
            } else if let failFrom = self.failFromProcessIndex, self.items.count >= failFrom {
                process.launchError = RegionProbeCoreProcessError.launchFailed
            }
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
