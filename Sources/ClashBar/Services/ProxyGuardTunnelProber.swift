import Foundation
import Network
import Security

// v1.5 件L L1 守护第二道闸（CORE_UPGRADE_SPEC r10）：对本次真实探测建立 CONNECT 隧道，
// 在同一条 TCP 连接上完成 TLS 握手与 HEAD 判定；隧道存续期间由调用方取完整 /connections
// 并按本机源端口等键唯一关联出这一次探测的 chains。200 Connection established 不算业务成功。

/// 一次隧道探测的请求参数。
struct TunnelProbeRequest: Sendable {
    let targetHost: String
    let targetPort: Int
    /// HEAD 请求路径（含前导斜杠）。
    let headPath: String
    let proxyHost: String
    let proxyPort: Int
    let timeout: TimeInterval
    /// 测试可用明文 HEAD 直跑隧道（生产恒为 true，走系统信任评估）。
    let useTLS: Bool

    init(
        targetHost: String,
        targetPort: Int = 443,
        headPath: String = "/generate_204",
        proxyHost: String = "127.0.0.1",
        proxyPort: Int,
        timeout: TimeInterval = 6,
        useTLS: Bool = true)
    {
        self.targetHost = targetHost
        self.targetPort = targetPort
        self.headPath = headPath.hasPrefix("/") ? headPath : "/" + headPath
        self.proxyHost = proxyHost
        self.proxyPort = proxyPort
        self.timeout = timeout
        self.useTLS = useTLS
    }
}

/// 隧道证据：本机源地址（nil＝未取到可靠地址，关联退化为不按地址核对）与临时源端口、
/// 目标主机与端口、网络。
struct TunnelProbeEvidence: Equatable, Sendable {
    let sourceAddress: String?
    let sourcePort: Int
    let targetHost: String
    let targetPort: Int
    let network: String
}

enum TunnelProbeOutcome: Equatable, Sendable {
    /// HEAD 判定 2xx。
    case businessSucceeded
    /// 隧道已建立但业务请求失败（非 2xx、TLS 错误、超时）。
    case businessFailed
    /// CONNECT 隧道未建立（代理不可达或拒绝）——无证据可用。
    case tunnelFailed
}

/// 隧道探测器抽象（供测试注入回环模拟代理验证源端口关联）。
/// `duringTunnel` 在 CONNECT 隧道建立后、连接关闭前被调用一次，用于取 /connections。
protocol TunnelProbing: Sendable {
    func probe(
        _ request: TunnelProbeRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> TunnelProbeOutcome
}

/// 唯一关联键（纯逻辑）：按本机源地址（nil＝地址不可靠、不参与核对，退化为按
/// 临时源端口、目标主机与端口、网络关联）、临时源端口、目标主机与端口、网络匹配，
/// 并要求连接经具名入站（混合端口监听器）。
struct TunnelConnectionCorrelationKeys: Equatable, Sendable {
    let sourceAddress: String?
    let sourcePort: Int
    let targetHost: String
    let targetPort: Int
    let network: String

