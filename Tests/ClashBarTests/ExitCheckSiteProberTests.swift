import Foundation
import Network
import XCTest
@testable import ClashBar

/// v1.5 件O O1/O2：自定义站点探测器（CONNECT→GET 有界读、拒绝重定向、16KB 上限、
/// 源端口证据与 /connections 交叉印证钩子）。回环模拟代理驱动，不访问真实网络。
final class ExitCheckSiteProberTests: XCTestCase {
    private func makeRequest(proxyPort: Int, path: String = "/ip") -> ExitCheckSiteRequest {
        ExitCheckSiteRequest(
            url: URL(string: "https://echo.test\(path)")!,
            proxyPort: proxyPort,
            timeout: 3,
            useTLS: false)
    }

    private func makeEvidenceBox() -> EvidenceBox {
        EvidenceBox()
    }

    private func probe(
        proxy: MockExitSiteProxy,
        request: ExitCheckSiteRequest,
        evidenceBox: EvidenceBox) async -> ExitCheckSiteProbeOutcome
    {
        let prober = NWConnectionExitCheckSiteProber()
        return await prober.probe(request) { evidence in
            evidenceBox.set(evidence)
        }
    }

    /// 2xx 应答：状态码、正文与源端口证据齐备，GET 走的正是站点路径。
    func testProberFetchesBodyAndReportsSourcePort() async throws {
        let proxy = try MockExitSiteProxy(mode: .body("203.0.113.7\r\n"))
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let evidenceBox = self.makeEvidenceBox()
        let outcome = await self.probe(
            proxy: proxy, request: self.makeRequest(proxyPort: proxyPort), evidenceBox: evidenceBox)

        XCTAssertEqual(outcome.kind, .responded(statusCode: 200))
        XCTAssertEqual(String(data: outcome.body ?? Data(), encoding: .utf8), "203.0.113.7\r\n")
        XCTAssertNotNil(outcome.sourcePort)
        XCTAssertEqual(evidenceBox.evidence?.sourcePort, outcome.sourcePort)
        XCTAssertEqual(evidenceBox.evidence?.targetHost, "echo.test")
        XCTAssertEqual(proxy.observedTargets, ["echo.test:443"])
    }

    /// 3xx 一律不跟随：重定向即结果（无正文），隧道期间证据保留。
    func testProberRejectsRedirects() async throws {
        let proxy = try MockExitSiteProxy(mode: .redirect)
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let evidenceBox = self.makeEvidenceBox()
        let outcome = await self.probe(
            proxy: proxy, request: self.makeRequest(proxyPort: proxyPort), evidenceBox: evidenceBox)

        XCTAssertEqual(outcome.kind, .redirected(statusCode: 302))
        XCTAssertNil(outcome.body)
        XCTAssertNotNil(outcome.sourcePort)
        XCTAssertEqual(proxy.getRequestsCount, 1, "拒绝重定向：不得发起第二次请求")
    }

    /// CONNECT 被拒（非 200）：隧道失败、无源端口证据。
    func testProberReportsTunnelFailureOnRejectedConnect() async throws {
        let proxy = try MockExitSiteProxy(mode: .rejectConnect)
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        // 403 后连接由看门狗收尾（与件F 探测器同款行为），用短超时控制用例时长。
        let request = try ExitCheckSiteRequest(
            url: XCTUnwrap(URL(string: "https://echo.test/ip")), proxyPort: proxyPort, timeout: 0.5, useTLS: false)
        let evidenceBox = self.makeEvidenceBox()
        let outcome = await self.probe(
            proxy: proxy, request: request, evidenceBox: evidenceBox)

        XCTAssertEqual(outcome.kind, .tunnelFailed)
        XCTAssertNil(outcome.sourcePort)
        XCTAssertFalse(evidenceBox.sawEvidence)
    }

