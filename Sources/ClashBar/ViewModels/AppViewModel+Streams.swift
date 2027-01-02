import Foundation

@MainActor
extension AppViewModel {
    enum StreamKind: CaseIterable, Hashable {
        case traffic
        case memory
        case connections
        case logs

        var key: String {
            switch self {
            case .traffic: "traffic"
            case .memory: "memory"
            case .connections: "connections"
            case .logs: "logs"
            }
        }

        var label: String {
            switch self {
            case .traffic: "app.stream.label.traffic"
            case .memory: "app.stream.label.memory"
            case .connections: "app.stream.label.connections"
            case .logs: "app.stream.label.logs"
            }
        }
    }

    func configureStreamCoordinator() {
        streamCoordinator.shouldReconnect = { [weak self] in
            guard let self else { return false }
            if self.networkReachabilityStatus == .offline {
                return false
            }
            // 核心切换（启动/重启/停止）进行中不自动重连：连接由「先拆自家连接→再停内核」
            // 的顺序显式管理（launchCore），此刻重连会被随后的停内核再次掐断，
            // 徒增服务端 TIME_WAIT 残留；流在 bootstrap 完成后统一重启。
            return (self.isRemoteTarget || self.processManager.isRunning) && !self.isCoreActionProcessing
        }
        streamCoordinator.onDisconnect = { [weak self] key, message in
            guard let self else { return }
            if self.isRemoteTarget {
                switch key {
                case StreamKind.traffic.key:
                    self.resetPendingTrafficSnapshotState()
                    self.traffic = TrafficSnapshot(up: 0, down: 0)
                case StreamKind.memory.key:
                    self.memory = MemorySnapshot(inuse: 0)
                case StreamKind.connections.key:
                    self.connectionsStore.connections = []
                    self.connectionsStore.connectionsCount = 0
                default:
                    break
                }
            }
            // 评审 M-2（重修，按发起来源）：仅看门狗发起的那次重建尝试错误受 10 分钟
            // 窗口节流（上方数据清零等状态处置不受影响）。
            if key == StreamKind.traffic.key, self.consumeTrafficStreamWatchdogErrorLogSuppression() {
                return
            }
            let label = StreamKind.allCases.first(where: { $0.key == key })?.label ?? key
            self.appendLog(
                level: "error", message: tr("log.stream.disconnected", tr(label), message))
        }
        streamCoordinator.onStartError = { [weak self] key, error in
            guard let self else { return }
            if key == StreamKind.traffic.key, self.consumeTrafficStreamWatchdogErrorLogSuppression() {
                return
            }
            let label = StreamKind.allCases.first(where: { $0.key == key })?.label ?? key
            self.appendLog(
                level: "error",
                message: tr("log.stream.start_failed", tr(label), error.localizedDescription))
        }
    }

    func startStream(
        kind: StreamKind,
        preserveReconnectState: Bool = false,
        makeWebSocket: @escaping (MihomoAPIService) throws -> URLSessionWebSocketTask,
        onPayload: @escaping (Data) async -> Void)
    {
        if kind == .connections {
            currentConnectionsStreamIntervalMilliseconds = nil
        }
        if kind == .logs {
            currentLogsStreamLevel = nil
        }
        if kind == .traffic {
            self.resetPendingTrafficSnapshotState()
        }

        if !preserveReconnectState {
            streamCoordinator.clearReconnectState(for: kind.key)
        }

        streamCoordinator.start(
            key: kind.key,
            makeWebSocket: { [weak self] in
                guard let self else { throw CancellationError() }
                let client = try self.clientOrThrow()
                return try makeWebSocket(client)
            },
            onPayload: onPayload,
            normalizePayload: { message in
                StreamCoordinator.normalizeWebSocketPayload(message)
            })
    }

    func cancelStream(_ kind: StreamKind, resetReconnectState: Bool = true) {
        streamCoordinator.cancel(key: kind.key, resetReconnectState: resetReconnectState)
        if kind == .connections {
            currentConnectionsStreamIntervalMilliseconds = nil
        }
        if kind == .logs {
            currentLogsStreamLevel = nil
        }
        if kind == .traffic {
            self.resetPendingTrafficSnapshotState()
        }
    }

    func webSocketTask(for kind: StreamKind) -> URLSessionWebSocketTask? {
        streamCoordinator.webSocketTask(for: kind.key)
    }

