import AppKit
import Foundation

// 自动代理守护：周期性经当前代理端口探测外网连通性，失败后按
// 「组内/跨组切换 → 订阅自愈」恢复（BOSS 2026-11-24 定档；2026-12-06 v2 六项：
// 快速失败确认、拨号错误即时触发、恢复快速重试、跨组应急切换、订阅就绪等待
// 与桌面通知；v1.5 件L L1 两道闸：手选组不动＋只认本次失败探测的实际路径）。
//
// - 探测（v1.5 改造）：对本次真实探测建立 CONNECT 隧道，在同一条 TCP 连接上完成
//   TLS 握手与 HEAD 判定（2xx），隧道存续期间取完整 /connections，按本机源地址、
//   临时源端口、目标主机与端口、入站与网络唯一关联出这一次探测的 chains。
//   200 Connection established 不算业务成功；另发同域连接不能证明原请求路径。
// - 恢复两道闸：①手选组（user 记录）、正在切换的组、待核对组以及能绕开其明确
//   目标的上级改选一律不动，手选项不可用时汇总「已保持」清单并同一故障去重通知；
//   ②只有 chains 上符合条件的非手选 selector、当前选项不可用且有合格候选时才改选，
//   一次改选后重新探测，不拿旧链连续改多个组。取不到 chains 时本轮不改选任何组。
// - 恢复：订阅自愈前后两次改选各自需要新的故障路径证据；取不到时只跳过改选，
//   重试与订阅自愈照旧。
// - 通知：分别描述「保持选择」「链路未知」「恢复结果」；无通知权限仍有面板状态与日志。

/// 最近一次探测的结果，供设置页反馈行显示。
enum ProxyGuardProbeOutcome: Equatable {
    case reachable
    case failed(consecutiveCount: Int)
}

/// 跨隔离域使用的守护常量（非隔离，供 CLI 与 nonisolated 探测函数引用）。
enum ProxyGuardConstants {
    /// D19 阈值默认值（实际生效值来自用户设置，见 effectiveProxyGuardFailureThreshold）。
    static let failureThreshold = 3
    static let probeTimeout: TimeInterval = 6
    static let triggerNotificationName = "com.clashbarx.proxyguard.trigger"
    static let cliTriggerArgument = "--proxy-guard"

    /// 失败后的快速确认间隔：第 1、2 次失败后分别隔这么久再测（不超过用户周期）；
    /// 连续失败超出数组长度时取最后一个间隔。
    static let quickConfirmDelays: [TimeInterval] = [10, 20]
    /// 自动恢复未成功后的快速重试间隔。
    static let recoveryRetryDelay: TimeInterval = 60
    /// 连续快速重试的轮数上限，用尽后回到周期探测模式。
    static let maxRecoveryRetryRounds = 5
    /// 拨号错误的时间窗 / 触发阈值默认值 / 触发后冷却（秒）；阈值实际生效值来自设置。
    static let dialErrorWindowSeconds: TimeInterval = 60
    static let dialErrorThreshold = 8
    static let dialErrorTriggerCooldown: TimeInterval = 60
    /// 订阅自愈后等待节点就绪的轮询间隔与总时限（秒）。
    static let providerReadinessPollIntervalSeconds: TimeInterval = 5
    static let providerReadinessTimeoutSeconds: TimeInterval = 60
    /// 跨组候选里对子组链路单独测速的数量上限（节点走组测速结果，不占此额度）。
    static let maxSubGroupProbes = 6
}

/// D19 阈值输入校验（纯逻辑，供测试与设置页共用）：只接受正整数，越界不生效。
enum ProxyGuardThresholdValidator {
    static let validRange = 1...999

    static func parse(_ text: String) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)),
              validRange.contains(value)
        else { return nil }
        return value
    }

    static func normalize(_ value: Int, fallback: Int) -> Int {
        self.validRange.contains(value) ? value : fallback
    }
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

