import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// v1.5 件L L2.2：隔离探测实例——蓝图 YAML 生成、端口规划、三态判定、会话编排
/// （成员读回不等于目标判不可判定、端口被抢换端口重试、耗尽报未知）、无特权进程
/// 生命周期与按身份清理残留。全部用替身（假进程、假控制器、假验证器、假端口检查）。
final class RegionExitProbeSessionTests: XCTestCase {
    private let fixedCredential = RegionProbeCredential(username: "fixeduser", password: "fixedpass")

    // MARK: - 配置生成

    /// 单成员组：use＋精确转义 filter＋empty-fallback: REJECT；节点名中的正则元字符被转义。
    func testComposerEscapesNodeNameInFilter() {
        let blueprint = self.makeBlueprint(nodeNames: ["Node.A (上海)"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("filter: '^Node\\.A \\(上海\\)$'"), yaml)
        XCTAssertTrue(yaml.contains("empty-fallback: REJECT"))
        XCTAssertTrue(yaml.contains("use: ['CBX-RP-snapshot']"))
        XCTAssertTrue(yaml.contains("hidden: true"))
    }

    /// YAML 单引号：节点名内嵌单引号加倍；凭据与 secret 同样单引号包裹。
    func testComposerSingleQuotesNamesAndCredentials() {
        let blueprint = self.makeBlueprint(nodeNames: ["It's"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("filter: '^It''s$'"), yaml)
        XCTAssertTrue(yaml.contains("username: 'fixeduser'"))
        XCTAssertTrue(yaml.contains("secret: 'fixed-secret'"))
    }

    /// 固定形态：无 TUN、无选择缓存、无局域网、无默认入站；控制器回环＋随机 secret；
    /// 监听 type mixed＋listen 127.0.0.1＋proxy 绑单成员组＋users；其他流量 MATCH,REJECT。
    func testComposerFixedShape() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1", "N2"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("tun:\n  enable: false"))
        XCTAssertTrue(yaml.contains("store-selected: false"))
        XCTAssertTrue(yaml.contains("allow-lan: false"))
        XCTAssertFalse(yaml.contains("mixed-port"))
        XCTAssertFalse(yaml.contains("socks-port"))
        XCTAssertTrue(yaml.contains("external-controller: '127.0.0.1:19000'"))
        XCTAssertTrue(yaml.contains("    type: mixed\n    listen: 127.0.0.1\n    port: 17920\n    proxy: 'CBX-RP-G0'"))
        XCTAssertTrue(yaml.contains("    users:\n      - username: 'fixeduser'"))
        XCTAssertTrue(yaml.hasSuffix("rules:\n  - MATCH,REJECT\n"))
        // JSON 对象串平铺进 inline payload。
        XCTAssertTrue(yaml.contains("    payload:\n      - {\"name\":\"N1\"}"))
    }

    /// 等价环境嵌入：DNS nameserver 与企业代理节点（dialer-proxy 引用可解析）。
    func testComposerEmbedsEnvironment() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["223.5.5.5", "8.8.8.8"]),
            corpProxy: RegionProbeCorpProxySummary(
                nodeName: "clashbarx-corp-forward-proxy",
                host: "proxy.corp.example",
                port: 8080,
                username: "u",
                password: "p"))
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: environment)
        XCTAssertTrue(yaml.contains("  enable: true"))
        XCTAssertTrue(yaml.contains("    - '223.5.5.5'"))
        XCTAssertTrue(yaml.contains("    - '8.8.8.8'"))
        XCTAssertTrue(yaml.contains("proxy-server-nameserver: ['system']"))
        XCTAssertTrue(yaml.contains("    'proxy.corp.example': 'system'"))
        XCTAssertTrue(yaml.contains("  - name: 'clashbarx-corp-forward-proxy'"))
        XCTAssertTrue(yaml.contains("    server: 'proxy.corp.example'"))
        XCTAssertTrue(yaml.contains("    port: 8080"))
        XCTAssertTrue(yaml.contains("    username: 'u'"))
    }

    /// 拿不到环境摘要：DNS 关闭（系统解析），无企业代理段。
    func testComposerWithoutEnvironmentDisablesDNS() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("dns:\n  enable: false"))
        XCTAssertFalse(yaml.contains("nameserver:"))
        XCTAssertFalse(yaml.contains("proxies:"))
        // inline 快照提供者仍在（成员来源与 DNS 环境无关）。
        XCTAssertTrue(yaml.contains("proxy-providers:"))
    }

    /// 逐监听随机凭据：两次生成不相等（生产生成器）。
    func testRandomCredentialGeneratorProducesDistinctCredentials() {
        let generator = RegionProbeRandomCredentialGenerator()
        let first = generator.makeListenerCredential()
        let second = generator.makeListenerCredential()
        XCTAssertNotEqual(first, second)
        XCTAssertNotEqual(first.password, second.password)
        XCTAssertFalse(first.password.isEmpty)
        XCTAssertNotEqual(generator.makeControllerSecret(), generator.makeControllerSecret())
        XCTAssertNotNil(first.proxyAuthorizationHeader)
    }

    /// 组名冲突：节点名撞默认前缀时换随机前缀。
    func testNameAllocatorEscapesCollision() {
        let names = RegionProbeNameAllocator.allocate(nodeNames: ["CBX-RP-G0", "普通节点"])
        XCTAssertNotEqual(names.provider, "CBX-RP-snapshot")
        XCTAssertEqual(names.groups.count, 2)
        XCTAssertFalse(names.groups.contains("CBX-RP-G0"))
        XCTAssertEqual(names.groups[1], names.listeners[1].replacingOccurrences(of: "L", with: "G"))
    }

    // MARK: - 纯逻辑判定

    func testListenerVerificationJudgeStates() {
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: 200),
            .verified)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 200, wrongAuth: 403, correctAuth: 200),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 200, correctAuth: 200),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: nil, wrongAuth: nil, correctAuth: nil),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: nil),
            .upstreamUnreachable)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: 502),
            .upstreamUnreachable)
    }

    func testPortPlannerHintOrderCursorAndExhaustion() {
        let window = RegionProbePortWindow(base: 17920, size: 8)
        // 提示优先：A 用提示 17925，B 从游标顺序扫描。
        let nodes = [
            RegionProbeTargetNode(name: "A", nodeJSON: "{}", identity: "id-a", portHint: 17925),
            RegionProbeTargetNode(name: "B", nodeJSON: "{}", identity: "id-b", portHint: 99),
        ]
        let assignment = RegionProbePortPlanner.plan(
            nodes: nodes,
            window: window,
            cursor: 17920,
            taken: [17920],
            isLocallyAvailable: { _ in true })
        XCTAssertEqual(assignment.ports["A"], 17925)
        XCTAssertEqual(assignment.ports["B"], 17921)
        XCTAssertTrue(assignment.exhaustedNodes.isEmpty)
        XCTAssertEqual(assignment.cursor, 17922)

        // 窗口耗尽：全部不可用 → 节点判耗尽。
        let exhausted = RegionProbePortPlanner.plan(
            nodes: nodes,
            window: window,
            cursor: 17920,
            taken: [],
            isLocallyAvailable: { _ in false })
        XCTAssertTrue(exhausted.ports.isEmpty)
        XCTAssertEqual(exhausted.exhaustedNodes, ["A", "B"])
    }

    // MARK: - 等价性评估

    func testEquivalenceAssessment() {
        // 拿不到摘要 → 不可证。
        XCTAssertFalse(RegionProbeEquivalence.assess(main: nil).isProven)
        // 摘要带回环 DNS → 不可证且不嵌入。
        let loopback = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["127.0.0.1"]),
            corpProxy: nil)
        let loopbackAssessment = RegionProbeEquivalence.assess(main: loopback)
        XCTAssertFalse(loopbackAssessment.isProven)
        XCTAssertNil(loopbackAssessment.embedded)
        // 企业代理主机为回环 → 不可证。
        let corpLoopback = RegionProbeEnvironmentSummary(
            dns: nil,
            corpProxy: RegionProbeCorpProxySummary(
                nodeName: "corp",
                host: "127.0.0.1",
                port: 1,
                username: nil,
                password: nil))
        XCTAssertFalse(RegionProbeEquivalence.assess(main: corpLoopback).isProven)
        // 摘要可用且比对通过 → 可证并嵌入。
        let main = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["223.5.5.5"]),
            corpProxy: nil)
        let ok = RegionProbeEquivalence.assess(main: main)
        XCTAssertTrue(ok.isProven)
        XCTAssertEqual(ok.embedded, main)
        // 注入比对判不等 → 不可证（嵌入仍为摘要本身）。
        let rejected = RegionProbeEquivalence.assess(
            main: main,
            judge: { _, _ in false })
        XCTAssertFalse(rejected.isProven)
    }

    // MARK: - 会话编排（替身）

    /// 就绪路径：读回恰为目标＋三态全符合 → ready；端口从基址顺序分配。
    func testSessionStartHappyPath() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 2)
        XCTAssertEqual(session.entries[0].port, 17920)
        XCTAssertEqual(session.entries[1].port, 17921)
        XCTAssertEqual(session.entries[0].credential, self.fixedCredential)
        XCTAssertEqual(session.portHints["id-NodeA"], 17920)
        XCTAssertTrue(session.isDialEnvironmentEquivalent)
        XCTAssertEqual(harness.processLog.totalLaunchCount, 1)
        XCTAssertTrue(harness.processLog.processes.allSatisfy { $0.terminatedCount == 0 })
        await session.close()
        XCTAssertEqual(harness.processLog.processes.first?.terminatedCount, 1)
    }

    /// 成员读回不等于目标 → 不可判定（重名不猜，重试无益）。
    func testSessionReadbackMismatchIsIndeterminable() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // NodeB 的组读回多出一个成员。
        harness.controller.membersByGroup["CBX-RP-G1"] = ["NodeB", "Intruder"]
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 1)
        XCTAssertEqual(session.entries.first?.nodeName, "NodeA")
        let bReport = session.nodeReports.first { $0.node.name == "NodeB" }
        XCTAssertEqual(bReport?.state, .indeterminable)
        await session.close()
    }

    /// 批内重名与内置策略名 → 不可判定。
    func testSessionDuplicateAndBuiltinNamesAreIndeterminable() async throws {
        let nodes = [
            RegionProbeTargetNode(name: "Same", nodeJSON: "{}", identity: "id-1"),
            RegionProbeTargetNode(name: "Same", nodeJSON: "{}", identity: "id-2"),
            RegionProbeTargetNode(name: "DIRECT", nodeJSON: "{}", identity: "id-3"),
        ]
        let harness = self.makeHarness(nodeNames: [])
        let session = try await RegionExitProbeSession.start(
            nodes: nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.filter { $0.state == .indeterminable }.count, 3)
        XCTAssertEqual(harness.processLog.totalLaunchCount, 0)
        await session.close()
    }

    /// 端口被抢：换端口重试（重建进程），已验证节点保留端口并复验。
    func testSessionPortStolenRetriesWithNewPort() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // 17920 是 NodeA 的首 allocation：表现为外部占用者（无凭据也 200）。
        harness.verifier.foreignPorts = [17920]
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 2)
        let entryA = session.entries.first { $0.nodeName == "NodeA" }
        XCTAssertEqual(entryA?.port, 17922)
        XCTAssertEqual(session.entries.first { $0.nodeName == "NodeB" }?.port, 17921)
        // 换端口重试＝销毁重建：两次 launch，第一次进程被 terminate。
        XCTAssertEqual(harness.processLog.totalLaunchCount, 2)
        XCTAssertEqual(harness.processLog.processes.first?.terminatedCount, 1)
        await session.close()
    }

    /// 轮数耗尽仍无法验证归属 → 端口冲突未知。
    func testSessionPortConflictAfterRoundsExhausted() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.verifier.allForeign = true
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.portConflict))
        XCTAssertEqual(harness.processLog.totalLaunchCount, 3)
        await session.close()
    }

    /// 窗口内无可用端口 → 端口耗尽未知，不起核。
    func testSessionPortExhaustedReportsUnknownWithoutLaunch() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.portChecker.allUnavailable = true
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.portExhausted))
        XCTAssertEqual(harness.processLog.totalLaunchCount, 0)
        await session.close()
    }

    /// 进程启动失败 → 全部未知（startupFailed），不影响主核。
    func testSessionLaunchFailureReportsUnknown() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.processLog.launchError = RegionProbeCoreProcessError.launchFailed
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.startupFailed))
        await session.close()
    }

    /// 控制器不就绪 → 全部未知（startupFailed）。
    func testSessionControllerNotReadyReportsUnknown() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.controller.versionResult = nil
        var options = RegionProbeSessionOptions()
        options.controllerReadyTimeout = 0.2
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies,
            options: options)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.startupFailed))
        await session.close()
    }

    /// 主核摘要拿不到 → 等价性不可证（会话照常起，核验层判未知）。
    func testSessionEnvironmentUnavailableIsNotEquivalent() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: nil,
            dependencies: harness.dependencies)
        XCTAssertFalse(session.isDialEnvironmentEquivalent)
        XCTAssertEqual(session.entries.count, 1)
        await session.close()
    }

    // MARK: - 无特权进程生命周期（真实文件系统＋脚本二进制）

    /// 复制副本、目录登记与 terminate 回收：进程登记表进出成对，临时目录删除。
    func testCoreProcessLifecycleWithScriptBinary() async throws {
        let script = try self.makeSleepScript()
        let process = RegionProbeCoreProcess()
        try await process.launch(
            binary: script,
            configYAML: "mode: rule\nrules:\n  - MATCH,REJECT\n",
            preflight: false)
        let pid = try XCTUnwrap(process.processIdentifier)
        XCTAssertTrue(process.isRunning)
        XCTAssertTrue(ServiceDirectSession.liveSessionProcessIdentifiers().contains(pid))
        // 身份文件在目录内（按身份清理的依据）。
        let directories = self.probeDirectories()
        XCTAssertEqual(directories.count, 1)

        await process.terminate()
        XCTAssertFalse(process.isRunning)
        XCTAssertNil(process.processIdentifier)
        XCTAssertFalse(ServiceDirectSession.liveSessionProcessIdentifiers().contains(pid))
        XCTAssertTrue(self.probeDirectories().isEmpty, "terminate 后临时目录应删除")
    }

    /// 按身份清理残留：存活且可执行文件位于目录内 → 终止＋删目录；已死亡 → 删目录；
    /// pid 复用（可执行文件不在目录内）→ 不动；受保护在册进程 → 跳过。
    func testOrphanCleanerScenarios() async throws {
        let script = try self.makeSleepScript()
        let workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("orphan-clean-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workDirectory) }

        // 1) 存活且 ours（快照返回目录内可执行文件）→ 终止＋删除。
        let owned = RegionProbeCoreProcess()
        try await owned.launch(binary: script, configYAML: "mode: rule\n", preflight: false)
        let ownedPID = try XCTUnwrap(owned.processIdentifier)
        // 模拟登记表丢失（应用崩溃后进程仍在跑）。
        ServiceDirectSession.untrackLiveSession(pid: ownedPID)
        let ownedDirectory = try XCTUnwrap(self.probeDirectories().first)

        // 2) 已死亡 pid 的目录（直接建在临时根：清理只扫描一层）。
        let deadDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(RegionProbeCoreProcess.directoryPrefix + "dead-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: deadDirectory, withIntermediateDirectories: true)
        let deadPID: Int32 = 99999
        let deadIdentity = #"{"pid":\#(deadPID)}"#
        try deadIdentity.data(using: .utf8)?
            .write(to: deadDirectory.appendingPathComponent(RegionProbeCoreProcess.identityFileName))

        // 3) pid 复用：目录指向当前测试进程（可执行文件不在该目录内）。
        let recycledDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(RegionProbeCoreProcess.directoryPrefix + "recycled-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: recycledDirectory, withIntermediateDirectories: true)
        let recycledIdentity = #"{"pid":\#(ProcessInfo.processInfo.processIdentifier)}"#
        try recycledIdentity.data(using: .utf8)?
            .write(to: recycledDirectory.appendingPathComponent(RegionProbeCoreProcess.identityFileName))

        addTeardownBlock {
            try? FileManager.default.removeItem(at: deadDirectory)
            try? FileManager.default.removeItem(at: recycledDirectory)
        }
        let outcome = await RegionProbeOrphanCleaner.clean(RegionProbeOrphanCleaner.Scan(
            directory: FileManager.default.temporaryDirectory,
            protectedPids: [],
            processSnapshot: { pid in
                guard pid == ownedPID else {
                    return CoreProcessInfo(
                        pid: pid,
                        startTime: 0,
                        executablePath: "/usr/bin/xctest",
                        uid: 501)
                }
                return CoreProcessInfo(
                    pid: pid,
                    startTime: 0,
                    executablePath: ownedDirectory.appendingPathComponent("mihomo").path,
                    uid: 501)
            },
            isProcessRunning: { pid in
                pid == ownedPID ? owned.isRunning : pid == deadPID ? false : true
            }))

        XCTAssertTrue(outcome.terminatedProcessIdentifiers.contains(ownedPID), "\(outcome)")
        XCTAssertFalse(owned.isRunning)
        XCTAssertFalse(FileManager.default.fileExists(atPath: ownedDirectory.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: deadDirectory.path))
        XCTAssertTrue(outcome.removedDirectories.contains(deadDirectory.lastPathComponent))
        // pid 复用目录不动。
        XCTAssertTrue(FileManager.default.fileExists(atPath: recycledDirectory.path))
    }

    // MARK: - 辅助

    private func makeBlueprint(nodeNames: [String]) -> RegionExitProbeBlueprint {
        RegionExitProbeBlueprint(
            controllerPort: 19000,
            controllerSecret: "fixed-secret",
            providerName: "CBX-RP-snapshot",
            nodes: nodeNames.enumerated().map { index, name in
                RegionProbeBlueprintNode(
                    nodeName: name,
                    nodeJSON: #"{"name":"\#(name)"}"#,
                    identity: "id-\(name)",
                    groupName: "CBX-RP-G\(index)",
                    listenerName: "CBX-RP-L\(index)",
                    port: 17920 + index,
                    credential: self.fixedCredential)
            })
    }

    private func makeHarness(nodeNames: [String]) -> RegionProbeHarness {
        RegionProbeHarness(
            nodeNames: nodeNames,
            fixedCredential: self.fixedCredential)
    }

    private func makeSleepScript() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-script-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let script = directory.appendingPathComponent("slow.sh")
        try "#!/bin/sh\nsleep 30\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    private func probeDirectories() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: FileManager.default.temporaryDirectory,
            includingPropertiesForKeys: nil))?
            .filter { $0.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) } ?? []
    }
}