    func startTrafficStream(initiatedByWatchdog: Bool = false) {
        // 评审 M-2（按发起来源）：记录本次重建尝试是否由看门狗发起，供错误日志节流判定；
        // 不带参调用即清标记，杜绝残留。
        self.trafficStreamErrorLogWatchdogAttempt = initiatedByWatchdog
        self.startStream(
            kind: .traffic,
            makeWebSocket: { try $0.makeWebSocketTask(for: .traffic) },
            onPayload: { [weak self] payload in
                self?.handleTrafficStreamPayload(payload)
            })
    }

    /// traffic 流收包处理——首包＝该次尝试已成功，清看门狗错误日志标记；
    /// 暂存速率快照并按节拍冲刷（闭包仅转调本方法，抽出使首包路径可测）。
    func handleTrafficStreamPayload(_ payload: Data) {
        self.trafficStreamErrorLogWatchdogAttempt = false
        self.pendingTrafficPayload = payload
        self.flushPendingTrafficSnapshotIfNeeded()
    }

    func flushPendingTrafficSnapshotIfNeeded(immediately: Bool = false) {
        guard self.pendingTrafficPayload != nil else { return }
        if immediately {
            self.publishPendingTrafficSnapshot()
            return
        }
        self.schedulePendingTrafficSnapshotPublishIfNeeded()
    }

    func startMemoryStream() {
        self.startDecodableStream(
            kind: .memory,
            makeWebSocket: { try $0.makeWebSocketTask(for: .memory) },
            onDecoded: { [weak self] (snapshot: MemorySnapshot) in
                guard let self else { return }
                memory = snapshot
                self.ingestMemorySample(snapshot.inuse)
            })
    }

    func enableTrafficStatisticsProcessMatching() async {
        guard !self.isRemoteTarget else { return }
        do {
            try await self.clientOrThrow().requestNoResponse(
                .patchConfigs(body: ["find-process-mode": .string("always")]))
        } catch {
            self.appendLog(
                level: "warning",
                message: self.tr("log.statistics.process_matching_failed", error.localizedDescription))
        }
    }

    func startConnectionsStream(intervalMilliseconds: Int? = nil) {
        let service = self.connectionStatisticsService
        var needsProcessMatching = true
        self.startStream(
            kind: .connections,
            makeWebSocket: {
                try $0.makeWebSocketTask(for: .connections(interval: intervalMilliseconds))
            },
            onPayload: { [weak self] payload in
                guard !Task.isCancelled, let self else { return }
                if needsProcessMatching {
                    needsProcessMatching = false
                    // The first frame confirms the controller is ready to accept the config patch.
                    await self.enableTrafficStatisticsProcessMatching()
                }
                let connectionsVisible = self.isPanelPresented && self.activeMenuTab == .connections
                let dimension = connectionsVisible && self.connectionsStore.showsStatistics
                    ? self.connectionsStore.statisticsDimension : nil
                guard let update = try? await service.process(
                    payload,
                    includeConnections: connectionsVisible && !self.connectionsStore.showsStatistics,
                    statisticsDimension: dimension),
                    !Task.isCancelled,
                    service === self.connectionStatisticsService
                else { return }
                self.applyConnectionsUpdate(update)
            })
        currentConnectionsStreamIntervalMilliseconds = intervalMilliseconds
    }

    func startLogsStream() {
        let level = self.logsStreamLevelFilter()
        self.startStream(
            kind: .logs,
            makeWebSocket: { try $0.makeWebSocketTask(for: .logs(level: level)) },
            onPayload: { [weak self] payload in
                guard let self else { return }
                if let line = decodeLogLinePayload(payload) {
                    appendMihomoLog(level: line.level, message: line.message)
                }
            })
        currentLogsStreamLevel = level
    }

    func logsStreamLevelFilter() -> String? {
        if self.isRemoteTarget { return self.remoteConfig?.logLevel?.trimmedNonEmpty }
        let runtimeLevel = self.logLevel.trimmed.lowercased()
        if ConfigLogLevel(rawValue: runtimeLevel) != nil {
            return runtimeLevel
        }

        let level = self.settingsLogLevel.trimmed.lowercased()
        guard ConfigLogLevel(rawValue: level) != nil else { return nil }
        return level
    }

    func refreshLogsStreamLevelIfNeeded() {
        guard self.webSocketTask(for: .logs) != nil,
              currentLogsStreamLevel != self.logsStreamLevelFilter() else { return }
        self.startLogsStream()
    }

