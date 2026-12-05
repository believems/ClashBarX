import AppKit
import Foundation

// 自动代理守护：周期性经当前代理端口探测外网连通性，失败后按
// 「组内/跨组切换 → 订阅自愈」恢复（BOSS 2026-11-24 定档；2026-12-06 v2 六项：
// 快速失败确认、拨号错误即时触发、恢复快速重试、跨组应急切换、订阅就绪等待
// 与桌面通知）。
//
// - 探测：经本地混合端口对 204 URL 发 HEAD 请求，非 2xx / 超时 / 错误均视为不可用；
//   失败后不再等整个周期，按 10 秒、20 秒快速复测确认，把确认时间从
//   「周期 × 失败阈值」缩到半分钟内，同时过滤单次抖动。
// - 即时触发：内核日志里 TCP 走代理的拨号错误在时间窗内激增时立即探测一次
//   （只触发探测、以探测结果为准，防误判）；守护开启时日志流保持常开。
// - 恢复：对 Selector 组，当前选项不可用而组内有可用选项（节点或子组）时切换到最快
//   的一个；全部组无可用节点时更新全部订阅、轮询等待就绪（最多 60 秒）再重测切换。
// - 重试：自动恢复未成功时 60 秒后快速重试（连续数轮用尽后回到周期模式）。
// - 通知：恢复结果发桌面通知（provisional 授权，静默进通知中心）。
// - CLI：`--proxy-guard` 经分布式通知触发运行中实例立即探测；无实例时随应用启动触发。

/// 最近一次探测的结果，供设置页反馈行显示。
enum ProxyGuardProbeOutcome: Equatable {
    case reachable
    case failed(consecutiveCount: Int)
}

/// 跨隔离域使用的守护常量（非隔离，供 CLI 与 nonisolated 探测函数引用）。
enum ProxyGuardConstants {
    static let failureThreshold = 3
    static let probeTimeout: TimeInterval = 6
    static let triggerNotificationName = "com.clashbarx.proxyguard.trigger"
    static let cliTriggerArgument = "--proxy-guard"

    /// 失败后的快速确认间隔：第 1、2 次失败后分别隔这么久再测（不超过用户周期）。
    static let quickConfirmDelays: [TimeInterval] = [10, 20]
    /// 自动恢复未成功后的快速重试间隔。
    static let recoveryRetryDelay: TimeInterval = 60
    /// 连续快速重试的轮数上限，用尽后回到周期探测模式。
    static let maxRecoveryRetryRounds = 5
    /// 拨号错误的时间窗 / 触发阈值 / 触发后冷却（秒）。
    static let dialErrorWindowSeconds: TimeInterval = 60
    static let dialErrorThreshold = 8
    static let dialErrorTriggerCooldown: TimeInterval = 60
    /// 订阅自愈后等待节点就绪的轮询间隔与总时限（秒）。
    static let providerReadinessPollIntervalSeconds: TimeInterval = 5
    static let providerReadinessTimeoutSeconds: TimeInterval = 60
    /// 跨组候选里对子组链路单独测速的数量上限（节点走组测速结果，不占此额度）。
    static let maxSubGroupProbes = 6
}

/// 内核日志里「TCP 走代理的拨号失败」识别（纯逻辑，供测试）。
enum ProxyGuardKernelDialErrorDetector {
    static func isError(level: String, message: String) -> Bool {
        let lower = level.lowercased()
        guard lower == "warning" || lower == "error", message.contains("[TCP] dial"),
              message.contains("error:") else { return false }
        // 直连的拨号失败不代表代理链路故障；DIRECT 出口的显示名随配置而异，两种形态都排除。
        return !message.contains("dial 直接连接") && !message.contains("dial DIRECT")
    }
}

/// 拨号错误滑动窗口（纯逻辑，供测试）。
enum ProxyGuardDialErrorWindow {
    static func trimmed(_ timestamps: [Date], now: Date, window: TimeInterval) -> [Date] {
        timestamps.filter { now.timeIntervalSince($0) <= window }
    }

    static func reachedThreshold(_ timestamps: [Date], threshold: Int) -> Bool {
        timestamps.count >= threshold
    }
}