    /// REJECT 形态（200 后立即 EOF，GET 无应答）：隧道已建立、判失败但保留源端口
    /// 供日志匹配行关联「已拒绝」。
    func testProberKeepsSourcePortWhenTunnelClosesWithoutResponse() async throws {
        let proxy = try MockExitSiteProxy(mode: .closeAfterConnect)
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let evidenceBox = self.makeEvidenceBox()
        let outcome = await self.probe(
            proxy: proxy, request: self.makeRequest(proxyPort: proxyPort), evidenceBox: evidenceBox)

        XCTAssertEqual(outcome.kind, .failed)
        XCTAssertNotNil(outcome.sourcePort, "隧道建立后的失败仍应带源端口（供路径关联）")
        XCTAssertTrue(evidenceBox.sawEvidence)
    }

    /// IPv6 字面量主机（M4）：CONNECT 目标与 Host 头加方括号（`[::1]:443`）。
    func testProberBracketsIPv6LiteralConnectTargetAndHost() async throws {
        let proxy = try MockExitSiteProxy(mode: .body("203.0.113.7"))
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let request = try ExitCheckSiteRequest(
            url: XCTUnwrap(URL(string: "https://[::1]/ip")),
            proxyPort: proxyPort,
            timeout: 3,
            useTLS: false)
        let outcome = await self.probe(
            proxy: proxy, request: request, evidenceBox: self.makeEvidenceBox())

        XCTAssertEqual(outcome.kind, .responded(statusCode: 200))
        XCTAssertEqual(proxy.observedTargets, ["[::1]:443"], "CONNECT 目标应对 IPv6 字面量加方括号")
        XCTAssertEqual(proxy.observedHostHeaders, ["[::1]"], "Host 头应对 IPv6 字面量加方括号")
    }

    /// 取消后探测器应立即返回（M5）：挂起不回应答的隧道，取消经 cancellation handler 收尾。
    func testProberReturnsPromptlyAfterCancellation() async throws {
        let proxy = try MockExitSiteProxy(mode: .hang)
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let request = try ExitCheckSiteRequest(
            url: XCTUnwrap(URL(string: "https://echo.test/ip")),
            proxyPort: proxyPort,
            timeout: 3,
            useTLS: false)
        let prober = NWConnectionExitCheckSiteProber()
        let task = Task {
            await prober.probe(request) { _ in }
        }
        try await Task.sleep(nanoseconds: 200_000_000)
        task.cancel()
        let started = Date()
        let outcome = await task.value

        XCTAssertLessThan(Date().timeIntervalSince(started), 1.0, "取消后应立即返回，而非等看门狗")
        XCTAssertEqual(outcome.kind, .failed)
        XCTAssertNotNil(outcome.sourcePort, "取消前隧道已建立，源端口证据保留")
    }

    /// 应答体按 16KB 截断（读取上限，超出即停）。
    func testProberCapsBodyAtLimit() async throws {
        let oversized = String(repeating: "x", count: ExitCheckSiteResponseParser.maximumBodyBytes + 4096)
        let proxy = try MockExitSiteProxy(mode: .body(oversized))
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let outcome = await self.probe(
            proxy: proxy, request: self.makeRequest(proxyPort: proxyPort), evidenceBox: self.makeEvidenceBox())

        XCTAssertEqual(outcome.kind, .responded(statusCode: 200))
        XCTAssertEqual(outcome.body?.count, ExitCheckSiteResponseParser.maximumBodyBytes)
    }
}

// MARK: - 替身

private final class EvidenceBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: TunnelProbeEvidence?

    var evidence: TunnelProbeEvidence? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.stored
    }

    var sawEvidence: Bool {
        self.evidence != nil
    }

    func set(_ evidence: TunnelProbeEvidence) {
        self.lock.lock()
        self.stored = evidence
        self.lock.unlock()
    }
}

/// 回环模拟代理：CONNECT → 200 → GET → 按 mode 应答。
private final class MockExitSiteProxy: @unchecked Sendable {
    enum Mode {
        case body(String)
        case redirect
        case rejectConnect
        case closeAfterConnect
        /// CONNECT 建立后对 GET 不应答也不断开（M5 取消验证：探测只能经取消收尾）。
        case hang
    }

