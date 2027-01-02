import Darwin
import Foundation
import Network
import XCTest
@testable import ClashBar

/// v1.5 件L L2.3d 主核纠偏取证集成验证（默认跳过；仅 `CLASHBARX_REAL_CORE_TESTS=1`
/// 运行）。用无特权内核副本（RealCoreKernelSource：CLASHBARX_TEST_MIHOMO 覆盖，默认
/// /private/tmp/cbx-mihomo-unpriv/mihomo，不读生产二进制）起一份含「单成员 select 组
/// ＋绑定该组的 mixed 认证监听」的最小配置，验证：无凭据 407、错误凭据 403、正确
/// 凭据经组出站（到达回环模拟上游），且飞行中 /connections 能看到经该组的连接记录
/// （入站名＝监听名、chains 含该组且叶先）。全程只绑 127.0.0.1、不访问外网、不触碰
/// 生产内核与控制器（lsof 复核仅回环监听）；端口整段避开生产窗口（17920-18431）：
/// 取证监听 18500 起、模拟上游 18600 起、控制器 18700 起。
final class RegionLockEvidenceIntegrationTests: XCTestCase {
    private var mockProxy: MockLoopbackHTTPProxy!
    private var echoOrigin: MockLoopbackEchoOrigin!

    override func tearDown() {
        self.mockProxy?.stop()
        self.echoOrigin?.stop()
        self.mockProxy = nil
        self.echoOrigin = nil
        super.tearDown()
    }

