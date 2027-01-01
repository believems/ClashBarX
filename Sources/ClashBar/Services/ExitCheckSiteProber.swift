import Foundation
import Network

// MARK: - 请求与结果

/// 自定义站点探测请求：经本地混合端口建 CONNECT 隧道后发 GET（同一条 TCP 连接）。
struct ExitCheckSiteRequest: Sendable {
    let url: URL
    let proxyHost: String
    let proxyPort: Int
    let timeout: TimeInterval
    /// 站点校验只收 https，生产恒为 true；测试可用明文 GET 直跑隧道。
    let useTLS: Bool

    init(
        url: URL,
        proxyHost: String = "127.0.0.1",
        proxyPort: Int,
        timeout: TimeInterval = 12,
        useTLS: Bool = true)
    {
        self.url = url
        self.proxyHost = proxyHost
        self.proxyPort = proxyPort
        self.timeout = timeout
        self.useTLS = useTLS
    }
}

/// 一次站点探测的结果：HTTP 应答（2xx/4xx/5xx）、拒绝跟随的重定向（3xx）、
/// 隧道失败（CONNECT 未建立）或失败（TLS／读超时等）。`sourcePort` 为隧道建立后
/// 的本地源端口（供日志匹配行精确关联；隧道未建立时为 nil）。
struct ExitCheckSiteProbeOutcome: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case responded(statusCode: Int)
        case redirected(statusCode: Int)
        case tunnelFailed
        case failed
    }

    let kind: Kind
    let body: Data?
    let sourcePort: Int?
}

/// 站点探测器抽象（供测试注入回环模拟代理验证）。
/// `duringTunnel` 在 CONNECT 隧道建立后、连接关闭前被调用一次，用于 /connections 交叉印证。
protocol ExitCheckSiteProbing: Sendable {
    func probe(
        _ request: ExitCheckSiteRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> ExitCheckSiteProbeOutcome
}

// MARK: - NWConnection 实现

/// 基于 NWConnection 的实现：TCP → CONNECT framer →（可选 TLS）→ GET → 有界读应答。
/// 复用件L 的 `ConnectTunnelFramer` 与 `TunnelProbeState`（隧道握手、源端口证据与观察收尾）；
/// 应答完成后不立即断连，等交叉印证收尾（与件F 探测器同一生命周期形态）。
struct NWConnectionExitCheckSiteProber: ExitCheckSiteProbing {
    func probe(
        _ request: ExitCheckSiteRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> ExitCheckSiteProbeOutcome
    {
        guard let targetHost = request.url.host?.trimmedNonEmpty, !targetHost.isEmpty else {
            return ExitCheckSiteProbeOutcome(kind: .failed, body: nil, sourcePort: nil)
        }
        let targetPort = request.url.port ?? 443
        let tunnelRequest = TunnelProbeRequest(
            targetHost: targetHost,
            targetPort: targetPort,
            headPath: request.url.path,
            proxyHost: request.proxyHost,
            proxyPort: request.proxyPort,
            timeout: request.timeout,
            useTLS: request.useTLS)

        let session = ExitSiteFetchSession()
        let evidenceBox = TunnelEvidenceBox()
        let state = TunnelProbeState(request: tunnelRequest) { evidence in
            evidenceBox.set(evidence)
            session.noteTunnelEstablished()
            await duringTunnel(evidence)
        }

        let queue = DispatchQueue(label: "com.clashbarx.exit-site-probe")
        let parameters = NWParameters(tls: nil, tcp: Self.makeTCPParameters())
        let framerOptions = NWProtocolFramer.Options(definition: ConnectTunnelFramer.definition)
        framerOptions[ConnectTunnelFramer.targetOptionKey] = ConnectTargetFormatter.target(targetHost, port: targetPort)
        framerOptions[ConnectTunnelFramer.stateOptionKey] = state
        parameters.defaultProtocolStack.applicationProtocols.insert(framerOptions, at: 0)
        if request.useTLS {
            let tlsOptions = NWProtocolTLS.Options()
            // SNI 服务器名保持不带括号的主机形态。
            sec_protocol_options_set_tls_server_name(tlsOptions.securityProtocolOptions, targetHost)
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
                session.beginFetch(
                    connection: connection,
                    targetHost: ConnectTargetFormatter.hostField(targetHost),
                    url: request.url)
            case .waiting, .preparing, .setup:
                state.noteLocalEndpoint(connection.currentPath?.localEndpoint)
            case .failed, .cancelled:
                session.completeWithoutResponse()
            @unknown default:
                break
            }
        }

        // 总看门狗：隧道与应答两段合计加一秒余量；到期按未完成收尾。
        let watchdog = DispatchWorkItem {
            session.completeWithoutResponse()
        }
        session.setWatchdog(watchdog)
        queue.asyncAfter(
            deadline: .now() + Double(max(1, request.timeout * 2 + 1)),
            execute: watchdog)

        connection.start(queue: queue)
        defer {
            connection.cancel()
            session.cancelWatchdog()
        }

        var outcome = await session.awaitOutcome()
        // 已取消就不再等观察收尾（等待方自身的取消处理器也已就位，双保险）。
        if !Task.isCancelled {
            await state.awaitObservationCompletion(timeout: 2)
        }

        if outcome.sourcePort == nil {
            let sourcePort = evidenceBox.evidence?.sourcePort
            outcome = ExitCheckSiteProbeOutcome(kind: outcome.kind, body: outcome.body, sourcePort: sourcePort)
        }
        return outcome
    }

