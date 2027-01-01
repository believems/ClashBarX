import Foundation
import Network
import XCTest
@testable import ClashBar

/// v1.5 件L L1：CONNECT 隧道关联——回环模拟代理验证源端口关联（可注入抽象的真机路径），
/// TLS 部分的真机验证列入回报。附关联器纯逻辑用例。
final class TunnelCorrelationTests: XCTestCase {
    private func evidence(port: Int) -> TunnelProbeEvidence {
        TunnelProbeEvidence(
            sourceAddress: "127.0.0.1",
            sourcePort: port,
            targetHost: "www.gstatic.com",
            targetPort: 443,
            network: "tcp")
    }

    private func route(
        id: String,
        chains: [String],
        sourcePort: Int?,
        host: String? = "www.gstatic.com",
        destinationPort: Int? = 443,
        inboundName: String? = "DEFAULT-MIXED",
        type: String? = "HTTPS") -> ConnectionRoutesSnapshot.Route
    {
        ConnectionRoutesSnapshot.Route(
            id: id,
            chains: chains,
            metadata: ConnectionMetadata(
                network: "tcp",
                sourceIP: "127.0.0.1",
                destinationIP: nil,
                host: host,
                sourcePort: sourcePort,
                type: type,
                destinationPort: destinationPort,
                inboundName: inboundName))
    }

    // MARK: - 关联器（纯逻辑）

    func testCorrelatorMatchesUniqueSourcePort() {
        let keys = TunnelConnectionCorrelationKeys(evidence: self.evidence(port: 55555))
        let routes = [
            self.route(id: "unrelated", chains: ["node", "OtherGroup"], sourcePort: 44444),
            self.route(id: "probe", chains: ["node", "国外AI", "代理连接"], sourcePort: 55555),
        ]
        let matched = TunnelConnectionCorrelator.match(routes: routes, keys: keys)
        XCTAssertEqual(matched?.id, "probe")
        XCTAssertEqual(matched?.chains, ["node", "国外AI", "代理连接"])
    }

    /// 无唯一匹配（同域并发）返回 nil——另发一条同域连接不能证明原请求路径。
    func testCorrelatorRequiresUniqueMatch() {
        let keys = TunnelConnectionCorrelationKeys(evidence: self.evidence(port: 55555))
        let routes = [
            self.route(id: "a", chains: ["nodeA", "GroupA"], sourcePort: 55555),
            self.route(id: "b", chains: ["nodeB", "GroupB"], sourcePort: 55555),
        ]
        XCTAssertNil(TunnelConnectionCorrelator.match(routes: routes, keys: keys))
    }

    func testCorrelatorMissingEntryReturnsNil() {
        let keys = TunnelConnectionCorrelationKeys(evidence: self.evidence(port: 55555))
        XCTAssertNil(TunnelConnectionCorrelator.match(routes: [], keys: keys))
    }

