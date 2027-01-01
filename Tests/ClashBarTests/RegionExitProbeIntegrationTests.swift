import Darwin
import Foundation
import Network
import XCTest
@testable import ClashBar

/// v1.5 件L L2.2 隔离探测集成验证（默认跳过；仅 `CLASHBARX_REAL_CORE_TESTS=1` 运行）。
/// 用本机内核的**无特权副本**＋回环模拟节点验证：`-t` 通过、实例启动、单成员组读回、
/// 监听认证三态（407／403／200）、经监听 CONNECT 到达回环模拟上游、GLOBAL 里的探测组
/// 只存在于隔离实例（主核不受影响）、异常退出（kill -9）后无残留进程与监听、按身份
/// 清理残留目录。全程只绑定 127.0.0.1，端口从 17950 起自选，不触碰生产内核与控制器。
final class RegionExitProbeIntegrationTests: XCTestCase {
    private var mockProxy: MockLoopbackHTTPProxy!
    private var echoOrigin: MockLoopbackEchoOrigin!

    override func tearDown() {
        self.mockProxy?.stop()
        self.echoOrigin?.stop()
        self.mockProxy = nil
        self.echoOrigin = nil
        super.tearDown()
    }

    func testIsolatedProbeSessionAgainstRealKernel() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        let kernelHome = URL(fileURLWithPath: NSString(string: "~").expandingTildeInPath)
            .appendingPathComponent(".config/clashbarx/core/mihomo")
        guard FileManager.default.isExecutableFile(atPath: kernelHome.path) else {
            throw XCTSkip("No local mihomo binary at ~/.config/clashbarx/core/mihomo")
        }

        // 回环模拟上游与回显源（端口从 17950 起避开生产探测窗口 17920 起；均只绑回环）。
        let ports = try Self.freeLoopbackPorts(from: 18500, count: 2)
        self.echoOrigin = try MockLoopbackEchoOrigin(port: ports[0], marker: "origin-marker")
        self.mockProxy = try MockLoopbackHTTPProxy(port: ports[1])
        try await self.waitForTCP(port: ports[0])
        try await self.waitForTCP(port: ports[1])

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

        // 1) `-t` 通过（与运行同 -d；r11：不同 -d 会假阳性／假阴性）。
        let testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-region-probe-t-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: testDirectory) }
        let blueprint = try RegionExitProbeBlueprint(
            controllerPort: Self.freeLoopbackPorts(from: 18600, count: 1)[0],
            controllerSecret: "integration-secret",
            providerName: "CBX-RP-snapshot",
            nodes: nodes.enumerated().map { index, node in
                RegionProbeBlueprintNode(
                    nodeName: node.name,
                    nodeJSON: node.nodeJSON,
                    identity: node.identity,
                    groupName: "CBX-RP-G\(index)",
                    listenerName: "CBX-RP-L\(index)",
                    port: 17950 + index,
                    credential: RegionProbeCredential(username: "integration-user", password: "integration-pass"))
            })
        let configYAML = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        let configURL = testDirectory.appendingPathComponent("config.yaml")
        try configYAML.data(using: .utf8)?.write(to: configURL)
        let testExit = try Self.runProcess(
            executable: kernelHome,
            arguments: ["-t", "-f", configURL.path, "-d", testDirectory.path])
        XCTAssertEqual(testExit, 0, "mihomo -t should accept the probe config")

        // 2) 会话启动：端口窗口 17950 起（沙箱约束）；CONNECT 目标＝回环模拟回显源。
        var options = RegionProbeSessionOptions()
        options.portWindow = RegionProbePortWindow(base: 17950, size: 64)
        options.connectTarget = "127.0.0.1:\(ports[0])"
        options.controllerReadyTimeout = 20
        options.connectTimeout = 8
        options.preflightConfigTest = true
        // 主核不受影响：托管配置文件的 mtime 在整轮前后不变（只读元数据，不读内容）。
        let managedConfig = kernelHome.deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("config/ClashBar.yaml")
        let managedConfigDate = (try? FileManager.default
            .attributesOfItem(atPath: managedConfig.path))?[.modificationDate] as? Date

        let session = try await RegionExitProbeSession.start(
            nodes: nodes,
            binary: kernelHome,
            mainEnvironment: nil,
            dependencies: .live,
            options: options)
        XCTAssertEqual(session.entries.count, 2, "both nodes should be probe-able")
        XCTAssertTrue(session.entries.allSatisfy { options.portWindow.contains($0.port) })
        XCTAssertFalse(session.nodeReports.contains { $0.state == .indeterminable })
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
            "the managed core config must stay untouched")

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

    // MARK: - 回环模拟上游

    /// 回环 HTTP 代理（模拟订阅节点上游）：CONNECT 按目标回环中继；代理形态
    /// （绝对 URI）请求转发给目标。仅用于本测试的回环目标。
    private final class MockLoopbackHTTPProxy: @unchecked Sendable {
        private let queue = DispatchQueue(label: "com.clashbarx.test.mock-proxy")
        private let listener: NWListener
        private let port: Int

        init(port: Int) throws {
            self.port = port
            guard let endpoint = NWEndpoint.Port(rawValue: UInt16(port)) else {
                throw URLError(.badURL)
            }
            self.listener = try NWListener(using: .tcp, on: endpoint)
            self.listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                connection.start(queue: self.queue)
                MockProxyRelay(client: connection, queue: self.queue).start()
            }
            self.listener.start(queue: self.queue)
        }

        var listeningPort: Int { self.port }

        func stop() {
            self.listener.cancel()
        }
    }

    /// 单连接的代理中继：CONNECT 握手后双向透传；绝对 URI 请求转发。
    private final class MockProxyRelay: @unchecked Sendable {
        private let client: NWConnection
        private let queue: DispatchQueue
        private var handshakeBuffer = Data()

        init(client: NWConnection, queue: DispatchQueue) {
            self.client = client
            self.queue = queue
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
            self.listener = try NWListener(using: .tcp, on: endpoint)
            self.listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                connection.start(queue: self.queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] _, _, _, _ in
                    guard let self else { return }
                    let body = "MARK:\(self.marker)\n"
                    let response = "HTTP/1.1 200 OK\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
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

    private static func freeLoopbackPorts(from base: Int, count: Int) throws -> [Int] {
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

    private func waitForTCP(port: Int, timeout: TimeInterval = 10) async throws {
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

    private static func waitUntilProcessExits(pid: Int32, timeout: TimeInterval = 10) async throws {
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
