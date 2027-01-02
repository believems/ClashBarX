import Darwin
import Foundation
import Network
import XCTest
@testable import ClashBar

/// v1.5 件L L2.2 隔离探测集成验证（默认跳过；仅 `CLASHBARX_REAL_CORE_TESTS=1` 运行）。
/// 用本机内核的**无特权副本**＋回环模拟节点验证：`-t` 通过、实例启动、单成员组读回、
/// 监听认证三态（407／403／200）、经监听 CONNECT 到达回环模拟上游、GLOBAL 里的探测组
/// 只存在于隔离实例（主核不受影响）、异常退出（kill -9）后无残留进程与监听、按身份
/// 清理残留目录。全程只绑定 127.0.0.1（lsof 复核仅回环监听）；端口整段避开生产
/// 窗口（17920 起 512 个，止于 18431）：探测监听 18500 起、模拟上游 18600 起、
/// 控制器 18700 起，不触碰生产内核与控制器。模拟中继仅回环绑定且只收回环目标
/// （M-2）；https CONNECT 凭据头转发实测在 RegionExitProbeConnectHeaderSystemTests
/// （验证系统网络库行为，默认运行）。
final class RegionExitProbeIntegrationTests: XCTestCase {
    private var mockProxy: MockLoopbackHTTPProxy!
    private var echoOrigin: MockLoopbackEchoOrigin!
    private var dnsMock: MockLoopbackUDPDNS!

    override func tearDown() {
        self.mockProxy?.stop()
        self.echoOrigin?.stop()
        self.dnsMock?.stop()
        self.mockProxy = nil
        self.echoOrigin = nil
        self.dnsMock = nil
        super.tearDown()
    }

    func testIsolatedProbeSessionAgainstRealKernel() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        // v1.5 件L L2.3d：内核来源经测试基建取无特权副本（CLASHBARX_TEST_MIHOMO 可覆盖），
        // 不读生产二进制。
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 回环模拟上游与回显源（端口从 18600 起；均只绑 127.0.0.1，见 M-2/M-3）。
        let ports = try LoopbackTestSupport.freeLoopbackPorts(from: 18600, count: 2)
        self.echoOrigin = try MockLoopbackEchoOrigin(port: ports[0], marker: "origin-marker")
        self.mockProxy = try MockLoopbackHTTPProxy(port: ports[1])
        try await LoopbackTestSupport.waitForTCP(port: ports[0])
        try await LoopbackTestSupport.waitForTCP(port: ports[1])

        let nodes = [
            RegionProbeTargetNode(
                name: "SandboxNodeA",
                nodeJSON: #"{"name":"SandboxNodeA","type":"http","server":"127.0.0.1","port":\#(ports[1])}"#,
                identity: "sandbox-id-a"),
            RegionProbeTargetNode(
                name: "SandboxNodeB",
                nodeJSON: #"{"name":"SandboxNodeB","type":"http","server":"127.0.0.1","port":\#(ports[1])}"#,
                identity: "sandbox-id-b"),
        ]