/// 探测循环的下一跳延迟（纯逻辑，供测试）。
enum ProxyGuardScheduler {
    static func nextDelay(
        consecutiveFailures: Int,
        recoveryRetryPending: Bool,
        configuredIntervalSeconds: Int) -> TimeInterval
    {
        if recoveryRetryPending {
            return ProxyGuardConstants.recoveryRetryDelay
        }
        let interval = TimeInterval(max(30, configuredIntervalSeconds))
        guard consecutiveFailures > 0 else { return interval }
        let index = min(consecutiveFailures, ProxyGuardConstants.quickConfirmDelays.count) - 1
        return min(ProxyGuardConstants.quickConfirmDelays[index], interval)
    }
}

/// 恢复切换的选项决策（子组链路测速经闭包注入，供测试）。
@MainActor
enum ProxyGuardRecoveryPlanner {
    struct OptionCandidate: Equatable {
        let name: String
        let delayMilliseconds: Int
    }

    /// 选项是否可用：节点看组测速结果；不在结果里的选项按子组处理，由注入的链路测速决定。
    static func isOptionUsable(
        option: String,
        nodeDelays: [String: Int],
        probeOption: (String) async -> Int?) async -> Bool
    {
        if let delay = nodeDelays[option] {
            return delay > 0
        }
        return await probeOption(option).map { $0 > 0 } == true
    }

    /// 组内（排除当前选项）选最快可用选项：节点用组测速结果；子组单独测链路，数量封顶。
    static func bestUsableOption(
        options: [String],
        excluding current: String,
        nodeDelays: [String: Int],
        maxSubGroupProbes: Int,
        probeOption: (String) async -> Int?) async -> OptionCandidate?
    {
        var best: OptionCandidate?
        var subGroupProbes = 0
        for option in options where option != current {
            if let delay = nodeDelays[option] {
                if delay > 0, best.map({ delay < $0.delayMilliseconds }) ?? true {
                    best = OptionCandidate(name: option, delayMilliseconds: delay)
                }
                continue
            }
            guard subGroupProbes < maxSubGroupProbes else { continue }
            subGroupProbes += 1
            if let delay = await probeOption(option), delay > 0,
               best.map({ delay < $0.delayMilliseconds }) ?? true
            {
                best = OptionCandidate(name: option, delayMilliseconds: delay)
            }
        }
        return best
    }
}

@MainActor
extension AppViewModel {
    static let proxyGuardFailureThreshold = ProxyGuardConstants.failureThreshold
    static let proxyGuardTriggerNotificationName = ProxyGuardConstants.triggerNotificationName
    static let cliTriggerArgument = ProxyGuardConstants.cliTriggerArgument

    var proxyGuardProbeURL: URL? {
        URL(string: defaultHealthcheckURL)
    }

    // MARK: - 生命周期