    private let mode: Mode
    private let queue = DispatchQueue(label: "com.clashbarx.tests.exit-site-proxy")
    private let listener: NWListener
    private let lock = NSLock()
    private var targets: [String] = []
    private var hostHeaders: [String] = []
    private var getRequests = 0
    private var didResume = false

    init(mode: Mode) throws {
        self.mode = mode
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        self.listener = try NWListener(using: parameters, on: .any)
    }

    func start() async throws -> Int {
        let holder = self
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            holder.listener.newConnectionHandler = { connection in
                holder.handle(connection: connection)
            }
            holder.listener.stateUpdateHandler = { state in
                holder.lock.lock()
                let already = holder.didResume
                if !already {
                    holder.didResume = true
                }
                holder.lock.unlock()
                guard !already else { return }
                switch state {
                case .ready:
                    continuation.resume(returning: Int(holder.listener.port?.rawValue ?? 0))
                case let .failed(error):
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            holder.listener.start(queue: holder.queue)
        }
    }

    func stop() {
        self.listener.cancel()
    }

    var observedTargets: [String] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.targets
    }

    var getRequestsCount: Int {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.getRequests
    }

    var observedHostHeaders: [String] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.hostHeaders
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: self.queue)
        self.readConnectRequest(connection: connection)
    }

    private func readConnectRequest(connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if error != nil {
                connection.cancel()
                return
            }
            guard let data else {
                if isComplete {
                    connection.cancel()
                } else {
                    self.readConnectRequest(connection: connection)
                }
                return
            }
            let text = String(data: data, encoding: .utf8) ?? ""
            if text.hasPrefix("CONNECT") {
                self.lock.lock()
                self.targets.append(text.split(separator: " ")[safe: 1].map(String.init) ?? "")
                self.lock.unlock()
                switch self.mode {
                case .rejectConnect:
                    self.respond(connection: connection, text: "HTTP/1.1 403 Forbidden\r\n\r\n", closeAfterSend: true)
                default:
                    self.respond(
                        connection: connection,
                        text: "HTTP/1.1 200 Connection established\r\n\r\n",
                        closeAfterSend: false)
                }
            } else if !text.isEmpty {
                connection.cancel()
            } else if isComplete {
                connection.cancel()
            } else {
                self.readConnectRequest(connection: connection)
            }
        }
    }

    private func readGetRequest(connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if error != nil {
                connection.cancel()
                return
            }
            guard let data else {
                if isComplete {
                    connection.cancel()
                } else {
                    self.readGetRequest(connection: connection)
                }
                return
            }
            let text = String(data: data, encoding: .utf8) ?? ""
            guard text.hasPrefix("GET") else {
                connection.cancel()
                return
            }
            self.lock.lock()
            self.getRequests += 1
            for line in text.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("host:") {
                self.hostHeaders.append(
                    line.split(separator: ":", maxSplits: 1)[safe: 1]?.trimmingCharacters(in: .whitespaces) ?? "")
            }
            self.lock.unlock()
            switch self.mode {
            case let .body(body):
                let response = "HTTP/1.1 200 OK\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
                self.respond(connection: connection, text: response, closeAfterSend: true)
            case .redirect:
                let response = "HTTP/1.1 302 Found\r\nLocation: https://elsewhere.test/ip\r\nContent-Length: 0\r\n\r\n"
                self.respond(connection: connection, text: response, closeAfterSend: true)
            case .closeAfterConnect, .rejectConnect:
                // REJECT 形态：隧道 200 后对 GET 不回任何应答即断开。
                connection.cancel()
            case .hang:
                // 挂起：不应答也不断开，等对端取消。
                self.readGetRequest(connection: connection)
            }
        }
    }

    private func respond(connection: NWConnection, text: String, closeAfterSend: Bool) {
        connection.send(
            content: text.data(using: .utf8)!,
            contentContext: .defaultMessage,
            isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                if closeAfterSend {
                    connection.cancel()
                } else {
                    self?.readGetRequest(connection: connection)
                }
            })
    }
}

extension [Substring] {
    fileprivate subscript(safe index: Int) -> Substring? {
        indices.contains(index) ? self[index] : nil
    }
}