    /// 空表、端口不符、目标不符、无入站名（TUN/Inner 等）都不匹配。
    func testCorrelatorRejectsMismatchedKeys() {
        let keys = TunnelConnectionCorrelationKeys(evidence: self.evidence(port: 55555))
        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "port", chains: [], sourcePort: 55556)],
            keys: keys))
        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "host", chains: [], sourcePort: 55555, host: "other.example.com")],
            keys: keys))
        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "dest", chains: [], sourcePort: 55555, destinationPort: 8443)],
            keys: keys))
        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "inbound", chains: [], sourcePort: 55555, inboundName: nil)],
            keys: keys))
    }

    /// 评审 I5：地址键缺失（端点取不到可靠源地址）时，退化为按源端口/目标/网络关联——
    /// 路由的 sourceIP 与探测端不一致也能命中；同端口并发仍无唯一匹配。
    func testCorrelatorMatchesWithoutAddressKey() {
        let keys = TunnelConnectionCorrelationKeys(evidence: TunnelProbeEvidence(
            sourceAddress: nil,
            sourcePort: 55555,
            targetHost: "www.gstatic.com",
            targetPort: 443,
            network: "tcp"))
        let routes = [
            self.route(id: "other", chains: ["nodeX", "Other"], sourcePort: 44444),
            self.route(id: "probe", chains: ["node", "国外AI"], sourcePort: 55555),
        ]
        XCTAssertEqual(TunnelConnectionCorrelator.match(routes: routes, keys: keys)?.id, "probe")

        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "port", chains: [], sourcePort: 55556)],
            keys: keys))
        let ambiguous = [
            self.route(id: "a", chains: ["nodeA", "GroupA"], sourcePort: 55555),
            self.route(id: "b", chains: ["nodeB", "GroupB"], sourcePort: 55555),
        ]
        XCTAssertNil(TunnelConnectionCorrelator.match(routes: ambiguous, keys: keys), "地址退化后仍要求唯一匹配")
    }

    /// Inner 类型不参与关联（连接自身类型字段）。
    func testCorrelatorRejectsInnerConnection() {
        let keys = TunnelConnectionCorrelationKeys(evidence: self.evidence(port: 55555))
        XCTAssertNil(TunnelConnectionCorrelator.match(
            routes: [self.route(id: "inner", chains: [], sourcePort: 55555, type: "Inner")],
            keys: keys))
    }

    /// 跨 @Sendable 闭包传递证据的盒子。
    private final class EvidenceBox: @unchecked Sendable {
        private let lock = NSLock()
        private var value: TunnelProbeEvidence?
        private var sawAny = false

        func set(_ evidence: TunnelProbeEvidence) {
            self.lock.lock()
            self.value = evidence
            self.sawAny = true
            self.lock.unlock()
        }

        var evidence: TunnelProbeEvidence? {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.value
        }

        var sawEvidence: Bool {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.sawAny
        }
    }

    // MARK: - 真实探测器（回环模拟代理，明文 HEAD）

    /// 回环 CONNECT 代理：记录每个接入连接的远端端口（＝探测器的本机源端口）。
    private final class MockConnectProxy: @unchecked Sendable {
        let listener: NWListener
        private let lock = NSLock()
        private var remotePorts: [Int] = []
        private let queue = DispatchQueue(label: "com.clashbarx.tests.mock-proxy")
        private var didResume = false
        private let rejectConnect: Bool

        init(rejectConnect: Bool = false) throws {
            self.rejectConnect = rejectConnect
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

        var observedRemotePorts: [Int] {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.remotePorts
        }

        private func recordRemote(_ endpoint: NWEndpoint?) {
            guard case let .hostPort(_, port)? = endpoint else { return }
            self.lock.lock()
            self.remotePorts.append(Int(port.rawValue))
            self.lock.unlock()
        }

        private func handle(connection: NWConnection) {
            self.recordRemote(connection.currentPath?.remoteEndpoint)
            connection.pathUpdateHandler = { [weak self] path in
                self?.recordRemote(path.remoteEndpoint)
            }
            connection.start(queue: self.queue)
            self.readConnectRequest(connection: connection)
        }

        private func readConnectRequest(connection: NWConnection) {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, isComplete, error in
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
                    let response = self.rejectConnect
                        ? "HTTP/1.1 403 Forbidden\r\n\r\n"
                        : "HTTP/1.1 200 Connection established\r\n\r\n"
                    connection.send(content: response.data(using: .utf8)!, completion: .contentProcessed { _ in
                        if self.rejectConnect {
                            connection.cancel()
                        } else {
                            self.readHeadRequest(connection: connection)
                        }
                    })
                } else if !text.isEmpty {
                    connection.cancel()
                } else if isComplete {
                    connection.cancel()
                } else {
                    self.readConnectRequest(connection: connection)
                }
            }
        }

        private func readHeadRequest(connection: NWConnection) {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, isComplete, error in
                if error != nil {
                    connection.cancel()
                    return
                }
                guard let data else {
                    if isComplete {
                        connection.cancel()
                    } else {
                        self.readHeadRequest(connection: connection)
                    }
                    return
                }
                let text = String(data: data, encoding: .utf8) ?? ""
                if text.hasPrefix("HEAD") {
                    let response = "HTTP/1.1 204 No Content\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                    connection.send(content: response.data(using: .utf8)!, completion: .contentProcessed { _ in
                        _ = data
                    })
                } else {
                    connection.cancel()
                }
            }
        }
    }

    /// 端到端：真实 NWConnection 隧道（CONNECT→明文 HEAD→204）＋源端口关联。
    /// 模拟代理观察到的远端端口＝探测器报告的本机源端口，再据此唯一关联 chains。
    func testRealProberCorrelatesBySourcePort() async throws {
        let proxy = try MockConnectProxy()
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }
        XCTAssertTrue(proxyPort > 0)

        let prober = NWConnectionTunnelProber()
        let request = TunnelProbeRequest(
            targetHost: "www.gstatic.com",
            targetPort: 443,
            headPath: "/generate_204",
            proxyHost: "127.0.0.1",
            proxyPort: proxyPort,
            timeout: 5,
            useTLS: false)

        let evidenceBox = EvidenceBox()
        let outcome = await prober.probe(request) { evidence in
            evidenceBox.set(evidence)
        }

        XCTAssertEqual(outcome, .businessSucceeded, "204 应答判定为业务成功")
        guard let evidence = evidenceBox.evidence else {
            XCTFail("隧道建立后未收到证据")
            return
        }
        XCTAssertEqual(evidence.sourceAddress, "127.0.0.1")
        XCTAssertEqual(evidence.targetHost, "www.gstatic.com")
        XCTAssertEqual(evidence.targetPort, 443)

        // 模拟代理观察到的远端端口（本机源端口）与探测器报告一致。
        try await Task.sleep(nanoseconds: 200_000_000)
        let observed = proxy.observedRemotePorts
        XCTAssertTrue(observed.contains(evidence.sourcePort), "模拟代理应看到探测连接的源端口 \(evidence.sourcePort)，实际 \(observed)")

        // 用该源端口唯一关联出本次探测的 chains。
        let keys = TunnelConnectionCorrelationKeys(evidence: evidence)
        let routes = [
            self.route(id: "other", chains: ["nodeX", "Other"], sourcePort: 40000),
            self.route(id: "probe", chains: ["node", "国外AI", "代理连接", "GOOGLE"], sourcePort: evidence.sourcePort),
        ]
        let matched = TunnelConnectionCorrelator.match(routes: routes, keys: keys)
        XCTAssertEqual(matched?.id, "probe")
        XCTAssertEqual(matched?.chains, ["node", "国外AI", "代理连接", "GOOGLE"])
    }

    /// CONNECT 被拒（非 200）：隧道失败、无证据。
    func testRealProberReportsTunnelFailureOnRejectedConnect() async throws {
        // 用「应答 403 的代理」确定性地模拟隧道建立失败。
        let proxy = try MockConnectProxy(rejectConnect: true)
        let proxyPort = try await proxy.start()
        defer { proxy.stop() }

        let prober = NWConnectionTunnelProber()
        let request = TunnelProbeRequest(
            targetHost: "www.gstatic.com",
            targetPort: 443,
            headPath: "/generate_204",
            proxyHost: "127.0.0.1",
            proxyPort: proxyPort,
            timeout: 3,
            useTLS: false)
        let evidenceBox = EvidenceBox()
        let outcome = await prober.probe(request) { evidence in
            evidenceBox.set(evidence)
        }
        XCTAssertEqual(outcome, .tunnelFailed)
        XCTAssertFalse(evidenceBox.sawEvidence, "隧道未建立不应有证据")
    }
}