    /// App 启动与设置开关打开时调用；幂等。
    func startProxyGuardIfNeeded() {
        self.registerProxyGuardTriggerObserver()
        guard self.proxyGuardEnabled, self.proxyGuardTask == nil else { return }
        self.resetProxyGuardFailureState()
        Task { await ProxyGuardNotifier.requestAuthorizationIfNeeded() }
        self.proxyGuardTask = Task { [weak self] in
            // CLI 触发的首启：先立即探一次再进入周期循环。
            if ProcessInfo.processInfo.arguments.contains(Self.cliTriggerArgument) {
                await self?.proxyGuardProbe()
                guard let self, !Task.isCancelled, self.proxyGuardEnabled else { return }
            }
            while !Task.isCancelled {
                let delay = self?.nextProxyGuardDelay()
                    ?? TimeInterval(max(30, self?.proxyGuardIntervalSeconds ?? 300))
                do { try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000) } catch { return }
                guard let self, !Task.isCancelled, self.proxyGuardEnabled else { return }
                // 恢复失败后的快速重试跳过探测确认，直接再跑一轮恢复。
                if self.proxyGuardRecoveryRetryPending {
                    self.proxyGuardRecoveryRetryPending = false
                    await self.proxyGuardRecover()
                } else {
                    await self.proxyGuardProbe()
                }
            }
        }
        self.appendLog(level: "info", message: self.tr("app.proxyguard.started", self.proxyGuardIntervalSeconds))
    }

    func stopProxyGuard() {
        self.proxyGuardTask?.cancel()
        self.proxyGuardTask = nil
        self.resetProxyGuardFailureState()
    }

    func shutdownProxyGuard() {
        self.stopProxyGuard()
        if let observer = self.proxyGuardTriggerObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            self.proxyGuardTriggerObserver = nil
        }
    }

    private func nextProxyGuardDelay() -> TimeInterval {
        ProxyGuardScheduler.nextDelay(
            consecutiveFailures: self.proxyGuardConsecutiveFailures,
            recoveryRetryPending: self.proxyGuardRecoveryRetryPending,
            configuredIntervalSeconds: self.proxyGuardIntervalSeconds)
    }

    private func resetProxyGuardFailureState() {
        self.proxyGuardConsecutiveFailures = 0
        self.proxyGuardFirstFailureAt = nil
        self.proxyGuardRecoveryRetryPending = false
        self.proxyGuardRecoveryRetryCount = 0
    }

    // MARK: - 探测

    /// 经当前混合端口做一次连通性探测并推进失败计数（失败后由循环按快速间隔复测）。
    func proxyGuardProbe() async {
        guard self.isRuntimeRunning, !self.isRemoteTarget, let url = self.proxyGuardProbeURL,
              let port = self.mixedProxyPort, port > 0 else { return }

        self.isProxyGuardProbing = true
        defer { self.isProxyGuardProbing = false }

        if await Self.probeConnectivity(url: url, proxyPort: port) {
            if self.proxyGuardConsecutiveFailures > 0 {
                self.appendLog(level: "info", message: self.tr("app.proxyguard.recovered"))
            }
            self.resetProxyGuardFailureState()
            self.proxyGuardLastProbeOutcome = .reachable
            return
        }

        if self.proxyGuardConsecutiveFailures == 0 {
            self.proxyGuardFirstFailureAt = Date()
        }
        self.proxyGuardConsecutiveFailures += 1
        self.proxyGuardLastProbeOutcome = .failed(consecutiveCount: self.proxyGuardConsecutiveFailures)
        self.appendLog(
            level: "warning",
            message: self.tr(
                "app.proxyguard.probe_failed",
                self.proxyGuardConsecutiveFailures,
                Self.proxyGuardFailureThreshold))

        if self.proxyGuardConsecutiveFailures >= Self.proxyGuardFailureThreshold {
            self.proxyGuardConsecutiveFailures = 0
            await self.proxyGuardRecover()
        }
    }

    /// 经本地代理端口对 204 URL 发 HEAD 请求；非 2xx / 超时 / 错误均视为不可用。
    nonisolated static func probeConnectivity(url: URL, proxyPort: Int) async -> Bool {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = ProxyGuardConstants.probeTimeout
        config.timeoutIntervalForResource = ProxyGuardConstants.probeTimeout + 2
        config.connectionProxyDictionary = [
            kCFNetworkProxiesHTTPEnable: true,
            kCFNetworkProxiesHTTPProxy: "127.0.0.1",
            kCFNetworkProxiesHTTPPort: proxyPort,
        ]
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        do {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(http.statusCode)
        } catch {
            return false
        }
    }

    // MARK: - 拨号错误即时触发

    /// 内核日志每行都会经过：守护开启时统计「TCP 走代理的拨号失败」，时间窗内激增
    /// 就立即探测一次（以探测结果为准，防误判）。
    func noteProxyGuardKernelDialError(level: String, message: String) {
        guard self.proxyGuardEnabled, !self.proxyGuardRecoveryInFlight, ProxyGuardKernelDialErrorDetector.isError(
            level: level,
            message: message) else { return }

        let now = Date()
        self.proxyGuardDialErrorTimestamps = ProxyGuardDialErrorWindow.trimmed(
            self.proxyGuardDialErrorTimestamps,
            now: now,
            window: ProxyGuardConstants.dialErrorWindowSeconds)
        self.proxyGuardDialErrorTimestamps.append(now)

        guard ProxyGuardDialErrorWindow.reachedThreshold(
            self.proxyGuardDialErrorTimestamps,
            threshold: ProxyGuardConstants.dialErrorThreshold)
        else { return }
        if let last = self.proxyGuardLastDialErrorTriggerAt,
           now.timeIntervalSince(last) < ProxyGuardConstants.dialErrorTriggerCooldown
        {
            return
        }

        self.proxyGuardLastDialErrorTriggerAt = now
        self.proxyGuardDialErrorTimestamps.removeAll()
        self.appendLog(level: "info", message: self.tr("app.proxyguard.dial_error_triggered"))
        Task { await self.proxyGuardProbe() }
    }

    // MARK: - 恢复（组内/跨组切换 + 订阅自愈）

    func proxyGuardRecover() async {
        guard !self.proxyGuardRecoveryInFlight else { return }
        self.proxyGuardRecoveryInFlight = true
        defer { self.proxyGuardRecoveryInFlight = false }

        self.appendLog(level: "warning", message: self.tr("app.proxyguard.recovering"))

        // 1) 组内切换：当前选项坏、组内有活选项（节点或子组）就直接切；没切换但链路
        //    自己恢复（单次抖动）也直接收工，省掉多余的订阅更新。
        let firstSwitch = await self.recoverBySwitchingWithinGroups()
        if await self.proxyGuardStillReachable() {
            await self.proxyGuardDidRecover(switchTarget: firstSwitch)
            return
        }

        // 2) 订阅自愈：全部组都无可用节点时更新全部提供者，轮询等待节点就绪再重测切换。
        await self.updateAllProxyProvidersForRecovery()
        await self.waitForProxyProvidersToBecomeUsable()
        await self.refreshProxyGroups()

        let secondSwitch = await self.recoverBySwitchingWithinGroups()
        if await self.proxyGuardStillReachable() {
            await self.proxyGuardDidRecover(switchTarget: secondSwitch)
        } else {
            await self.proxyGuardRecoveryDidFail()
        }
    }

    private func proxyGuardDidRecover(switchTarget: (group: String, target: String)?) async {
        let outageSeconds = self.proxyGuardOutageSeconds()
        self.resetProxyGuardFailureState()
        self.appendLog(level: "info", message: self.tr("app.proxyguard.recovered"))
        let title = self.tr("app.proxyguard.notifier.recovered.title")
        let body: String = if let switchTarget {
            self.tr(
                "app.proxyguard.notifier.recovered.body",
                Self.outageMinutes(from: outageSeconds),
                switchTarget.target)
        } else {
            self.tr(
                "app.proxyguard.notifier.recovered.body.no_switch",
                Self.outageMinutes(from: outageSeconds))
        }
        await ProxyGuardNotifier.postRecovered(title: title, body: body)
    }

    private func proxyGuardRecoveryDidFail() async {
        self.proxyGuardRecoveryRetryCount += 1
        if self.proxyGuardRecoveryRetryCount < ProxyGuardConstants.maxRecoveryRetryRounds {
            self.proxyGuardRecoveryRetryPending = true
            self.appendLog(
                level: "error",
                message: self.tr(
                    "app.proxyguard.recovery_retry_scheduled",
                    Int(ProxyGuardConstants.recoveryRetryDelay)))
        } else {
            self.resetProxyGuardFailureState()
            self.appendLog(
                level: "error",
                message: self.tr(
                    "app.proxyguard.recovery_failed",
                    ProxyGuardConstants.maxRecoveryRetryRounds))
            await ProxyGuardNotifier.postRecoveryExhausted(
                title: self.tr("app.proxyguard.notifier.failed.title"),
                body: self.tr(
                    "app.proxyguard.notifier.failed.body",
                    ProxyGuardConstants.maxRecoveryRetryRounds))
        }
    }

    private func proxyGuardOutageSeconds() -> Int {
        guard let first = self.proxyGuardFirstFailureAt else { return 0 }
        return max(0, Int(Date().timeIntervalSince(first)))
    }

    private static func outageMinutes(from seconds: Int) -> Int {
        max(1, seconds / 60)
    }

    private func proxyGuardStillReachable() async -> Bool {
        guard let url = self.proxyGuardProbeURL, let port = self.mixedProxyPort, port > 0 else { return false }
        return await Self.probeConnectivity(url: url, proxyPort: port)
    }

    /// 对每个手动选择组：当前选项不可用而组内有可用选项（节点或子组）时切换到最快的一个。
    /// 返回最后一次切换；无切换返回 nil。
    private func recoverBySwitchingWithinGroups() async -> (group: String, target: String)? {
        var lastSwitch: (group: String, target: String)?
        let selectorGroups = self.proxyGroups
            .filter { ($0.type ?? "").lowercased().contains("selector") }
        for group in selectorGroups {
            guard let current = group.now, !current.isEmpty,
                  let results = await self.measureGroupDelays(group) else { continue }
            let probeOption: (String) async -> Int? = { [weak self] name in
                await self?.measureProxyDelay(group: group, name: name)
            }
            if await ProxyGuardRecoveryPlanner.isOptionUsable(
                option: current, nodeDelays: results, probeOption: probeOption)
            {
                continue
            }
            guard let best = await ProxyGuardRecoveryPlanner.bestUsableOption(
                options: group.all,
                excluding: current,
                nodeDelays: results,
                maxSubGroupProbes: ProxyGuardConstants.maxSubGroupProbes,
                probeOption: probeOption)
            else { continue }
            await self.switchProxy(group: group.name, target: best.name)
            self.appendLog(
                level: "info",
                message: self.tr("app.proxyguard.switched", group.name, best.name))
            lastSwitch = (group.name, best.name)
        }
        return lastSwitch
    }

    /// 直接向内核请求组测速结果，不经过 UI 延迟状态。
    private func measureGroupDelays(_ group: ProxyGroup) async -> [String: Int]? {
        let testURL = group.testUrl?.trimmedNonEmpty ?? defaultHealthcheckURL
        let timeout = group.timeout.flatMap { $0 > 0 ? $0 : nil } ?? defaultHealthcheckTimeoutMilliseconds
        do {
            let response: GroupDelayMeasurement = try await self.clientOrThrow().request(
                .groupDelay(name: group.name, url: testURL, timeout: timeout))
            return response.values
        } catch {
            return nil
        }
    }

    /// 对单个选项（子组）测当前链路延迟；失败/超时返回 nil。
    private func measureProxyDelay(group: ProxyGroup, name: String) async -> Int? {
        let testURL = group.testUrl?.trimmedNonEmpty ?? defaultHealthcheckURL
        let timeout = group.timeout.flatMap { $0 > 0 ? $0 : nil } ?? defaultHealthcheckTimeoutMilliseconds
        do {
            let response: DelayMeasurement = try await self.clientOrThrow().request(
                .proxyDelay(name: name, url: testURL, timeout: timeout))
            return response.value
        } catch {
            return nil
        }
    }

    /// 订阅自愈后轮询等待任一 Selector 组出现可用节点（最多 60 秒）：更新刚落地、
    /// 节点未就绪时过早判定恢复失败，是 12-06 凌晨断网事件里假阴性的来源。
    private func waitForProxyProvidersToBecomeUsable() async {
        let deadline = Date().addingTimeInterval(ProxyGuardConstants.providerReadinessTimeoutSeconds)
        while Date() < deadline {
            try? await Task.sleep(
                nanoseconds: UInt64(ProxyGuardConstants.providerReadinessPollIntervalSeconds) * 1_000_000_000)
            if let group = self.proxyGroups.first(where: { ($0.type ?? "").lowercased().contains("selector") }),
               let results = await self.measureGroupDelays(group),
               results.values.contains(where: { $0 > 0 })
            {
                return
            }
        }
    }

    private func updateAllProxyProvidersForRecovery() async {
        let names = self.proxyStore.proxyProvidersDetail.keys.sorted()
        guard !names.isEmpty else { return }
        self.appendLog(level: "info", message: self.tr("app.proxyguard.updating_providers", names.count))
        for name in names {
            await self.updateProxyProvider(name: name)
        }
    }

    // MARK: - CLI 触发（分布式通知）

    private func registerProxyGuardTriggerObserver() {
        guard self.proxyGuardTriggerObserver == nil else { return }
        self.proxyGuardTriggerObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(Self.proxyGuardTriggerNotificationName),
            object: nil,
            queue: .main)
        { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isRuntimeRunning else { return }
                Task { await self.proxyGuardProbe() }
            }
        }
    }
}