    private static func makeTCPParameters() -> NWProtocolTCP.Options {
        let options = NWProtocolTCP.Options()
        options.noDelay = true
        return options
    }
}

// MARK: - GET 会话

/// GET 应答的读取与完成判定：读到头部后按 3xx（不跟随）／Content-Length／读满上限收尾；
/// 应答体截断至 16KB（头部另留少量余量）。应答完成后停止接收但不断连（交叉印证需要
/// 隧道存续），由探测器在观察收尾后统一断连。全部完成路径都收口在
/// `absorbLocked`／`completeWithoutResponse` 的单一加锁区，锁外恢复 continuation。
private final class ExitSiteFetchSession: @unchecked Sendable {
    private static let headerAllowanceBytes = 2 * 1024

    private let lock = NSLock()

    private var buffer = Data()
    private var bodyStart: Data.Index?
    private var statusCode: Int?
    private var bodyLengthLimit: Int?
    private var bodyLimit = ExitCheckSiteResponseParser.maximumBodyBytes
    private var readLimit = ExitCheckSiteResponseParser.maximumBodyBytes + ExitSiteFetchSession.headerAllowanceBytes
    private var outcome: ExitCheckSiteProbeOutcome?
    private var continuation: CheckedContinuation<ExitCheckSiteProbeOutcome, Never>?
    private var watchdog: DispatchWorkItem?
    private var tunnelEstablished = false
    private var fetchStarted = false

    func setWatchdog(_ workItem: DispatchWorkItem) {
        self.lock.lock()
        self.watchdog = workItem
        self.lock.unlock()
    }

    func cancelWatchdog() {
        self.lock.lock()
        self.watchdog?.cancel()
        self.lock.unlock()
    }

    func noteTunnelEstablished() {
        self.lock.lock()
        self.tunnelEstablished = true
        self.lock.unlock()
    }

    func beginFetch(connection: NWConnection, targetHost: String, url: URL) {
        self.lock.lock()
        guard !self.fetchStarted, self.outcome == nil else {
            self.lock.unlock()
            return
        }
        self.fetchStarted = true
        self.lock.unlock()

        let headData = Self.getRequestData(
            url: url,
            host: ConnectTargetFormatter.hostHeader(targetHost, port: url.port ?? 443))
        connection.send(
            content: headData,
            contentContext: .defaultMessage,
            isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                self?.receiveResponse(connection: connection)
            })
    }