    init(evidence: TunnelProbeEvidence) {
        self.sourceAddress = evidence.sourceAddress
        self.sourcePort = evidence.sourcePort
        self.targetHost = evidence.targetHost
        self.targetPort = evidence.targetPort
        self.network = evidence.network
    }
}

/// 按关联键在 /connections 路由快照中唯一匹配本次探测的连接；无唯一匹配返回 nil。
enum TunnelConnectionCorrelator {
    static func match(
        routes: [ConnectionRoutesSnapshot.Route],
        keys: TunnelConnectionCorrelationKeys) -> ConnectionRoutesSnapshot.Route?
    {
        let matches = routes.filter { route in
            guard let metadata = route.metadata else { return false }
            // Inner 连接（内核自用）不属于任何一次业务探测。
            // 源地址键为 nil 时（取不到可靠地址）退化为不按地址核对。
            if let requiredAddress = keys.sourceAddress {
                guard metadata.sourceIP?.trimmedNonEmpty == requiredAddress else { return false }
            }
            guard route.type != "Inner",
                  metadata.sourcePort == keys.sourcePort,
                  metadata.host?.trimmedNonEmpty == keys.targetHost,
                  metadata.destinationPort == keys.targetPort,
                  (metadata.network?.trimmedNonEmpty ?? "tcp") == keys.network
            else { return false }
            // 本次探测经混合端口入站；无入站名的连接（TUN 等）不属于本次探测。
            return metadata.inboundName?.trimmedNonEmpty != nil
        }
        // 无唯一匹配（同域并发、空表、接口错误由调用方先排除）不算本次探测。
        guard matches.count == 1, let matched = matches.first else { return nil }
        return matched
    }
}

/// 基于 NWConnection 的实现：TCP → CONNECT framer →（可选 TLS）→ HEAD，全程同一条连接。
/// TLS 的服务器名取自目标主机并走系统默认信任评估（不关闭证书校验）。
struct NWConnectionTunnelProber: TunnelProbing {
    func probe(
        _ request: TunnelProbeRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> TunnelProbeOutcome
    {
        let state = TunnelProbeState(request: request, duringTunnel: duringTunnel)
        let queue = DispatchQueue(label: "com.clashbarx.tunnel-probe")

        let parameters = NWParameters(tls: nil, tcp: Self.makeTCPParameters())
        let framerOptions = NWProtocolFramer.Options(definition: ConnectTunnelFramer.definition)
        framerOptions[ConnectTunnelFramer.targetOptionKey] = ConnectTargetFormatter.target(
            request.targetHost,
            port: request.targetPort)
        framerOptions[ConnectTunnelFramer.stateOptionKey] = state
        parameters.defaultProtocolStack.applicationProtocols.insert(framerOptions, at: 0)
        if request.useTLS {
            let tlsOptions = NWProtocolTLS.Options()
            sec_protocol_options_set_tls_server_name(tlsOptions.securityProtocolOptions, request.targetHost)
            parameters.defaultProtocolStack.applicationProtocols.insert(tlsOptions, at: 0)
        }

        let connection = NWConnection(
            to: .hostPort(
                host: NWEndpoint.Host(request.proxyHost),
                port: NWEndpoint.Port(rawValue: UInt16(clamping: request.proxyPort))!),
            using: parameters)
        connection.stateUpdateHandler = { connectionState in
            switch connectionState {
            case .ready:
                state.noteLocalEndpoint(connection.currentPath?.localEndpoint)
                state.startHeadPhase(connection: connection, queue: queue)
            case .failed:
                state.complete(state.isEstablished ? .businessFailed : .tunnelFailed)
            case .waiting:
                state.noteLocalEndpoint(connection.currentPath?.localEndpoint)
            case .preparing, .setup:
                state.noteLocalEndpoint(connection.currentPath?.localEndpoint)
            case .cancelled:
                state.completeIfPending(state.isEstablished ? .businessFailed : .tunnelFailed)
            @unknown default:
                break
            }
        }

        // 总看门狗：隧道与业务两段合计加一秒余量；到期按已建立与否归因。
        let watchdog = DispatchWorkItem {
            state.complete(state.isEstablished ? .businessFailed : .tunnelFailed)
            connection.cancel()
        }
        state.setWatchdog(watchdog)
        queue.asyncAfter(
            deadline: .now() + Double(max(1, request.timeout * 2 + 1)),
            execute: watchdog)

        connection.start(queue: queue)
        defer {
            connection.cancel()
            state.cancelWatchdog()
        }

        let outcome = await state.awaitOutcome()

        // 隧道存续期内的观察（/connections 取数）允许收尾后再关闭连接。
        await state.awaitObservationCompletion(timeout: 2)
        return outcome
    }

    private static func makeTCPParameters() -> NWProtocolTCP.Options {
        let options = NWProtocolTCP.Options()
        options.noDelay = true
        return options
    }
}

/// CONNECT 握手 framer：start 发 CONNECT，收到 2xx 应答后 markReady 并转直通；
/// 非 2xx 视为隧道失败。握手后的字节双向原样透传（TLS 与 HEAD 都在其上）。
final class ConnectTunnelFramer: NWProtocolFramerImplementation {
    static var label: String { "clashbarx-connect-tunnel" }
    static let definition = NWProtocolFramer.Definition(implementation: ConnectTunnelFramer.self)
    static let targetOptionKey = "clashbarx.connect.target"
    static let stateOptionKey = "clashbarx.connect.state"