    func testVerificationListenerAgainstRealKernel() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernel = RealCoreKernelSource.kernelURL()
        guard let kernel else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide \(RealCoreKernelSource.defaultUnprivilegedPath))")
        }

        // 回环模拟上游与中继（端口从 18600 起；均只绑 127.0.0.1，见 M-2/M-3）。
        let ports = try LoopbackTestSupport.freeLoopbackPorts(from: 18600, count: 2)
        self.echoOrigin = try MockLoopbackEchoOrigin(port: ports[0], marker: "evidence-origin")
        self.mockProxy = try MockLoopbackHTTPProxy(port: ports[1])
        try await LoopbackTestSupport.waitForTCP(port: ports[0])
        try await LoopbackTestSupport.waitForTCP(port: ports[1])
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: ports[0])
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: ports[1])

        // 取证监听端口（集成窗口 18500 起）与控制器（18700 起）。
        let listenerPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18500, count: 1)[0]
        let controllerPort = try LoopbackTestSupport.freeLoopbackPorts(from: 18700, count: 1)[0]
        // 随机会话凭据（夹具口径：随机生成、不入日志）。
        let credential = RegionProbeRandomCredentialGenerator().makeListenerCredential()
        let controllerSecret = RegionProbeRandomCredentialGenerator().makeControllerSecret()

        let groupName = "VERIFY-G"
        let configYAML = """
        mode: rule
        log-level: info
        allow-lan: false
        ipv6: true
        external-controller: '127.0.0.1:\(controllerPort)'
        secret: \(RegionExitProbeConfigComposer.yamlSingleQuoted(controllerSecret))
        profile:
          store-selected: false
        proxies:
          - name: SandboxNodeA
            type: http
            server: 127.0.0.1
            port: \(ports[1])
        proxy-groups:
          - name: \(groupName)
            type: select
            proxies: [SandboxNodeA]
        listeners:
          - name: \(RegionRestrictedConfigBuilder.verificationListenerName)
            type: mixed
            listen: 127.0.0.1
            port: \(listenerPort)
            proxy: \(RegionExitProbeConfigComposer.yamlSingleQuoted(groupName))
            users:
              - username: \(RegionExitProbeConfigComposer.yamlSingleQuoted(credential.username))
                password: \(RegionExitProbeConfigComposer.yamlSingleQuoted(credential.password))
        rules:
          - MATCH,REJECT
        """

        // 1) `-t` 通过（与运行同 -d）。
        let runDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-region-evidence-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: runDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: runDirectory) }
        let configURL = runDirectory.appendingPathComponent("config.yaml")
        try configYAML.data(using: .utf8)?.write(to: configURL)
        XCTAssertEqual(
            try Self.runProcess(executable: kernel, arguments: ["-t", "-f", configURL.path, "-d", runDirectory.path]),
            0,
            "mihomo -t should accept the evidence config")

        // 2) 启动实例（仅回环；用后即弃）。
        let process = Process()
        process.executableURL = kernel
        process.arguments = ["-f", configURL.path, "-d", runDirectory.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let pid = process.processIdentifier
        defer {
            if process.isRunning {
                kill(pid, SIGKILL)
                process.waitUntilExit()
            }
        }
        let controller = MihomoAPIService(
            controller: "127.0.0.1:\(controllerPort)", secret: controllerSecret)
        try await Self.waitUntilControllerReady(client: controller)
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: listenerPort)

        // 3) 监听认证三态（§0.6：无凭据 407、错误凭据 403、正确凭据 200）。
        let prober = NWConnectionProxyHandshakeProber()
        let connectTarget = "127.0.0.1:\(ports[0])"
        let noAuth = await prober.connectStatusCode(
            port: listenerPort, authorization: nil, target: connectTarget, timeout: 8)
        XCTAssertEqual(noAuth, 407, "no credentials must yield 407 (users auth)")
        let wrongAuth = await prober.connectStatusCode(
            port: listenerPort,
            authorization: RegionExitProbeSession.wrongAuthorizationHeader,
            target: connectTarget,
            timeout: 8)
        XCTAssertEqual(wrongAuth, 403, "wrong credentials must yield 403")
        let correctAuth = await prober.connectStatusCode(
            port: listenerPort,
            authorization: credential.proxyAuthorizationHeader,
            target: connectTarget,
            timeout: 8)
        XCTAssertEqual(correctAuth, 200, "correct credentials must establish CONNECT")

        // 4) 正确凭据隧道保持期间取 /connections：能看到经该组的连接记录（叶先链），
        //    入站名＝取证监听名——生产关联判据（RegionLockEvidenceVerifier.matches）依赖。
        let tunnel = try Self.rawConnect(
            port: listenerPort,
            authorization: credential.proxyAuthorizationHeader,
            target: connectTarget)
        XCTAssertTrue(tunnel.statusLine.contains(" 200 "), "tunnel should be established, got \(tunnel.statusLine)")
        // 连接记录注册有短暂延迟（实测 ~300ms）；隧道全程保持，有界等待出现。
        let snapshot: ConnectionRoutesSnapshot = try await Self.waitForListenerConnection(controller: controller)
        let matched = snapshot.connections.filter {
            RegionLockEvidenceVerifier.matches(route: $0, host: "127.0.0.1")
        }
        XCTAssertEqual(matched.count, 1, "exactly one connection through the verification listener, got \(matched)")
        let chains = matched.first?.chains ?? []
        XCTAssertTrue(
            chains.contains(groupName),
            "chains must pass the restricted branch (\(groupName)), got \(chains)")
        XCTAssertEqual(chains.first, "SandboxNodeA", "chains are leaf-first, got \(chains)")
        XCTAssertEqual(
            matched.first?.metadata?.inboundName,
            RegionRestrictedConfigBuilder.verificationListenerName,
            "inbound name must be the verification listener name")

        // 5) 隧道内发 HTTP GET，收到回环上游标记（流量确实经组出站）。
        let getRequest = "GET / HTTP/1.1\r\nHost: 127.0.0.1:\(ports[0])\r\nConnection: close\r\n\r\n"
        let response = Self.sendAndReceive(
            tunnel.socket,
            data: Data(getRequest.utf8),
            timeout: 8)
        let responseText = String(decoding: response, as: UTF8.self)
        XCTAssertTrue(responseText.contains("MARK:evidence-origin"), "traffic must reach the loopback mock upstream")

        // 6) 收尾：进程终止后监听随之消失。
        kill(pid, SIGKILL)
        try await Self.waitUntilProcessExits(pid: pid)
        let afterKill = await prober.connectStatusCode(
            port: listenerPort, authorization: nil, target: connectTarget, timeout: 2)
        XCTAssertNil(afterKill, "listener should be gone with the process")
    }

    // MARK: - 回环模拟上游（本文件私有；仅回环绑定）

    /// 回环回显源：对任意请求返回 `MARK:<marker>`。
    private final class MockLoopbackEchoOrigin: @unchecked Sendable {
        /// @unchecked Sendable 说明：回环监听测试替身，NWListener 与 marker 均为构造后
        /// 只读，回调仅访问只读成员（与 RegionExitProbeIntegrationTests 的同款形态）。
        private let queue = DispatchQueue(label: "com.clashbarx.test.evidence-origin")
        private let listener: NWListener
        private let marker: String

        init(port: Int, marker: String) throws {
            self.marker = marker
            guard let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else {
                throw URLError(.badURL)
            }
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

        func stop() {
            self.listener.cancel()
        }
    }

    // MARK: - 基础设施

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

    /// 有界等待取证监听连接出现在 /connections（注册延迟实测 ~300ms；隧道保持期间轮询）。
    private static func waitForListenerConnection(
        controller: MihomoAPIService, timeout: TimeInterval = 30) async throws -> ConnectionRoutesSnapshot
    {
        let deadline = Date().addingTimeInterval(timeout)
        var last = ConnectionRoutesSnapshot(connections: [])
        while Date() < deadline {
            last = try await controller.request(.connections(interval: nil))
            if !last.connections.isEmpty { return last }
            try await Task.sleep(for: .milliseconds(100))
        }
        return last
    }

    private static func waitUntilControllerReady(client: MihomoAPIService, timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await (try? client.request(.version) as VersionInfo) != nil {
                return
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw URLError(.timedOut)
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

    // MARK: - 原始 CONNECT 客户端（POSIX，带超时；与生产取证同口径的隧道保持）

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