        // I-2：合成完备环境（文档段 DNS＋无前置代理）——等价性可证，correctAuth 探测执行。
        let syntheticEnvironment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["192.0.2.53"]),
            corpProxy: .absent)

        // 1) `-t` 通过（与运行同 -d；r11：不同 -d 会假阳性／假阴性）。两种形态都验：
        //    基础形态（仅 nameserver 列表）与「带列表＋按域策略」形态（生产注入器
        //    同形全量形态，另含企业代理节点）。
        let testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-region-probe-t-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: testDirectory) }
        let makeBlueprint = { (controllerPort: Int) in
            RegionExitProbeBlueprint(
                controllerPort: controllerPort,
                controllerSecret: "integration-secret",
                providerName: "CBX-RP-snapshot",
                nodes: nodes.enumerated().map { index, node in
                    RegionProbeBlueprintNode(
                        nodeName: node.name,
                        nodeJSON: node.nodeJSON,
                        identity: node.identity,
                        groupName: "CBX-RP-G\(index)",
                        listenerName: "CBX-RP-L\(index)",
                        port: 18500 + index,
                        credential: RegionProbeCredential(username: "integration-user", password: "integration-pass"))
                })
        }
        let configYAML = try RegionExitProbeConfigComposer.compose(
            blueprint: makeBlueprint(LoopbackTestSupport.freeLoopbackPorts(from: 18700, count: 1)[0]),
            environment: syntheticEnvironment)
        let configURL = testDirectory.appendingPathComponent("config.yaml")
        try configYAML.data(using: .utf8)?.write(to: configURL)
        let testExit = try Self.runProcess(
            executable: kernelHome,
            arguments: ["-t", "-f", configURL.path, "-d", testDirectory.path])
        XCTAssertEqual(testExit, 0, "mihomo -t should accept the probe config")

        // 1b) 「带列表＋按域策略」形态：proxy-server 通道列表＋两个按域策略（合并
        //     主核既有条目与企业代理域名导向 system，值按地址列表形态复刻）＋企业
        //     代理节点，同样过 `-t`。l4-probe-dns：按域策略混入 rule-set: 键（BOSS 主核
        //     配置形态）——探测实例不含 rule-providers，须剔除（geosite: 与普通域名键保留）。
        let policyEnvironment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: ["198.51.100.53"],
                nameserverPolicy: [
                    "existing.example": ["198.51.100.53"],
                    "rule-set:ai": ["rcode://success"],
                    // I1（复验）：mihomo 对前缀大小写不敏感，`Rule-Set:` 变体同样剔除。
                    "Rule-Set:AI": ["rcode://success"],
                ],
                proxyServerNameserverPolicy: [
                    "corp-proxy.test": ["system"],
                    "rule-set:download,safe,google,media,proxy-lite": ["192.0.2.53"],
                ]),
            corpProxy: .active(RegionProbeCorpProxySummary(
                nodeName: "clashbarx-corp-forward-proxy",
                host: "corp-proxy.test",
                port: 8080,
                username: "u",
                password: "p")))
        let policyComposition = try RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: makeBlueprint(LoopbackTestSupport.freeLoopbackPorts(from: 18700, count: 1)[0]),
            environment: policyEnvironment)
        let policyYAML = policyComposition.yaml
        XCTAssertEqual(policyComposition.droppedRuleSetPolicyKeyCount, 3, "三个 rule-set: 键（含大小写变体）须剔除")
        XCTAssertFalse(policyYAML.lowercased().contains("rule-set:"), "产出配置不得残留 rule-set: 策略键（含大小写变体）")
        // 形态自检：通道列表与按域策略确实写入（防静默丢弃导致 -t 空转）。
        XCTAssertTrue(policyYAML.contains("  proxy-server-nameserver:\n    - '198.51.100.53'"))
        XCTAssertTrue(policyYAML.contains("  nameserver-policy:"))
        XCTAssertTrue(policyYAML.contains("    'existing.example':\n      - '198.51.100.53'"))
        XCTAssertTrue(policyYAML.contains("  proxy-server-nameserver-policy:"))
        XCTAssertTrue(policyYAML.contains("    'corp-proxy.test':\n      - 'system'"))
        let policyURL = testDirectory.appendingPathComponent("config-policy.yaml")
        try policyYAML.data(using: .utf8)?.write(to: policyURL)
        let policyExit = try Self.runProcess(
            executable: kernelHome,
            arguments: ["-t", "-f", policyURL.path, "-d", testDirectory.path])
        XCTAssertEqual(policyExit, 0, "mihomo -t should accept the policy-form probe config")

        // 1c) 「按域策略值为地址列表」形态（l4-envsummary：主核列表写法如实复刻）：
        //     单元素列表、多元素列表与空列表（显式流式空序列）并存的两个策略，同样过 `-t`。
        let listPolicyEnvironment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: ["198.51.100.53"],
                nameserverPolicy: [
                    "scalar.example": ["198.51.100.53"],
                    "pool.example": ["198.51.100.53", "203.0.113.53"],
                    "empty.example": [],
                ],
                proxyServerNameserverPolicy: ["pool.example": ["198.51.100.53", "203.0.113.53"]]),
            corpProxy: .absent)
        let listPolicyYAML = try RegionExitProbeConfigComposer.compose(
            blueprint: makeBlueprint(LoopbackTestSupport.freeLoopbackPorts(from: 18700, count: 1)[0]),
            environment: listPolicyEnvironment)
        XCTAssertTrue(listPolicyYAML.contains("    'scalar.example':\n      - '198.51.100.53'"))
        XCTAssertTrue(listPolicyYAML.contains("    'pool.example':\n      - '198.51.100.53'\n      - '203.0.113.53'"))
        XCTAssertTrue(listPolicyYAML.contains("    'empty.example': []"))
        let listPolicyURL = testDirectory.appendingPathComponent("config-policy-list.yaml")
        try listPolicyYAML.data(using: .utf8)?.write(to: listPolicyURL)
        let listPolicyExit = try Self.runProcess(
            executable: kernelHome,
            arguments: ["-t", "-f", listPolicyURL.path, "-d", testDirectory.path])
        XCTAssertEqual(listPolicyExit, 0, "mihomo -t should accept the list-policy probe config")

        // 2) 会话启动：端口窗口 18500 起（整段避开生产窗口 17920..18431，M-3）；
        //    CONNECT 目标＝回环模拟回显源；模拟上游仅回环监听（lsof 复核，M-2）。
        var options = RegionProbeSessionOptions()
        options.portWindow = RegionProbePortWindow(base: 18500, size: 64)
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: ports[0])
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: ports[1])
        options.connectTarget = "127.0.0.1:\(ports[0])"
        options.controllerReadyTimeout = 20
        options.connectTimeout = 8
        options.preflightConfigTest = true
        // 主核不受影响：托管配置文件的 mtime 在整轮前后不变（只读元数据，不读内容）。
        // 无特权副本形态下无托管配置（路径不指向生产目录），该断言仅在文件存在时执行。
        let managedConfig = kernelHome.deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("config/ClashBar.yaml")
        let managedConfigDate = (try? FileManager.default
            .attributesOfItem(atPath: managedConfig.path))?[.modificationDate] as? Date

        let session = try await RegionExitProbeSession.start(
            nodes: nodes,
            binary: kernelHome,
            mainEnvironment: syntheticEnvironment,
            dependencies: .live,
            options: options)
        XCTAssertEqual(session.entries.count, 2, "both nodes should be probe-able")
        XCTAssertTrue(session.entries.allSatisfy { options.portWindow.contains($0.port) })
        for report in session.nodeReports {
            if case .ready = report.state {} else {
                XCTFail("proven environment must leave nodes ready, got \(report.state)")
            }
        }
        let entry = session.entries[0]
        let pid = try XCTUnwrap(session.processIdentifier, "probe core should be running")

        // 3) 监听认证三态（生产验证器）：无凭据 407、错误凭据 403、正确凭据 200。
        let prober = NWConnectionProxyHandshakeProber()
        let noAuth = await prober.connectStatusCode(
            port: entry.port, authorization: nil, target: options.connectTarget, timeout: 8)
        XCTAssertEqual(noAuth, 407, "no credentials must yield 407 (users auth)")
        let wrongAuth = await prober.connectStatusCode(
            port: entry.port,
            authorization: RegionExitProbeSession.wrongAuthorizationHeader,
            target: options.connectTarget,
            timeout: 8)
        XCTAssertEqual(wrongAuth, 403, "wrong credentials must yield 403")
        let correctAuth = await prober.connectStatusCode(
            port: entry.port,
            authorization: entry.credential.proxyAuthorizationHeader,
            target: options.connectTarget,
            timeout: 8)
        XCTAssertEqual(correctAuth, 200, "correct credentials must establish CONNECT")

        // 4) 经监听 CONNECT 到达回环模拟上游：隧道内发 HTTP GET，收到回显源的标记。
        let tunnel = try Self.rawConnect(
            port: entry.port,
            authorization: entry.credential.proxyAuthorizationHeader,
            target: "127.0.0.1:\(ports[0])")
        XCTAssertTrue(tunnel.statusLine.contains(" 200 "), "tunnel should be established, got \(tunnel.statusLine)")
        let getRequest = "GET / HTTP/1.1\r\nHost: 127.0.0.1:\(ports[0])\r\nConnection: close\r\n\r\n"
        let tunnelResponse = Self.sendAndReceive(
            tunnel.socket,
            data: Data(getRequest.utf8),
            timeout: 8)
        let responseText = String(decoding: tunnelResponse, as: UTF8.self)
        XCTAssertTrue(responseText.contains("MARK:origin-marker"), "traffic must reach the loopback mock upstream")

        // 5) 经监听的取数器（件E 传输层＋代理凭据）：http 走代理形态请求同样可达。
        let fetcherFactory = RegionExitProbeRunner.makeLiveFetcherFactory(requestTimeout: 8)
        let fetcher = fetcherFactory(entry)
        var proxiedRequest = try URLRequest(url: XCTUnwrap(URL(string: "http://127.0.0.1:\(ports[0])/")))
        proxiedRequest.setValue(
            entry.credential.proxyAuthorizationHeader,
            forHTTPHeaderField: "Proxy-Authorization")
        let fetched = try await fetcher.fetch(proxiedRequest, redirectLimit: 2)
        XCTAssertEqual(fetched.statusCode, 200)
        XCTAssertTrue(String(decoding: fetched.body, as: UTF8.self).contains("MARK:origin-marker"))

        // 6) GLOBAL 里的探测组只存在于隔离实例（0.6：隐藏组仍会进入 GLOBAL；处置＝
        //    探测组绝不进主核配置，本实例为独立进程，用后即弃）。
        let globalMembers = try await session.controller.groupMembers("GLOBAL") ?? []
        XCTAssertTrue(
            globalMembers.contains { $0.contains("CBX-RP-G") },
            "probe groups live in the isolated instance only")
        XCTAssertEqual(
            (try? FileManager.default.attributesOfItem(atPath: managedConfig.path))?[.modificationDate] as? Date,
            managedConfigDate,
            "the managed core config must stay untouched (when present)")

        // 7) 异常退出（kill -9）：无残留进程与监听。
        kill(pid, SIGKILL)
        try await Self.waitUntilProcessExits(pid: pid)
        let afterKill = await prober.connectStatusCode(
            port: entry.port, authorization: nil, target: options.connectTarget, timeout: 2)
        XCTAssertNil(afterKill, "listener should be gone with the process")

        // 8) 按身份清理残留：目录（含身份文件里的进程标识）被回收。
        let directoriesBefore = Self.probeDirectoryCount()
        _ = await RegionProbeOrphanCleaner.cleanOrphans()
        XCTAssertEqual(Self.probeDirectoryCount(), directoriesBefore - 1, "orphaned probe directory should be removed")
        await session.close()
    }

    /// l4-probe-dns：预检失败的诊断链（真实内核）——按域策略引用规则集而未剔除的探测
    /// 配置被 `-t` 拒绝，`RegionProbeCoreProcessError.preflightFailed` 携带内核 `level=error`
    /// 行（只保留错误行，不含凭据）；WARNING 文案（本地化）含内核拒绝原因；失败路径回收
    /// 临时目录与进程。
    func testPreflightFailureCarriesCoreErrorLines() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 剔除前形态：nameserver-policy 引用规则集（探测实例无 rule-providers → -t 拒载）。
        let configYAML = """
        mode: rule
        log-level: info
        allow-lan: false
        ipv6: true
        external-controller: '127.0.0.1:18999'
        secret: 'probe-preflight-secret'
        profile:
          store-selected: false
        tun:
          enable: false
        dns:
          enable: true
          listen: ''
          enhanced-mode: normal
          use-hosts: false
          nameserver-policy:
            'rule-set:ai':
              - 'rcode://success'
          nameserver:
            - '192.0.2.53'
        proxy-providers:
          CBX-RP-snapshot:
            type: inline
            payload:
              - {"name":"SandboxNodeA","type":"http","server":"example.invalid","port":8080}
        proxy-groups:
          - name: 'CBX-RP-G0'
            type: select
            use: ['CBX-RP-snapshot']
            filter: '^SandboxNodeA$'
            empty-fallback: REJECT
            hidden: true
        listeners:
          - name: 'CBX-RP-L0'
            type: mixed
            listen: 127.0.0.1
            port: 18599
            proxy: 'CBX-RP-G0'
            users:
              - username: 'probe-user'
                password: 'probe-pass'
        rules:
          - MATCH,REJECT
        """
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-preflight-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }
        let process = RegionProbeCoreProcess(parentDirectory: parent)
        var capturedLines: [String] = []
        do {
            _ = try await process.launch(
                binary: kernelHome, configYAML: configYAML, preflight: true, geodataDirectory: nil)
            XCTFail("预检应拒绝引用规则集的探测配置")
            await process.terminate()
        } catch let error as RegionProbeCoreProcessError {
            guard case let .preflightFailed(coreErrorLines) = error else {
                return XCTFail("应为携带内核错误行的 preflightFailed，实际 \(error)")
            }
            capturedLines = coreErrorLines
        }
        XCTAssertFalse(capturedLines.isEmpty, "内核错误行不得为空")
        XCTAssertTrue(capturedLines.allSatisfy { $0.contains("level=error") }, "只保留 level=error 行")
        XCTAssertTrue(
            capturedLines.contains { $0.contains("not found rule-set: ai") },
            "须含内核拒绝原因，实际 \(capturedLines)")
        // 不含凭据（配置内只有假地址与本机路径，错误行不得出现凭据字面量）。
        let joined = capturedLines.joined(separator: "\n")
        XCTAssertFalse(joined.contains("probe-preflight-secret"))
        XCTAssertFalse(joined.contains("probe-pass"))
        // WARNING 文案（zh 本地化格式）须含内核错误行——直接读文案表格式化（测试环境
        // Bundle 定位回退 key，不经 L10n）。
        let zhTable = try Self.loadLocalizationTable()
        let format = try XCTUnwrap(zhTable["log.region_lock.probe_preflight_failed"])
        let message = String(format: format, joined)
        XCTAssertTrue(message.contains("not found rule-set: ai"), message)
        // 失败路径回收：无进程、父目录内探测目录清空。
        XCTAssertFalse(process.isRunning)
        let leftover = (try? FileManager.default.contentsOfDirectory(
            at: parent, includingPropertiesForKeys: nil)) ?? []
        XCTAssertTrue(leftover.isEmpty, "launch 失败后探测目录应回收，实际 \(leftover)")
    }

    /// C1（复验）：按域策略引用 geosite 时探测目录须有 geodata——顶层 geox-url 指向回环
    /// 不可达地址（断言不联网）：无 geodata 供给 → 预检失败且诊断携带内核 level=error 行；
    /// 主核目录提供 GeoSite.dat → 复制进探测目录、`-t` 通过（不触发下载即证明未联网）。
    func testGeodataSupplyForGeositePolicyKeys() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 探测形态配置：nameserver-policy 引用 geosite:cn；geox-url 全部指向回环不可达地址
        // （任何下载尝试都会失败并留下错误行，从而证明有 geodata 时不联网）。
        let configYAML = """
        mode: rule
        log-level: info
        geox-url:
          geosite: "http://127.0.0.1:1/GeoSite.dat"
          geoip: "http://127.0.0.1:1/GeoIP.dat"
          mmdb: "http://127.0.0.1:1/country.mmdb"
        external-controller: '127.0.0.1:18999'
        secret: 'geodata-supply-secret'
        dns:
          enable: true
          listen: ''
          enhanced-mode: normal
          use-hosts: false
          nameserver-policy:
            'geosite:cn':
              - '192.0.2.53'
          nameserver:
            - '192.0.2.53'
        proxy-providers:
          CBX-RP-snapshot:
            type: inline
            payload:
              - {"name":"SandboxNodeA","type":"http","server":"example.invalid","port":8080}
        proxy-groups:
          - name: 'CBX-RP-G0'
            type: select
            use: ['CBX-RP-snapshot']
            filter: '^SandboxNodeA$'
            empty-fallback: REJECT
            hidden: true
        listeners:
          - name: 'CBX-RP-L0'
            type: mixed
            listen: 127.0.0.1
            port: 18599
            proxy: 'CBX-RP-G0'
            users:
              - username: 'geodata-user'
                password: 'geodata-pass'
        rules:
          - MATCH,REJECT
        """
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-geo-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }
        // 主核 -d 目录：手工最小 GeoSite.dat（v2fly geosite protobuf：cn 含 example.invalid），
        // 测试不联网的离线夹具。
        let mainCoreDirectory = parent.appendingPathComponent("main-core")
        try FileManager.default.createDirectory(at: mainCoreDirectory, withIntermediateDirectories: true)
        try Self.minimalGeoSiteData()
            .write(to: mainCoreDirectory.appendingPathComponent("GeoSite.dat"))
        // 空源目录（主核目录无 geodata 形态）。
        let emptyDirectory = parent.appendingPathComponent("empty-core")
        try FileManager.default.createDirectory(at: emptyDirectory, withIntermediateDirectories: true)

        // 1) 无 geodata：预检失败，诊断携带内核 level=error 行（下载回环不可达即失败）。
        let failing = RegionProbeCoreProcess(parentDirectory: parent)
        do {
            _ = try await failing.launch(
                binary: kernelHome, configYAML: configYAML, preflight: true, geodataDirectory: emptyDirectory)
            XCTFail("无 geodata 时预检应失败（geox-url 不可达）")
            await failing.terminate()
        } catch let error as RegionProbeCoreProcessError {
            guard case let .preflightFailed(coreErrorLines) = error else {
                return XCTFail("应为携带内核错误行的 preflightFailed，实际 \(error)")
            }
            XCTAssertTrue(coreErrorLines.allSatisfy { $0.contains("level=error") })
            XCTAssertTrue(
                coreErrorLines.contains { $0.contains("GeoSite.dat") },
                "须含 geodata 下载失败原因，实际 \(coreErrorLines)")
        }
        XCTAssertFalse(failing.isRunning)
        XCTAssertTrue(
            (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil))?
                .filter { $0.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) }.isEmpty
                ?? false,
            "失败路径探测目录应回收")

        // 2) 有 geodata：复制进探测目录，`-t` 通过且不触发下载（geox-url 不可达即证明
        //    未联网，加载来自复制文件）。
        let supplied = RegionProbeCoreProcess(parentDirectory: parent)
        let supply = try await supplied.launch(
            binary: kernelHome, configYAML: configYAML, preflight: true, geodataDirectory: mainCoreDirectory)
        XCTAssertEqual(supply.copiedFileNames, ["GeoSite.dat"])
        let probeDirectory = try XCTUnwrap(
            (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil))?
                .first { $0.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) })
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: probeDirectory.appendingPathComponent("GeoSite.dat").path),
            "geodata 须复制进探测目录")
        XCTAssertTrue(supplied.isRunning)
        await supplied.terminate()
    }

    // MARK: - B39 真实内核夹具

    /// (a) IP 字面量节点＋不可达端口：探测核 warning 拨号错误行可提取并按组名反查到
    /// 节点（E5 形态：`[TCP] dial CBX-RP-G0 … connect error: … connection refused`），
    /// 类别写入该节点 unknownReasonDetail；warning/error 行随结果外发。
    func testDialErrorLineExtractedAndMappedToNodeByGroupName() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 节点服务器＝回环不可达端口（拨号即 connection refused）。
        let refusedPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18600, count: 1)[0]
        let nodes = [
            RegionProbeTargetNode(
                name: "SandboxNodeRefused",
                nodeJSON: #"{"name":"SandboxNodeRefused","type":"http","server":"127.0.0.1","port":\#(refusedPort)}"#,
                identity: "sandbox-id-refused"),
        ]
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["192.0.2.53"]),
            corpProxy: .absent)
        let runner = await Self.realCoreRunner(
            kernel: kernelHome,
            expectedCountry: "US",
            environment: environment,
            egressInterface: { nil })
        let result = await runner.run(nodes: nodes)

        XCTAssertEqual(result.outcomes.count, 1)
        let outcome = result.outcomes[0]
        XCTAssertEqual(outcome.status, .unknown, "不可达节点＝未知，不当合格")
        XCTAssertEqual(
            outcome.unknownReasonDetail, "dial:refused",
            "拨号错误行按组名反查到节点并提取类别（拒绝），实际 \(String(describing: outcome.unknownReasonDetail))")
        // 实测（v1.19.36）：mihomo mixed 监听对 CONNECT 先回 200（隧道黑洞），应用侧
        // 取数在死隧道上超时（timedOut）；核侧拨号类别（unknownReasonDetail）才是
        // 真实原因——B39② 的归类正是为此存在。
        XCTAssertEqual(outcome.unknownReasonRawValue, RegionProbeUnknownReason.timedOut.rawValue)
        XCTAssertFalse(result.probeCoreLogLines.isEmpty, "warning/error 行须随结果外发")
        XCTAssertTrue(
            result.probeCoreLogLines.contains { $0.contains("[TCP] dial") && $0.contains("connection refused") },
            "须含 E5 形态拨号错误行，实际 \(result.probeCoreLogLines)")
        XCTAssertNil(result.egressInterfaceName, "注入判定取不到网卡名＝未绑定（不依赖运行机）")
    }

    /// (b) 域名节点＋带「#分组名」后缀的 DNS 地址（BOSS 形态）：采样层归一化剥离后缀
    /// 并照写 default-nameserver；探测核经回环 mock DNS 解析节点域名，拨号进入非 DNS
    /// 阶段（connection refused），不再报 interface not found／dns resolve failed。
    func testSuffixedDNSAddressesNormalizedAgainstRealKernel() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 回环 mock DNS（仅绑 127.0.0.1）：A 查询回 127.0.0.1。
        let dnsPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18600, count: 1)[0]
        self.dnsMock = try MockLoopbackUDPDNS(port: dnsPort)
        // 节点服务器＝域名（经 proxy-server 通道解析）＋回环不可达端口。
        let refusedPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18610, count: 1)[0]
        let mainYAML = """
        dns:
          enable: true
          nameserver:
            - '192.0.2.10#代理DNS'
          proxy-server-nameserver:
            - 'udp://127.0.0.1:\(dnsPort)#直接连接&h3=true'
          default-nameserver:
            - '192.0.2.20#代理DNS'
        """
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: ["直接连接": ["DIRECT"], "代理DNS": ["PROXY-A"]],
            groupNow: ["直接连接": "DIRECT", "代理DNS": "PROXY-A"])
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: mainYAML,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: snapshot)
        XCTAssertNil(sample.failure, "「直接连接」＝当前选中 DIRECT 的 selector＝直连等价，剥离即可证")

        // 合成配置：无 # 片段残留、default-nameserver 照写（归一化后的串）。
        let composed = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: Self.manualBlueprint(controllerPort: 18740, nodePort: 18540),
            environment: sample.summary)
        XCTAssertFalse(composed.yaml.contains("#"), "产出配置不得残留 # 片段：\n\(composed.yaml)")
        XCTAssertTrue(composed.yaml.contains("  default-nameserver:\n    - '192.0.2.20'\n"))
        XCTAssertTrue(composed.yaml.contains("    - 'udp://127.0.0.1:\(dnsPort)'\n"))

        let nodes = [
            RegionProbeTargetNode(
                name: "SandboxNodeDNS",
                nodeJSON: #"{"name":"SandboxNodeDNS","type":"http","server":"probe-node.example.invalid","port":\#(refusedPort)}"#,
                identity: "sandbox-id-dns"),
        ]
        let runner = await Self.realCoreRunner(
            kernel: kernelHome,
            expectedCountry: "US",
            environment: sample.summary,
            egressInterface: { nil })
        let result = await runner.run(nodes: nodes)

        XCTAssertEqual(result.outcomes.count, 1)
        XCTAssertEqual(
            result.outcomes[0].status, .unknown, "结论只取决于拨号结果（不可达＝未知）")
        XCTAssertEqual(
            result.outcomes[0].unknownReasonDetail, "dial:refused",
            "拨号进入非 DNS 阶段（域名经 mock DNS 解析后 TCP 连接被拒），实际 \(String(describing: result.outcomes[0].unknownReasonDetail))")
        XCTAssertGreaterThan(
            self.dnsMock.receivedQueryCount, 0, "mock DNS 应收到节点域名查询（剥离后缀后通道可用）")
        let dialLines = result.probeCoreLogLines.filter { $0.contains("[TCP] dial") }
        XCTAssertFalse(
            dialLines.contains { $0.contains("dns resolve failed") || $0.contains("interface not found") },
            "拨号不得停在 DNS 阶段，实际 \(dialLines)")
    }

    /// (c)(d) 结论只取决于拨号结果、不取决于普通 nameserver 通道（E8：节点域名解析
    /// 走 proxy-server 通道）：普通通道坏＋proxy-server 通道好→拨号进入 TCP 阶段；
    /// 反向→拨号停在 DNS 阶段。
    func testProbeConclusionDependsOnlyOnProxyServerChannel() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = RealCoreKernelSource.kernelURL()
        guard let kernelHome else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        let dnsPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18600, count: 1)[0]
        self.dnsMock = try MockLoopbackUDPDNS(port: dnsPort)
        let refusedPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18610, count: 1)[0]
        let badChannelPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18620, count: 1)[0]
        let nodes = [
            RegionProbeTargetNode(
                name: "SandboxNodeChannel",
                nodeJSON: #"{"name":"SandboxNodeChannel","type":"http","server":"probe-node.example.invalid","port":\#(refusedPort)}"#,
                identity: "sandbox-id-channel"),
        ]

        // (c) 普通 nameserver 坏（不可达）＋proxy-server 通道好（mock DNS）→ 拨号进入 TCP。
        let goodProxyServerEnvironment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["127.0.0.1:\(badChannelPort)"],
                proxyServerNameservers: ["udp://127.0.0.1:\(dnsPort)"]),
            corpProxy: .absent)
        let goodRunner = await Self.realCoreRunner(
            kernel: kernelHome,
            expectedCountry: "US",
            environment: goodProxyServerEnvironment,
            egressInterface: { nil })
        let goodResult = await goodRunner.run(nodes: nodes)
        XCTAssertEqual(
            goodResult.outcomes[0].unknownReasonDetail, "dial:refused",
            "普通通道坏不影响节点拨号：实际 \(String(describing: goodResult.outcomes[0].unknownReasonDetail))")
        XCTAssertEqual(goodResult.outcomes[0].status, .unknown)

        // (d) 反向：普通 nameserver 好（mock DNS）＋proxy-server 通道坏（不可达）→ DNS 阶段。
        let badProxyServerEnvironment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["udp://127.0.0.1:\(dnsPort)"],
                proxyServerNameservers: ["127.0.0.1:\(badChannelPort)"]),
            corpProxy: .absent)
        let badRunner = await Self.realCoreRunner(
            kernel: kernelHome,
            expectedCountry: "US",
            environment: badProxyServerEnvironment,
            egressInterface: { nil })
        let badResult = await badRunner.run(nodes: nodes)
        XCTAssertEqual(
            badResult.outcomes[0].unknownReasonDetail, "dial:resolveFailed",
            "proxy-server 通道坏→节点域名解析失败（DNS 阶段）：实际 \(String(describing: badResult.outcomes[0].unknownReasonDetail))")
        XCTAssertEqual(badResult.outcomes[0].status, .unknown)
    }

    /// 真实内核运行器：回环端口窗口＋注入网卡判定（不依赖运行机）＋生产取数器。
    private static func realCoreRunner(
        kernel: URL,
        expectedCountry: String,
        environment: RegionProbeEnvironmentSummary?,
        egressInterface: @escaping @Sendable () -> String?) async -> RegionExitProbeRunner
    {
        var sessionOptions = RegionProbeSessionOptions()
        sessionOptions.portWindow = RegionProbePortWindow(base: 18500, size: 64)
        sessionOptions.connectTarget = "127.0.0.1:1"
        sessionOptions.controllerReadyTimeout = 20
        sessionOptions.connectTimeout = 8
        var runOptions = RegionExitProbeRunOptions()
        runOptions.resolveEgressInterface = egressInterface
        runOptions.probeTimeout = 8
        runOptions.requestTimeout = 4
        return RegionExitProbeRunner(
            binary: kernel,
            expectedCountry: expectedCountry,
            mainEnvironment: environment,
            sessionOptions: sessionOptions,
            options: runOptions)
    }

    /// 手工蓝图（合成层断言用；DNS 归一化夹具的节点形态）。
    private static func manualBlueprint(controllerPort: Int, nodePort: Int) -> RegionExitProbeBlueprint {
        RegionExitProbeBlueprint(
            controllerPort: controllerPort,
            controllerSecret: "fixture-secret",
            providerName: "CBX-RP-snapshot",
            nodes: [
                RegionProbeBlueprintNode(
                    nodeName: "SandboxNodeDNS",
                    nodeJSON: #"{"name":"SandboxNodeDNS","type":"http","server":"probe-node.example.invalid","port":8080}"#,
                    identity: "sandbox-id-dns",
                    groupName: "CBX-RP-G0",
                    listenerName: "CBX-RP-L0",
                    port: nodePort,
                    credential: RegionProbeCredential(username: "fixture-user", password: "fixture-pass")),
            ])
    }

    // MARK: - 回环模拟上游

    /// 回环 UDP DNS（B39 夹具）：A 查询回 127.0.0.1；其他类型无记录（rcode 0）。
    /// 仅绑 127.0.0.1；查询计数供「通道确实被使用」断言。
    final class MockLoopbackUDPDNS: @unchecked Sendable {
        private let queue = DispatchQueue(label: "com.clashbarx.test.udp-dns")
        private let listener: NWListener
        private let lock = NSLock()
        private var queryCount = 0

        init(port: Int) throws {
            guard let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else {
                throw URLError(.badURL)
            }
            let parameters = NWParameters.udp
            parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: endpoint)
            self.listener = try NWListener(using: parameters)
            self.listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                connection.start(queue: self.queue)
                self.receiveLoop(connection)
            }
            self.listener.start(queue: self.queue)
        }

        var receivedQueryCount: Int {
            self.lock.withLock { self.queryCount }
        }

        func stop() {
            self.listener.cancel()
        }

        private func receiveLoop(_ connection: NWConnection) {
            connection.receiveMessage { [weak self] data, _, _, error in
                guard let self, error == nil else { return }
                if let data, let response = Self.dnsResponse(forQuery: data) {
                    self.lock.withLock { self.queryCount += 1 }
                    connection.send(
                        content: response,
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in })
                }
                self.receiveLoop(connection)
            }
        }

        private static func dnsResponse(forQuery data: Data) -> Data? {
            guard data.count >= 12 else { return nil }
            let qdcount = (UInt16(data[4]) << 8) | UInt16(data[5])
            guard qdcount == 1 else { return nil }
            var offset = 12
            while offset < data.count {
                let length = Int(data[offset])
                if length == 0 {
                    offset += 1
                    break
                }
                offset += 1 + length
            }
            guard offset + 4 <= data.count else { return nil }
            let qtype = (UInt16(data[offset]) << 8) | UInt16(data[offset + 1])
            var response = Data([
                data[0], data[1], 0x81, 0x80, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
            ])
            response.append(contentsOf: data[12..<(offset + 4)])
            if qtype == 1 {
                response.append(contentsOf: [
                    0xC0, 0x0C, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3C, 0x00, 0x04, 127, 0, 0, 1,
                ])
                response[6] = 0x00
                response[7] = 0x01
            }
            return response
        }
    }

    /// 回环回显源：对任意请求返回 `MARK:<marker>`。
    private final class MockLoopbackEchoOrigin: @unchecked Sendable {
        private let queue = DispatchQueue(label: "com.clashbarx.test.echo-origin")
        private let listener: NWListener
        private let marker: String
        private let port: Int

        init(port: Int, marker: String) throws {
            self.marker = marker
            self.port = port
            guard let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else {
                throw URLError(.badURL)
            }
            // M-2：仅绑定 127.0.0.1。
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: endpoint)
            self.listener = try NWListener(using: parameters)
            self.listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                connection.start(queue: self.queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] _, _, _, _ in
                    guard let self else { return }
                    let body = "MARK:\(self.marker)\n"
                    let response = "HTTP/1.1 200 OK\r\nContent-Length: \(body.utf8.count)"
                        + "\r\nConnection: close\r\n\r\n\(body)"
                    connection.send(
                        content: Data(response.utf8),
                        contentContext: .defaultMessage,
                        isComplete: true,
                        completion: .contentProcessed { _ in connection.cancel() })
                }
            }
            self.listener.start(queue: self.queue)
        }

        var listeningPort: Int { self.port }

        func stop() {
            self.listener.cancel()
        }
    }

    // MARK: - 基础设施

    /// 手工最小 GeoSite.dat（v2fly geosite protobuf：GeoSiteList{ site: [GeoSite{
    /// country_code: "cn", domains: [Domain{ value: "example.invalid" }] }] }）——离线夹具，
    /// 供 geodata 供给测试免联网使用。
    private static func minimalGeoSiteData() -> Data {
        let value = Array("example.invalid".utf8)
        let domain = Data([0x12, UInt8(value.count)] + value)
        let siteList = Data([0x0A, 0x02] + Array("cn".utf8) + [0x12, UInt8(domain.count)]) + domain
        return Data([0x0A, UInt8(siteList.count)]) + siteList
    }

    /// 读取 zh-Hans 文案表（测试环境 Bundle 定位回退 key，文案断言直接读源文件）。
    private static func loadLocalizationTable() throws -> [String: String] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(
                "Sources/ClashBar/Resources/Localization/zh-Hans.lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }

    private static func runProcess(executable: URL, arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private static func waitUntilProcessExits(pid: Int32, timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            var status: Int32 = 0
            let reaped = waitpid(pid, &status, WNOHANG)
            if reaped == pid || (reaped == -1 && errno == ECHILD) { return }
            if kill(pid, 0) != 0, errno == ESRCH { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw URLError(.timedOut)
    }

    private static func probeDirectoryCount() -> Int {
        (try? FileManager.default.contentsOfDirectory(
            at: FileManager.default.temporaryDirectory,
            includingPropertiesForKeys: nil))?
            .filter { $0.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) }.count ?? 0
    }

    // MARK: - 原始 CONNECT 客户端（POSIX，带超时）

    private static func setSocketTimeout(_ fd: Int32, seconds: TimeInterval) {
        var timeout = timeval(tv_sec: Int(seconds), tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }

    private static func rawConnect(
        port: Int,
        authorization: String?,
        target: String) throws -> (statusLine: String, socket: Int32)
    {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        self.setSocketTimeout(fd, seconds: 8)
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
        guard connected == 0 else {
            Darwin.close(fd)
            throw POSIXError(.ECONNREFUSED)
        }
        var request = "CONNECT \(target) HTTP/1.1\r\nHost: \(target)\r\n"
        if let authorization {
            request += "Proxy-Authorization: \(authorization)\r\n"
        }
        request += "\r\n"
        _ = request.withCString { Darwin.write(fd, $0, strlen($0)) }
        var buffer = [UInt8]()
        var statusLine = ""
        while buffer.count < 16384 {
            var chunk = [UInt8](repeating: 0, count: 4096)
            let received = Darwin.read(fd, &chunk, chunk.count)
            guard received > 0 else { break }
            buffer.append(contentsOf: chunk[0..<received])
            if let text = String(bytes: buffer, encoding: .utf8), text.contains("\r\n") {
                statusLine = String(text.split(separator: "\r\n").first ?? "")
                break
            }
        }
        return (statusLine, fd)
    }

    private static func sendAndReceive(_ fd: Int32, data: Data, timeout: TimeInterval) -> Data {
        _ = data.withUnsafeBytes { pointer in
            Darwin.write(fd, pointer.baseAddress, pointer.count)
        }
        self.setSocketTimeout(fd, seconds: timeout)
        var received = Data()
        while received.count < 65536 {
            var chunk = [UInt8](repeating: 0, count: 4096)
            let count = Darwin.read(fd, &chunk, chunk.count)
            guard count > 0 else { break }
            received.append(contentsOf: chunk[0..<count])
            if let text = String(bytes: received, encoding: .utf8), text.contains("MARK:") { break }
        }
        Darwin.close(fd)
        return received
    }
}