    private var headerBuffer = Data()
    private var handshakeDone = false

    init(framer: NWProtocolFramer.Instance) {}

    func start(framer: NWProtocolFramer.Instance) -> NWProtocolFramer.StartResult {
        guard let target = framer.options[Self.targetOptionKey] as? String else {
            framer.markFailed(error: nil)
            return .willMarkReady
        }
        let request = "CONNECT \(target) HTTP/1.1\r\nHost: \(target)\r\n\r\n"
        framer.writeOutput(data: request.data(using: .utf8)!)
        return .willMarkReady
    }

    func handleInput(framer: NWProtocolFramer.Instance) -> Int {
        if self.handshakeDone {
            framer.passThroughInput()
            return 0
        }

        let terminator = Data("\r\n\r\n".utf8)
        var headerRange: Range<Data.Index>?
        _ = framer.parseInput(minimumIncompleteLength: 4, maximumLength: 16 * 1024) { buffer, _ -> Int in
            guard let buffer, !buffer.isEmpty else { return 0 }
            let chunk = Data(bytes: buffer.baseAddress!, count: buffer.count)
            self.headerBuffer.append(chunk)
            if let range = self.headerBuffer.range(of: terminator) {
                headerRange = range
                return buffer.count
            }
            return 0
        }

        guard let range = headerRange else { return 0 }
        let header = String(data: self.headerBuffer[..<range.lowerBound], encoding: .utf8) ?? ""
        let firstLine = header.split(separator: "\r\n").first.map(String.init) ?? ""
        let state = framer.options[Self.stateOptionKey] as? TunnelProbeState
        self.handshakeDone = true
        self.headerBuffer.removeAll()

        if firstLine.contains(" 200 ") {
            state?.markEstablished(localEndpoint: framer.local)
            framer.markReady()
            framer.passThroughInput()
        } else {
            state?.markEstablishmentFailed()
            framer.markFailed(error: nil)
        }
        return 0
    }

    func handleOutput(
        framer: NWProtocolFramer.Instance,
        message: NWProtocolFramer.Message,
        messageLength: Int,
        isComplete: Bool)
    {
        // 直通：应用层字节（TLS 记录或明文 HEAD）原样下传（实证验证过的写法）。
        _ = framer.parseOutput(minimumIncompleteLength: 1, maximumLength: 1 << 20) { buffer, _ -> Int in
            guard let buffer, !buffer.isEmpty else { return 0 }
            framer.writeOutput(data: Data(bytes: buffer.baseAddress!, count: buffer.count))
            return buffer.count
        }
    }

    func stop(framer: NWProtocolFramer.Instance) -> Bool { true }
    func cleanup(framer: NWProtocolFramer.Instance) {}
    func wakeup(framer: NWProtocolFramer.Instance) {}
    func sleep(framer: NWProtocolFramer.Instance) {}
}

/// 探测状态盒：连接回调（串行队列）与 async 等待方之间的同步点。
final class TunnelProbeState: @unchecked Sendable {
    private let lock = NSLock()
    private let request: TunnelProbeRequest
    private let duringTunnel: @Sendable (TunnelProbeEvidence) async -> Void