/// 一次守护隧道探测的结果：业务判定与本次探测关联到的链上分组（nil＝链路未知）。
struct GuardTunnelProbeOutcome: Sendable {
    let businessSucceeded: Bool
    let chainGroups: [String]?
}

/// 隧道证据异步传递盒（/connections 关联在非主线程闭包内完成）。
final class GuardTunnelEvidenceBox: @unchecked Sendable {
    private let lock = NSLock()
    private var groups: [String]?
    private var probeKeys: TunnelConnectionCorrelationKeys?
    /// nil＝未做关联（客户端代次已换等），false＝关联失败，true＝已关联。
    private var correlationMatched: Bool?

    func setChainGroups(_ groups: [String]) {
        self.lock.lock()
        self.groups = groups
        self.lock.unlock()
    }

    func chainGroups() -> [String]? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.groups
    }

    /// v1.5 件F：最近一次探测的关联键（清理时排除自家探测连接）。
    func setProbeKeys(_ keys: TunnelConnectionCorrelationKeys) {
        self.lock.lock()
        self.probeKeys = keys
        self.lock.unlock()
    }

    func failoverProbeKeys() -> TunnelConnectionCorrelationKeys? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.probeKeys
    }

    /// 评审 I5：关联结果（无唯一匹配时记一条便于真机诊断的日志，不含凭据）。
    func noteCorrelationMatched(_ matched: Bool) {
        self.lock.lock()
        self.correlationMatched = matched
        self.lock.unlock()
    }

    func correlationResult() -> Bool? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.correlationMatched
    }
}

@MainActor
extension AppViewModel {
    static let proxyGuardTriggerNotificationName = ProxyGuardConstants.triggerNotificationName
    static let cliTriggerArgument = ProxyGuardConstants.cliTriggerArgument

    var proxyGuardProbeURL: URL? {
        URL(string: defaultHealthcheckURL)
    }

    /// D19：阈值实际生效值（设置越界时回落默认，判定与文案共用）。
    var effectiveProxyGuardFailureThreshold: Int {
        ProxyGuardThresholdValidator.normalize(
            self.proxyGuardFailureThresholdSetting,
            fallback: ProxyGuardConstants.failureThreshold)
    }

    var effectiveProxyGuardDialErrorThreshold: Int {
        ProxyGuardThresholdValidator.normalize(
            self.proxyGuardDialErrorThresholdSetting,
            fallback: ProxyGuardConstants.dialErrorThreshold)
    }

    /// D19：变更阈值时重置旧计数与已排定复测（重启守护循环，幂等）。
    func applyProxyGuardThresholdsChanged() {
        guard self.proxyGuardEnabled else {
            self.resetProxyGuardFailureState()
            return
        }
        self.resetProxyGuardFailureState()
        self.proxyGuardTask?.cancel()
        self.proxyGuardTask = nil
        self.startProxyGuardIfNeeded()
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
                // 评审 I2：命令行触发常发生在应用刚启动、组快照尚未轮询时——
                // 先取一次新鲜快照，恢复的链证据与手选判定才有的可依。
                await self?.prepareProxyGuardForCLIKickoff()
                await self?.proxyGuardProbe()
                guard let self, !Task.isCancelled, self.proxyGuardEnabled else { return }
            }
            while !Task.isCancelled {
                let delay = self?.nextProxyGuardDelay()
                    ?? TimeInterval(max(30, self?.proxyGuardIntervalSeconds ?? 300))
                do { try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000) } catch { return }
                guard let self, !Task.isCancelled, self.proxyGuardEnabled else { return }
                // 恢复失败后的快速重试跳过探测确认：先做一次真实探测拿新的故障路径证据。
                if self.proxyGuardRecoveryRetryPending {
                    self.proxyGuardRecoveryRetryPending = false
                    await self.proxyGuardRecoveryFromRetry()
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
        self.proxyGuardLastChainEvidence = nil
        self.proxyGuardManualKeptNotifiedGroups = []
        self.proxyGuardManualKeptNoticeFingerprint = nil
        self.proxyGuardChainUnknownNoticeFingerprint = nil
    }