    private func receiveResponse(connection: NWConnection) {
        connection
            .receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
                guard let self else { return }
                if let data, !data.isEmpty {
                    self.absorb(data)
                }
                if self.isFinished { return }
                // 头部已就绪时的 EOF／错误按已到字节收尾；否则按隧道已否归因失败。
                if isComplete || error != nil {
                    self.completeWithoutResponse()
                    return
                }
                self.receiveResponse(connection: connection)
            }
    }

    private var isFinished: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.outcome != nil
    }

    private func absorb(_ data: Data) {
        let pending: (ExitCheckSiteProbeOutcome, CheckedContinuation<ExitCheckSiteProbeOutcome, Never>)? = self.lock
            .withLock { () -> (ExitCheckSiteProbeOutcome, CheckedContinuation<ExitCheckSiteProbeOutcome, Never>)? in
                guard self.outcome == nil else { return nil }
                self.buffer.append(data)
                if self.buffer.count >= self.readLimit {
                    self.buffer = self.buffer.prefix(self.readLimit) as Data
                }
                let decided = self.decideOutcomeLocked()
                guard let outcome = decided else { return nil }
                return self.registerOutcomeLocked(outcome)
            }
        if let (outcome, continuation) = pending {
            continuation.resume(returning: outcome)
        }
    }

    /// 头部就绪：状态行与 Content-Length；3xx 直接判重定向（拒绝一切重定向，不跟随）。
    private func decideOutcomeLocked() -> ExitCheckSiteProbeOutcome? {
        if self.bodyStart == nil, let range = self.buffer.range(of: Data("\r\n\r\n".utf8)) {
            self.bodyStart = range.upperBound
            let headerText = String(data: self.buffer[..<range.lowerBound], encoding: .utf8) ?? ""
            let lines = headerText.components(separatedBy: "\r\n")
            let parts = (lines.first ?? "").split(separator: " ")
            self.statusCode = parts.count >= 2 ? Int(parts[1]) : nil

            for line in lines.dropFirst() {
                guard line.lowercased().hasPrefix("content-length:") else { continue }
                let value = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
                    .last?
                    .trimmingCharacters(in: .whitespaces)
                self.bodyLengthLimit = value.flatMap(Int.init)
            }
        }

        guard let bodyStart, let statusCode else { return nil }
        if (300...399).contains(statusCode) {
            return ExitCheckSiteProbeOutcome(kind: .redirected(statusCode: statusCode), body: nil, sourcePort: nil)
        }
        let bodyData = self.buffer[bodyStart...]
        let satisfied: Bool = if let limit = self.bodyLengthLimit {
            bodyData.count >= min(limit, self.bodyLimit)
        } else {
            bodyData.count >= self.bodyLimit
        }
        if satisfied {
            return Self.respondedOutcome(statusCode: statusCode, body: bodyData, limit: self.bodyLimit)
        }
        return nil
    }

    /// EOF／错误／超时的收尾：头部已就绪按已到字节收为应答，否则按隧道已否归因。
    func completeWithoutResponse() {
        let pending: (ExitCheckSiteProbeOutcome, CheckedContinuation<ExitCheckSiteProbeOutcome, Never>)? = self.lock
            .withLock { () -> (ExitCheckSiteProbeOutcome, CheckedContinuation<ExitCheckSiteProbeOutcome, Never>)? in
                guard self.outcome == nil else { return nil }
                let outcome: ExitCheckSiteProbeOutcome
                if let bodyStart, let statusCode {
                    outcome = Self.respondedOutcome(
                        statusCode: statusCode, body: self.buffer[bodyStart...], limit: self.bodyLimit)
                } else {
                    let kind: ExitCheckSiteProbeOutcome.Kind = self.tunnelEstablished ? .failed : .tunnelFailed
                    outcome = ExitCheckSiteProbeOutcome(kind: kind, body: nil, sourcePort: nil)
                }
                return self.registerOutcomeLocked(outcome)
            }
        if let (outcome, continuation) = pending {
            continuation.resume(returning: outcome)
        }
    }

    /// 锁内登记完成：置 outcome、撤看门狗、取走等待方；返回待锁外恢复的对。
    private func registerOutcomeLocked(
        _ outcome: ExitCheckSiteProbeOutcome) -> (ExitCheckSiteProbeOutcome, CheckedContinuation<
        ExitCheckSiteProbeOutcome,
        Never,
    >)? {
        self.outcome = outcome
        self.watchdog?.cancel()
        let continuation = self.continuation
        self.continuation = nil
        guard let continuation else { return nil }
        return (outcome, continuation)
    }

    private static func respondedOutcome(statusCode: Int, body: Data, limit: Int) -> ExitCheckSiteProbeOutcome {
        ExitCheckSiteProbeOutcome(
            kind: .responded(statusCode: statusCode),
            body: body.prefix(limit) as Data,
            sourcePort: nil)
    }

    func awaitOutcome() async -> ExitCheckSiteProbeOutcome {
        // 取消即收尾（M5）：onCancel 同步完成结果，探测器的 defer 随后断连并撤看门狗。
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<ExitCheckSiteProbeOutcome, Never>) in
                let pending = self.lock.withLock {
                    () -> (ExitCheckSiteProbeOutcome, CheckedContinuation<ExitCheckSiteProbeOutcome, Never>)? in
                    if let outcome = self.outcome {
                        return (outcome, continuation)
                    }
                    self.continuation = continuation
                    return nil
                }
                if let (outcome, continuation) = pending {
                    continuation.resume(returning: outcome)
                }
            }
        } onCancel: {
            self.completeWithoutResponse()
        }
    }

    private static func getRequestData(url: URL, host: String) -> Data {
        var path = url.path.isEmpty ? "/" : (url.path.hasPrefix("/") ? url.path : "/" + url.path)
        if let query = url.query {
            path += "?\(query)"
        }
        let request = "GET \(path) HTTP/1.1\r\n"
            + "Host: \(host)\r\n"
            + "User-Agent: ClashBarX-ExitCheck\r\n"
            + "Accept: */*\r\n"
            + "Connection: close\r\n\r\n"
        return request.data(using: .utf8)!
    }
}

/// 跨 @Sendable 闭包传递隧道证据的盒子。
private final class TunnelEvidenceBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: TunnelProbeEvidence?

    var evidence: TunnelProbeEvidence? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.stored
    }

    func set(_ evidence: TunnelProbeEvidence) {
        self.lock.lock()
        if self.stored == nil {
            self.stored = evidence
        }
        self.lock.unlock()
    }
}