    private var established = false
    private var localEndpoint: NWEndpoint?
    private var observationTask: Task<Void, Never>?
    private var outcome: TunnelProbeOutcome?
    private var outcomeContinuation: CheckedContinuation<TunnelProbeOutcome, Never>?
    private var observationSignal: [CheckedContinuation<Void, Never>] = []
    private var observationDone = false
    private var observationWaiterCancelled = false
    private var watchdog: DispatchWorkItem?
    private var headStarted = false

    init(request: TunnelProbeRequest, duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) {
        self.request = request
        self.duringTunnel = duringTunnel
    }

    var isEstablished: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.established
    }

    // MARK: - Callback side（串行队列）

    func noteLocalEndpoint(_ endpoint: NWEndpoint?) {
        guard let endpoint else { return }
        self.lock.lock()
        if self.localEndpoint == nil {
            self.localEndpoint = endpoint
        }
        self.lock.unlock()
    }

    func markEstablished(localEndpoint: NWEndpoint?) {
        self.noteLocalEndpoint(localEndpoint)
        var evidenceToObserve: TunnelProbeEvidence?
        self.lock.lock()
        guard !self.established else {
            self.lock.unlock()
            return
        }
        self.established = true
        if let endpoint = self.localEndpoint, let evidence = Self.evidence(endpoint: endpoint, request: self.request) {
            evidenceToObserve = evidence
        }
        let closure = self.duringTunnel
        self.lock.unlock()

        guard let evidence = evidenceToObserve else { return }
        let task = Task {
            await closure(evidence)
            self.markObservationDone()
        }
        self.lock.lock()
        self.observationTask = task
        self.lock.unlock()
    }

    func markEstablishmentFailed() {
        self.lock.lock()
        self.established = false
        self.lock.unlock()
    }

    func startHeadPhase(connection: NWConnection, queue: DispatchQueue) {
        self.lock.lock()
        guard self.established, self.outcome == nil, !self.headStarted else {
            self.lock.unlock()
            return
        }
        self.headStarted = true
        self.lock.unlock()

        let request = self.request
        let headData = Self.headRequestData(
            host: ConnectTargetFormatter.hostHeader(request.targetHost, port: request.targetPort),
            path: request.headPath)
        connection.send(
            content: headData,
            contentContext: .defaultMessage,
            isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                self?.receiveHeadResponse(connection: connection)
            })
    }