    // MARK: - 探测（CONNECT 隧道 + 同连接 TLS + HEAD + 链路关联）

    /// 经 CONNECT 隧道做一次连通性探测并推进失败计数（失败后由循环按快速间隔复测）。
    func proxyGuardProbe() async {
        guard self.isRuntimeRunning, !self.isRemoteTarget, let url = self.proxyGuardProbeURL,
              let port = self.mixedProxyPort, port > 0 else { return }

        self.isProxyGuardProbing = true
        defer { self.isProxyGuardProbing = false }

        // 评审 M2：API 客户端暂不可用（切换/重建中）——本轮跳过、不递增失败计数，
        // 等客户端可用再正常推进，避免走完无意义的恢复重试。
        guard let outcome = await self.performGuardTunnelProbe(url: url, proxyPort: port) else {
            self.appendLog(level: "info", message: self.tr("app.proxyguard.client_unavailable"))
            return
        }
        if outcome.businessSucceeded {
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
                self.effectiveProxyGuardFailureThreshold))

        if self.proxyGuardConsecutiveFailures >= self.effectiveProxyGuardFailureThreshold {
            self.proxyGuardConsecutiveFailures = 0
            await self.proxyGuardRecover(initialEvidence: outcome.chainGroups)
        }
    }

    /// 评审 I2：命令行触发的首启前置——取一次新鲜组快照；取不到则按链路未知口径
    /// 提示（探测结果仍为准，恢复阶段拿不到链证据时自然不改选）。
    func prepareProxyGuardForCLIKickoff() async {
        await self.refreshProxyGroups()
        if self.proxyGroups.isEmpty {
            self.appendLog(level: "warning", message: self.tr("app.proxyguard.cli_snapshot_unavailable"))
        }
    }

    /// 隧道探测：探测期间取 /connections 并唯一关联本次探测的 chains（无唯一匹配＝链路未知）。
    /// 返回 nil＝API 客户端暂不可用（切换/重建中）：本轮跳过，不按探测失败计（评审 M2）。
    private func performGuardTunnelProbe(url: URL, proxyPort: Int) async -> GuardTunnelProbeOutcome? {
        let targetHost = url.host?.trimmedNonEmpty ?? "www.gstatic.com"
        let isHTTPTarget = url.scheme?.lowercased() == "http"
        let request = TunnelProbeRequest(
            targetHost: targetHost,
            targetPort: url.port ?? (isHTTPTarget ? 80 : 443),
            headPath: url.path.isEmpty ? "/" : url.path,
            proxyHost: "127.0.0.1",
            proxyPort: proxyPort,
            timeout: ProxyGuardConstants.probeTimeout,
            useTLS: !isHTTPTarget)

        // 评审 M2：探测只认当前会话客户端；缺失（切换/重建中）本轮跳过，不自愈新建
        // （新建客户端可能指向切换中的旧控制器，探测结果不可作数）。
        guard let client = self.apiClient else {
            return nil
        }
        // 关联以发起时的 apiClient 身份为准：切机/重启必重建客户端，迟到响应不作数。
        let apiClientAtStart = self.apiClient
        let knownGroups = Dictionary(
            self.proxyGroups.map { ($0.name, $0.type ?? "") },
            uniquingKeysWith: { first, _ in first })
        let box = GuardTunnelEvidenceBox()
        let prober = self.tunnelProber

        let outcome = await prober.probe(request) { evidence in
            // 隧道存续期间取完整 /connections：旧客户端的迟到响应不作数。
            guard client === apiClientAtStart else { return }
            do {
                let snapshot: ConnectionRoutesSnapshot = try await client.request(.connections(interval: nil))
                let keys = TunnelConnectionCorrelationKeys(evidence: evidence)
                box.setProbeKeys(keys)
                guard let route = TunnelConnectionCorrelator.match(routes: snapshot.connections, keys: keys) else {
                    box.noteCorrelationMatched(false)
                    return
                }
                box.noteCorrelationMatched(true)
                // chains 上的策略组名（节点名不算候选组）。
                let groups = route.chains.filter { knownGroups[$0]?.trimmedNonEmpty != nil }
                box.setChainGroups(groups)
            } catch {
                return
            }
        }

        let chainGroups = box.chainGroups()
        self.proxyGuardLastChainEvidence = chainGroups
        self.noteFailoverProbeEvidence(box.failoverProbeKeys())
        // 评审 I5：隧道建立但连接表未唯一匹配到本次探测——链路证据缺失，便于真机
        // 诊断（无凭据；恢复阶段自然按链路未知处理，不改选）。
        if box.correlationResult() == false {
            self.appendLog(level: "info", message: self.tr("app.proxyguard.correlation_failed"))
        }
        return GuardTunnelProbeOutcome(businessSucceeded: outcome == .businessSucceeded, chainGroups: chainGroups)
    }

    /// 探测前置条件不满足（停核、远程、端口缺失）时返回 nil，视作失败且无证据。
    /// 客户端不可用同样返回 nil：恢复路径沿用「失败无证据」语义（排重试等客户端回来）。
    private func performGuardTunnelProbeIfPossible() async -> GuardTunnelProbeOutcome? {
        guard self.isRuntimeRunning, !self.isRemoteTarget, let url = self.proxyGuardProbeURL,
              let port = self.mixedProxyPort, port > 0
        else { return nil }
        return await self.performGuardTunnelProbe(url: url, proxyPort: port)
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
            threshold: self.effectiveProxyGuardDialErrorThreshold)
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

    // MARK: - 恢复（两道闸 + 订阅自愈）

    func proxyGuardRecover(initialEvidence: [String]?) async {
        guard !self.proxyGuardRecoveryInFlight else { return }
        self.proxyGuardRecoveryInFlight = true
        defer { self.proxyGuardRecoveryInFlight = false }

        self.appendLog(level: "warning", message: self.tr("app.proxyguard.recovering"))

        // 1) 组内切换（第一次）：证据来自触发恢复的那次失败探测。
        let firstSwitch = await self.recoverBySwitchingWithinGroups(evidence: initialEvidence)
        if await self.performGuardTunnelProbeIfPossible()?.businessSucceeded == true {
            await self.proxyGuardDidRecover(switchTarget: firstSwitch)
            return
        }

        // 2) 订阅自愈：全部组都无可用节点时更新全部提供者，轮询等待节点就绪再重测切换。
        await self.updateAllProxyProvidersForRecovery()
        await self.waitForProxyProvidersToBecomeUsable()
        await self.refreshProxyGroups()

        // 自愈后先探测拿新的故障路径证据（另发同域连接不能证明原请求路径，故重新探测）。
        let healedOutcome = await self.performGuardTunnelProbeIfPossible()
        if healedOutcome?.businessSucceeded == true {
            await self.proxyGuardDidRecover(switchTarget: nil)
            return
        }
        let secondSwitch = await self.recoverBySwitchingWithinGroups(evidence: healedOutcome?.chainGroups)
        if await self.performGuardTunnelProbeIfPossible()?.businessSucceeded == true {
            await self.proxyGuardDidRecover(switchTarget: secondSwitch)
            return
        }
        await self.proxyGuardRecoveryDidFail()
    }

    /// 直接进入恢复的重试：先做一次真实探测拿新的故障路径证据；成功则收工。
    private func proxyGuardRecoveryFromRetry() async {
        guard let outcome = await self.performGuardTunnelProbeIfPossible() else {
            await self.proxyGuardRecover(initialEvidence: nil)
            return
        }
        if outcome.businessSucceeded {
            await self.proxyGuardDidRecover(switchTarget: nil)
            return
        }
        await self.proxyGuardRecover(initialEvidence: outcome.chainGroups)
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

    /// 恢复切换（两道闸）。返回本次唯一一次改选；无切换返回 nil。
    /// 手选项不可用时汇总「已保持」清单并同一故障去重通知。
    /// v1.5 件L L2.3b：守护按内核组名枚举与下钻、与内核通信用受限名，日志与通知
    /// 显示原组名（经映射表反查），改选记账按原组名键；本代次回放未确认前不改选任何组。
    private func recoverBySwitchingWithinGroups(evidence: [String]?) async -> (group: String, target: String)? {
        let controllerAtStart = self.controller
        // 每轮先取新鲜快照（链路未知轮同样取：订阅自愈的等待依赖组快照）。
        await self.refreshProxyGroups()

        // v1.5 件L L2.3b：读实况后发现仍在回放期（回放任务在途或待确认组非空）即返回
        // 并记日志——回放会改内核选择，确认前叠加改选会让回放读回失败。
        if self.isRegionLockReplayConfirmationPending {
            self.appendLog(level: "info", message: self.tr("log.region_lock.replay_guard_deferred"))
            return nil
        }

        // v1.5 件L 协同修正（重要1）：「保护未确认」期间禁止守护改选（:343）——该相位下
        // 受限产物是否生效无法证明，任何改选都可能落在未受保护的路径上，整体不改选；
        // applyFailed 无活跃保护、不封禁（恢复路径交由既有闸承担）。
        if self.regionLockState.phase == .protectionUnconfirmed {
            self.appendLog(level: "info", message: self.tr("log.region_lock.guard_deferred_unconfirmed"))
            return nil
        }

        // 第二道闸的前提：取不到本次失败探测的实际路径时，本轮不改选任何组。
        guard let evidence, !evidence.isEmpty else {
            self.noteProxyGuardChainUnknown()
            return nil
        }

        let configID = self.manualSelectionConfigID
        let ledgerRecords = configID.map { self.manualSelectionStore.records(configID: $0) } ?? [:]
        let records = self.guardRecordsKeyedForKernelGroups(ledgerRecords)
        let pendingFirstChecks = self.manualSelectionPendingFirstCheckGroups
        let sessionGeneration = self.proxySelectionSessionGeneration
        let chainSet = Set(evidence)
        let respectManual = self.proxyGuardRespectManual
        // v1.5 评审 M3：锁定组及其映射到的受限名显式跳过（防未来受限形态变化时
        // 误改选——锁定组的有效选项由地区锁管理，守护不得触碰）。
        let lockedGroupNames: Set<String> = {
            guard let lockedGroup = self.runningLaunch?.launch.regionLockMapping?.lockedGroup else { return [] }
            return Set([lockedGroup] + self.regionLockKernelNames(lockedGroup))
        }()

        var keptManual: [(group: String, target: String)] = []
        let selectorGroups = self.proxyGroups
            .filter { ManualSelectionChangeDetector.isSelector($0.type) }

        for group in selectorGroups {
            guard let current = group.now?.trimmedNonEmpty, !current.isEmpty else { continue }
            if lockedGroupNames.contains(group.name) { continue }

            // 第一道闸：手选组不动（关闭「手动选择恒定」只解除手选保护，链路约束仍在）。
            if let record = records[group.name], record.origin == .user, respectManual {
                let usable = await self.isGroupOptionUsable(group: group, option: current)
                if !usable {
                    // v1.5 件L L2.3b：「已保持」清单与通知按原组名显示（经映射反查）。
                    keptManual.append((self.regionLockDisplayName(group.name), record.target))
                }
                continue
            }
            // 第一道闸：正在切换的组、待核对组不动。
            if let configID,
               self.manualSelectionStore.isInFlight(
                   configID: configID,
                   group: group.name,
                   sessionGeneration: sessionGeneration)
            {
                continue
            }
            if pendingFirstChecks.contains(group.name) { continue }
            // 第二道闸：不在本次失败探测 chains 上的组不动。
            guard chainSet.contains(group.name) else { continue }
            // 能绕开手选明确目标的上级改选不动：当前组沿 now 下钻的链上含手选组。
            if Self.selectionChainContainsManualGroup(from: group.name, in: self.proxyGroups, records: records) {
                continue
            }

            guard let results = await self.measureGroupDelays(group) else { continue }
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

            // 测速返回后与下发前再查：组的当前值、手选修订与本轮证据。
            guard await self.revalidateGroupBeforeRecoverySwitch(
                group: group,
                expectedCurrent: current,
                recordsAtStart: records,
                chainSet: chainSet)
            else { continue }

            do {
                // v1.5 件L L2.3b：与内核通信用内核组名，账本键由写入口经映射反查派生
                // （原组名），日志显示原组名。
                let result = try await self.performProxySelection(
                    group: group.name,
                    target: best.name,
                    origin: .auto)
                guard case .confirmed = result else { continue }
                self.appendLog(
                    level: "info",
                    message: self.tr(
                        "app.proxyguard.switched",
                        self.regionLockDisplayName(group.name),
                        self.regionLockDisplayName(best.name)))
                // 改选确认后按开关补关旧路径连接（改选前用户切换的既有行为，含 2 秒补扫）；
                // 先刷新组状态，按核心实际选择核对（统一写入口已推进基线，不会误判外部改选）。
                await self.refreshProxyGroups()
                await self.closeConnectionsAfterConfirmedSwitch(
                    group: group.name,
                    target: best.name,
                    previous: current,
                    divergedActual: nil,
                    controller: controllerAtStart)
                // v1.5 件L L2.3d：守护恢复成功改选后主核取证（:341；无取证入口时静默）。
                self.regionLockVerifyEffectiveExit(reason: .guardRecovery)
                self.noteProxyGuardManualKeptIfNeeded(keptManual)
                // 一次改选后重新探测，不拿旧链连续改多个组。
                return (group.name, best.name)
            } catch {
                self.appendLog(
                    level: "error",
                    message: self.tr(
                        "app.proxyguard.switch_failed",
                        self.regionLockDisplayName(group.name),
                        self.regionLockDisplayName(best.name),
                        error.localizedDescription))
                continue
            }
        }
        self.noteProxyGuardManualKeptIfNeeded(keptManual)
        return nil
    }

    /// 测速返回后与下发前的复核：组当前值未变、手选修订未变、期间无新在途登记、本轮证据仍覆盖该组。
    /// v1.5 件L L2.3b：复核两侧同为内核组名键（当前记录同样重键后再比对）。
    private func revalidateGroupBeforeRecoverySwitch(
        group: ProxyGroup,
        expectedCurrent: String,
        recordsAtStart: [String: ManualSelectionRecord],
        chainSet: Set<String>) async -> Bool
    {
        guard let client = try? self.clientOrThrow(),
              let fresh: ProxyGroup = try? await client.request(.proxyDetail(name: group.name)),
              fresh.now?.trimmedNonEmpty == expectedCurrent else { return false }
        if let configID = self.manualSelectionConfigID {
            let currentRecords = self.guardRecordsKeyedForKernelGroups(
                self.manualSelectionStore.records(configID: configID))
            guard currentRecords[group.name] == recordsAtStart[group.name], !self.manualSelectionStore.isInFlight(
                configID: configID,
                group: group.name,
                sessionGeneration: self.proxySelectionSessionGeneration)
            else { return false }
        }
        guard chainSet.contains(group.name) else { return false }
        return true
    }

    /// v1.5 件L L2.3b：地区锁定期间账本以原组名为键、守护按内核组名枚举与下钻——
    /// 把记录重键成内核组名（原组名经映射正向解析为全部候选：同名原组映射到受限
    /// 分支与共享副本时两者都带该记录），手选闸、链上判定与复核直接按内核名查。
    /// 无映射时原样返回。
    private func guardRecordsKeyedForKernelGroups(
        _ records: [String: ManualSelectionRecord]) -> [String: ManualSelectionRecord]
    {
        guard self.regionLockNameMapping != nil else { return records }
        var keyed = records
        for (group, record) in records {
            for kernelKey in self.regionLockKernelNames(group) where kernelKey != group {
                keyed[kernelKey] = record
            }
        }
        return keyed
    }

    /// 沿组的当前选择链下钻，链上（不含候选组自身）任一组是手选组，
    /// 则改选该组会绕开那条手选的明确目标。
    private static func selectionChainContainsManualGroup(
        from groupName: String,
        in groups: [ProxyGroup],
        records: [String: ManualSelectionRecord]) -> Bool
    {
        var current = groupName
        var seen = Set<String>()
        var isStart = true
        while seen.insert(current).inserted,
              let group = groups.first(where: { $0.name == current })
        {
            if !isStart, let record = records[current], record.origin == .user {
                return true
            }
            isStart = false
            guard let next = group.now?.trimmedNonEmpty else { return false }
            current = next
        }
        return false
    }

    private func isGroupOptionUsable(group: ProxyGroup, option: String) async -> Bool {
        guard let results = await self.measureGroupDelays(group) else { return false }
        let probeOption: (String) async -> Int? = { [weak self] name in
            await self?.measureProxyDelay(group: group, name: name)
        }
        return await ProxyGuardRecoveryPlanner.isOptionUsable(
            option: option, nodeDelays: results, probeOption: probeOption)
    }

    /// 「已保持」清单：同一故障内每个组只记一次日志、同一指纹只发一次通知。
    private func noteProxyGuardManualKeptIfNeeded(_ kept: [(group: String, target: String)]) {
        guard !kept.isEmpty else { return }
        for entry in kept where self.proxyGuardManualKeptNotifiedGroups.insert(entry.group).inserted {
            self.appendLog(
                level: "warning",
                message: self.tr("app.proxyguard.manual_kept", entry.group, entry.target))
        }
        let fingerprint = kept
            .map { "\($0.group)|\($0.target)" }
            .sorted()
            .joined(separator: ";")
        guard self.proxyGuardManualKeptNoticeFingerprint != fingerprint else { return }
        self.proxyGuardManualKeptNoticeFingerprint = fingerprint
        let list = kept.map(\.group).sorted().joined(separator: ", ")
        let title = self.tr("app.proxyguard.notifier.manual_kept.title")
        let body = self.tr("app.proxyguard.notifier.manual_kept.body", list)
        Task {
            await ProxyGuardNotifier.postManualKept(title: title, body: body)
        }
    }

    /// 「链路未知」：同一故障只记一次日志、发一次通知。
    private func noteProxyGuardChainUnknown() {
        self.appendLog(level: "warning", message: self.tr("app.proxyguard.chain_unknown"))
        guard self.proxyGuardChainUnknownNoticeFingerprint == nil else { return }
        self.proxyGuardChainUnknownNoticeFingerprint = "chain-unknown"
        let title = self.tr("app.proxyguard.notifier.chain_unknown.title")
        let body = self.tr("app.proxyguard.notifier.chain_unknown.body")
        Task {
            await ProxyGuardNotifier.postChainUnknown(title: title, body: body)
        }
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
        // 单调时钟计 60 秒窗口（件G 同款口径）：Date() 会随系统时间跳变改变窗口
        // 语义（时间前拨会误判恢复失败）。
        let deadline = ContinuousClock.now
            + .seconds(ProxyGuardConstants.providerReadinessTimeoutSeconds)
        while ContinuousClock.now < deadline {
            // 评审 M3：组类型经归一化精确匹配（去连字符小写），避免 contains 误命中。
            if let group = self.proxyGroups.first(where: { ManualSelectionChangeDetector.isSelector($0.type) }),
               let results = await self.measureGroupDelays(group),
               results.values.contains(where: { $0 > 0 })
            {
                return
            }
            try? await Task.sleep(
                nanoseconds: UInt64(ProxyGuardConstants.providerReadinessPollIntervalSeconds) * 1_000_000_000)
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