    private func schedulePendingTrafficSnapshotPublishIfNeeded() {
        guard self.trafficDecodeTask == nil else { return }

        let elapsed = Date().timeIntervalSince(self.lastTrafficDecodeAt)
        let publishInterval = Double(self.trafficPublishIntervalNanoseconds) / 1_000_000_000
        if elapsed >= publishInterval {
            self.publishPendingTrafficSnapshot()
            return
        }

        let remainingDelay = max(0.01, publishInterval - elapsed)
        let remainingNanoseconds = UInt64(remainingDelay * 1_000_000_000)
        self.trafficDecodeTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: remainingNanoseconds)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.publishPendingTrafficSnapshot()
        }
    }

    private func publishPendingTrafficSnapshot() {
        self.trafficDecodeTask?.cancel()
        self.trafficDecodeTask = nil

        guard let payload = self.pendingTrafficPayload else { return }
        self.pendingTrafficPayload = nil

        guard let snapshot = try? self.streamJSONDecoder.decode(TrafficSnapshot.self, from: payload)
        else {
            return
        }
        self.lastTrafficDecodeAt = Date()
        self.applyTrafficSnapshot(snapshot)

        if self.pendingTrafficPayload != nil {
            self.schedulePendingTrafficSnapshotPublishIfNeeded()
        }
    }

    private func applyTrafficSnapshot(_ snapshot: TrafficSnapshot) {
        self.traffic = snapshot
        guard self.isPanelPresented else { return }
        self.updateTrafficTotals(from: snapshot)
    }

    private func resetPendingTrafficSnapshotState() {
        self.trafficDecodeTask?.cancel()
        self.trafficDecodeTask = nil
        self.pendingTrafficPayload = nil
        self.lastTrafficDecodeAt = .distantPast
    }

    private func applyConnectionsUpdate(_ update: ConnectionStatisticsUpdate) {
        guard self.isPanelPresented else { return }

        self.connectionsStore.uploadTotal = update.uploadTotal
        self.connectionsStore.downloadTotal = update.downloadTotal
        if self.activeMenuTab == .proxy || self.activeMenuTab == .connections,
           self.connectionsStore.connectionsCount != update.totalCount
        {
            self.connectionsStore.connectionsCount = update.totalCount
        }

        guard self.activeMenuTab == .connections else { return }
        if !self.connectionsStore.showsStatistics {
            // v1.4.0 件E A15：远程仪表盘全量，本地状态区保留有界尾部。
            let retained = self.isRemoteTarget
                ? update.connections
                : update.connections.map { Array($0.prefix(ConnectionsSnapshot.retainedConnectionLimit)) }
            if let connections = retained, self.connectionsStore.connections != connections {
                self.connectionsStore.connections = connections
            }
        }
        if self.connectionsStore.showsStatistics,
           let statistics = update.statistics,
           statistics.dimension == self.connectionsStore.statisticsDimension,
           self.connectionsStore.statistics != statistics
        {
            self.connectionsStore.statistics = statistics
        }
    }

    func startDecodableStream<Payload: Decodable>(
        kind: StreamKind,
        makeWebSocket: @escaping (MihomoAPIService) throws -> URLSessionWebSocketTask,
        onDecoded: @escaping (Payload) -> Void)
    {
        self.startStream(
            kind: kind,
            makeWebSocket: makeWebSocket,
            onPayload: { [weak self] payload in
                guard let self, let decoded = try? self.streamJSONDecoder.decode(Payload.self, from: payload)
                else {
                    return
                }
                onDecoded(decoded)
            })
    }

    func decodeLogLinePayload(_ payload: Data) -> (level: String, message: String)? {
        if let log = try? self.streamJSONDecoder.decode(LogLine.self, from: payload) {
            let level = (log.type?.isEmpty == false) ? (log.type ?? "info") : "info"
            let message = log.payload?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !message.isEmpty {
                return (level: level, message: message)
            }
        }

        if let response = try? self.streamJSONDecoder.decode(LogsResponse.self, from: payload),
           let first = response.logs?.first
        {
            let level = (first.type?.isEmpty == false) ? (first.type ?? "info") : "info"
            let message = first.payload?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !message.isEmpty {
                return (level: level, message: message)
            }
        }

        if let text = String(data: payload, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty
        {
            return (level: "info", message: text)
        }

        return nil
    }
}