    private func receiveHeadResponse(connection: NWConnection) {
        connection
            .receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
                guard let self else { return }
                let text = data.flatMap { String(data: $0.prefix(256), encoding: .utf8) } ?? ""
                if let statusLine = text.split(separator: "\r\n").first.map(String.init),
                   !statusLine.isEmpty
                {
                    self.complete(Self.is2xx(statusLine: statusLine) ? .businessSucceeded : .businessFailed)
                    return
                }
                if isComplete || error != nil {
                    self.complete(.businessFailed)
                    return
                }
                self.receiveHeadResponse(connection: connection)
            }
    }

    func cancelWatchdog() {
        self.lock.lock()
        self.watchdog?.cancel()
        self.lock.unlock()
    }

    func setWatchdog(_ workItem: DispatchWorkItem) {
        self.lock.lock()
        self.watchdog = workItem
        self.lock.unlock()
    }

    // MARK: - Outcome & observation

    func complete(_ outcome: TunnelProbeOutcome) {
        self.lock.lock()
        guard self.outcome == nil else {
            self.lock.unlock()
            return
        }
        self.outcome = outcome
        let continuation = self.outcomeContinuation
        self.outcomeContinuation = nil
        self.lock.unlock()
        continuation?.resume(returning: outcome)
    }

    func completeIfPending(_ outcome: TunnelProbeOutcome) {
        self.complete(outcome)
    }

    private static func is2xx(statusLine: String) -> Bool {
        // "HTTP/1.1 204 No Content" → 状态码字段。
        let parts = statusLine.split(separator: " ")
        guard parts.count >= 2, let code = Int(parts[1]) else { return false }
        return (200..<300).contains(code)
    }

    private static func headRequestData(host: String, path: String) -> Data {
        let request = "HEAD \(path) HTTP/1.1\r\n"
            + "Host: \(host)\r\n"
            + "User-Agent: ClashBarX-ProxyGuard\r\n"
            + "Accept: */*\r\n"
            + "Connection: close\r\n\r\n"
        return request.data(using: .utf8)!
    }

    private static func evidence(endpoint: NWEndpoint, request: TunnelProbeRequest) -> TunnelProbeEvidence? {
        guard case let .hostPort(host, port) = endpoint else { return nil }
        // 源地址只认枚举具名的 IPv4/IPv6（标准文本形式）；经名称解析的端点不提供可靠
        // 地址，取不到时留 nil——关联退化为按源端口/目标/网络核对，绝不依赖
        // debugDescription 之类的非契约调试输出。
        guard port.rawValue > 0 else { return nil }
        return TunnelProbeEvidence(
            sourceAddress: Self.normalizedAddress(host),
            sourcePort: Int(port.rawValue),
            targetHost: request.targetHost,
            targetPort: request.targetPort,
            network: "tcp")
    }

    private static func normalizedAddress(_ host: NWEndpoint.Host) -> String? {
        switch host {
        case let .ipv4(address):
            "\(address)"
        case let .ipv6(address):
            "\(address)"
        case .name:
            nil
        @unknown default:
            nil
        }
    }

    private func markObservationDone() {
        self.lock.lock()
        self.observationDone = true
        let waiters = self.observationSignal
        self.observationSignal = []
        self.lock.unlock()
        waiters.forEach { $0.resume() }
    }

    // MARK: - Await side

    func awaitOutcome() async -> TunnelProbeOutcome {
        await withCheckedContinuation { (continuation: CheckedContinuation<TunnelProbeOutcome, Never>) in
            self.lock.lock()
            if let outcome = self.outcome {
                self.lock.unlock()
                continuation.resume(returning: outcome)
                return
            }
            self.outcomeContinuation = continuation
            self.lock.unlock()
        }
    }

    func awaitObservationCompletion(timeout: TimeInterval) async {
        guard self.hasPendingObservation() else { return }

        let done = await withTaskGroup(of: Bool.self) { group in
            group.addTask { [weak self] in
                guard let self else { return true }
                // 取消时直接放行等待方（观察任务随后自行收尾），不再悬挂到观察完成
                // 或超时；未取消路径与原行为完全一致。
                await withTaskCancellationHandler {
                    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                        self.registerObservationWaiter(continuation)
                    }
                } onCancel: {
                    self.cancelObservationWaiter()
                }
                return true
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(max(1, timeout)) * 1_000_000_000)
                return false
            }
            let first = await group.next() ?? false
            group.cancelAll()
            return first
        }
        if !done {
            // 超时放行：观察任务自带 API 超时，最终自行收尾。
        }
    }

    private func hasPendingObservation() -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.observationTask != nil && !self.observationDone
    }

    private func registerObservationWaiter(_ continuation: CheckedContinuation<Void, Never>) {
        self.lock.lock()
        if self.observationDone {
            self.lock.unlock()
            continuation.resume()
            return
        }
        if self.observationWaiterCancelled {
            self.lock.unlock()
            continuation.resume()
            return
        }
        self.observationSignal.append(continuation)
        self.lock.unlock()
    }

    /// 取消等待：已注册的等待方直接放行；尚未注册则置标志，注册时立即放行。
    /// 与 `markObservationDone`／注册同锁互斥，每个 continuation 只被恢复一次。
    private func cancelObservationWaiter() {
        let waiter: CheckedContinuation<Void, Never>? = self.lock.withLock {
            if self.observationDone {
                return nil
            }
            if let index = self.observationSignal.indices.first {
                return self.observationSignal.remove(at: index)
            }
            self.observationWaiterCancelled = true
            return nil
        }
        waiter?.resume()
    }
}
