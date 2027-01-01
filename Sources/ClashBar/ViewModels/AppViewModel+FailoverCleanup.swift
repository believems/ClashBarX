import Foundation

// v1.5 件F（CORE_UPGRADE_SPEC r10）：故障切换自动断连的监视与执行接线。
// 判定与过滤的纯逻辑在 FailoverClosePlanner；本文件负责：
// 1. 快照监视——与 L1 共用 /proxies 组快照（取数令牌单调消费、延迟 provider 补全的
//    重复投递只消费一次），面板关闭快照停更时由同一监视任务补取；
//    切机/重启/重载重建基线，第一次采样只建基线不算切换。
// 2. 清理执行——按完整 ConnectionRoutesSnapshot 相邻下级核对，排除 Inner、自家探测
//    连接与无关流量；复用逐 ID 关闭（并发上限 4）与 2 秒补扫；每批与补扫前重查当前
//    选项与客户端代次（防 A→B→A 误杀）；失败只复查残留并提示，不全局断连。
// 3. 为地区锁定批次预留的强制清理入口——不受普通开关控制，含重载前保存旧路径与
//    重载后清理仍挂在被撤销路径上的连接的能力。
// 普通组清理受 clashbar.proxy.switch.close_connections（默认关）控制；强制入口不受控。

@MainActor
extension AppViewModel {
    private static let failoverMonitorIntervalNanoseconds: UInt64 = 5_000_000_000
    /// 组快照超过该时限视为停更（面板关闭、轮询暂停），由监视任务补取。
    private static let failoverSnapshotStalenessLimit: TimeInterval = 8
    /// mihomo 要等拨号完成才把连接列表出来：补扫一轮晚到的旧路径连接。
    private static let failoverSweepDelayNanoseconds: UInt64 = 2_000_000_000

    // MARK: - 快照监视

    /// 监视任务随轮询启停；不依赖面板可见性（面板关闭时它负责补取快照）。
    /// 评审 S2：只在普通清理开关开启时启动；开关只能经面板切换，切换后最迟一个
    /// 轮询节拍由 updateFailoverMonitorState 同步启停，节拍守卫兜底。
    func startFailoverMonitorIfNeeded() {
        guard self.closeConnectionsOnProxySwitch, self.failoverMonitorTask == nil else { return }
        self.failoverMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: Self.failoverMonitorIntervalNanoseconds)
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                await self.failoverMonitorTick()
            }
        }
    }

    /// 按当前开关与运行状态同步监视任务（轮询节拍调用）：开→启动、关或停核→停止。
    func updateFailoverMonitorState() {
        if self.closeConnectionsOnProxySwitch, self.isRuntimeRunning, !self.isRemoteTarget {
            self.startFailoverMonitorIfNeeded()
        } else {
            self.stopFailoverMonitor()
        }
    }

    func stopFailoverMonitor() {
        self.failoverMonitorTask?.cancel()
        self.failoverMonitorTask = nil
        self.failoverCleanupTask?.cancel()
        self.failoverCleanupTask = nil
        self.failoverPendingCandidates = []
        self.failoverPendingLoadBalanceGroups = []
    }

    /// 一个监视节拍：普通组清理关闭时判定恒为空，不补取（面板打开时 L1 链路照常）；
    /// 开启且本地运行时，快照停更则由本任务补取。
    func failoverMonitorTick() async {
        guard self.closeConnectionsOnProxySwitch, self.isRuntimeRunning, !self.isRemoteTarget else { return }
        let staleness = self.failoverLastSnapshotAt.map { Date().timeIntervalSince($0) } ?? .infinity
        if staleness > Self.failoverSnapshotStalenessLimit {
            await self.refreshProxyGroups()
        }
    }

    /// 消费一次 /proxies 快照（由 consumeProxyGroupsSnapshot 在 L1 消费后转投）：
    /// 令牌独立去重；基线重建后的第一次采样只建基线不算切换。
    func consumeFailoverSnapshot(current: [String: ManualSelectionGroupBaseline], fetchToken: Int) {
        guard fetchToken > self.failoverLastConsumedFetchToken else { return }
        self.failoverLastConsumedFetchToken = fetchToken
        self.failoverLastSnapshotAt = Date()

        // 评审 S2：普通清理开关由关变开时，关闭期间攒下的基线已过时（开关关闭时节拍
        // 不补取、基线停在上次面板打开时的值）——清空让下一次采样只重建基线，不算切换。
        let switchEnabled = self.closeConnectionsOnProxySwitch
        if switchEnabled, self.failoverLastConsumedSwitchEnabled == false {
            self.failoverBaseline = nil
        }
        self.failoverLastConsumedSwitchEnabled = switchEnabled

        guard let baseline = self.failoverBaseline else {
            self.failoverBaseline = current
            return
        }

        // 普通组清理受开关控制；强制入口不经此路径。
        guard self.closeConnectionsOnProxySwitch else {
            self.failoverBaseline = current
            return
        }

        let candidates = FailoverCloseDecision.switchCandidates(
            baseline: baseline,
            current: current,
            closeOrdinaryEnabled: true)
        let loadBalanceGroups = FailoverCloseDecision.loadBalanceGroupsToEvaluate(baseline: baseline, current: current)
        self.failoverBaseline = current
        self.enqueueFailoverCleanup(candidates: candidates, loadBalanceGroups: loadBalanceGroups)
    }

    /// 会话代次切换（切机、重启、重载都会清空组快照）：基线重建，未执行的旧会话候选作废。
    func noteFailoverSessionChanged() {
        self.failoverBaseline = nil
        self.failoverPendingCandidates = []
        self.failoverPendingLoadBalanceGroups = []
    }

    /// 记录最近一次隧道探测的关联键，供清理时排除自家探测连接。
    func noteFailoverProbeEvidence(_ keys: TunnelConnectionCorrelationKeys?) {
        self.failoverLastProbeEvidenceKeys = keys
    }

    // MARK: - 清理执行

    private func enqueueFailoverCleanup(candidates: [FailoverCleanupCandidate], loadBalanceGroups: [String]) {
        guard !candidates.isEmpty || !loadBalanceGroups.isEmpty else { return }
        self.failoverPendingCandidates.append(contentsOf: candidates)
        self.failoverPendingLoadBalanceGroups.append(contentsOf: loadBalanceGroups)
        guard self.failoverCleanupTask == nil else { return }
        self.failoverCleanupTask = Task { [weak self] in
            await self?.drainFailoverCleanup()
            self?.failoverCleanupTask = nil
        }
    }

    private func drainFailoverCleanup() async {
        while !Task.isCancelled {
            let candidates = self.failoverPendingCandidates
            let loadBalanceGroups = self.failoverPendingLoadBalanceGroups
            guard !candidates.isEmpty || !loadBalanceGroups.isEmpty else { return }
            self.failoverPendingCandidates = []
            self.failoverPendingLoadBalanceGroups = []

            for candidate in candidates {
                await self.performFailoverCleanup(candidate)
            }
            for group in loadBalanceGroups {
                await self.evaluateLoadBalanceCleanup(group: group)
            }
        }
    }

    /// 单个换选候选：首批与补扫都经 closeFailoverConnections（内部在关前重查当前选项）。
    private func performFailoverCleanup(_ candidate: FailoverCleanupCandidate) async {
        let controllerAtStart = self.controller
        guard let client = self.clientOrNilForFailoverCleanup() else { return }
        if case let .groupSwitched(group, oldSelection, newSelection) = candidate {
            self.appendLog(
                level: "info",
                message: self.tr("app.failover.cleanup", group, oldSelection, newSelection))
        }

        await self.closeFailoverConnections(client: client, controller: controllerAtStart, candidate: candidate)

        try? await Task.sleep(nanoseconds: Self.failoverSweepDelayNanoseconds)
        guard self.controller == controllerAtStart, self.clientOrNilForFailoverCleanup() === client else { return }
        await self.closeFailoverConnections(client: client, controller: controllerAtStart, candidate: candidate)
    }

    /// load-balance 组（无单一 now）：判定需要活连接路由，取到路由后按最新基线现算现清。
    private func evaluateLoadBalanceCleanup(group: String) async {
        let controllerAtStart = self.controller
        guard let client = self.clientOrNilForFailoverCleanup() else { return }

        await self.closeLoadBalanceConnections(group: group, client: client, controller: controllerAtStart)

        try? await Task.sleep(nanoseconds: Self.failoverSweepDelayNanoseconds)
        guard self.controller == controllerAtStart, self.clientOrNilForFailoverCleanup() === client else { return }
        await self.closeLoadBalanceConnections(group: group, client: client, controller: controllerAtStart)
    }

    /// 取活连接、过滤受影响连接并逐 ID 关闭（并发上限 4，复用既有实现）。
    /// 每批关闭前重查当前选项（proxyDetail）与客户端代次——A→B→A 时 A 已回位，放过。
    private func closeFailoverConnections(
        client: MihomoAPIService,
        controller: String,
        candidate: FailoverCleanupCandidate) async
    {
        guard self.controller == controller else { return }

        let snapshot: ConnectionRoutesSnapshot
        do {
            snapshot = try await client.request(.connections(interval: nil))
        } catch {
            self.appendLog(
                level: "error",
                message: self.tr("app.failover.routes_unavailable", error.localizedDescription))
            return
        }
        guard self.controller == controller, client === self.apiClient else { return }

        if case let .groupSwitched(group, _, newSelection) = candidate {
            guard await self.failoverSelectionConfirmed(group: group, expected: newSelection, client: client) else {
                return
            }
        }

        let ids = FailoverConnectionFilter.connectionIDs(
            routes: snapshot.connections,
            candidate: candidate,
            probeKeys: self.failoverLastProbeEvidenceKeys)
        guard !ids.isEmpty else { return }
        await self.closeFailoverConnectionIDs(ids, client: client, controller: controller, candidate: candidate)
    }

    /// load-balance：路由与最新健康基线都取到后现算死成员，命中才清理。
    private func closeLoadBalanceConnections(
        group: String,
        client: MihomoAPIService,
        controller: String) async
    {
        guard self.controller == controller,
              let current = self.failoverBaseline ?? self.manualSelectionBaseline,
              let members = current[group]?.members
        else { return }

        let snapshot: ConnectionRoutesSnapshot
        do {
            snapshot = try await client.request(.connections(interval: nil))
        } catch {
            self.appendLog(
                level: "error",
                message: self.tr("app.failover.routes_unavailable", error.localizedDescription))
            return
        }
        guard self.controller == controller, client === self.apiClient,
              let candidate = FailoverCloseDecision.loadBalanceStaleMembersCandidate(
                  group: group,
                  members: members,
                  routes: snapshot.connections,
                  current: current)
        else { return }
        self.appendLog(
            level: "info",
            message: self.tr("app.failover.cleanup_lb", group, candidate.deadMembers.joined(separator: ", ")))

        let ids = FailoverConnectionFilter.connectionIDs(
            routes: snapshot.connections,
            candidate: candidate,
            probeKeys: self.failoverLastProbeEvidenceKeys)
        guard !ids.isEmpty else { return }
        await self.closeFailoverConnectionIDs(ids, client: client, controller: controller, candidate: candidate)
    }

    private func closeFailoverConnectionIDs(
        _ ids: [String],
        client: MihomoAPIService,
        controller: String,
        candidate: FailoverCleanupCandidate) async
    {
        let failures = await Self.closeConnections(ids, using: client)
        if failures > 0 {
            self.appendLog(
                level: "warning",
                message: self.tr("log.connection.close_partial_failure", failures, ids.count))
            await self.reviewFailoverResidue(client: client, controller: controller, candidate: candidate)
        } else {
            self.appendLog(
                level: "info",
                message: self.tr(
                    "app.failover.closed",
                    candidate.groupName,
                    ids.count))
        }
    }

    /// 关闭失败后复查残留：只报告仍挂在被撤销路径上的连接，不升级为全局断连。
    private func reviewFailoverResidue(
        client: MihomoAPIService,
        controller: String,
        candidate: FailoverCleanupCandidate) async
    {
        guard self.controller == controller,
              let snapshot: ConnectionRoutesSnapshot = try? await client.request(.connections(interval: nil)),
              self.controller == controller, client === self.apiClient else { return }
        let residue = FailoverConnectionFilter.connectionIDs(
            routes: snapshot.connections,
            candidate: candidate,
            probeKeys: self.failoverLastProbeEvidenceKeys)
        guard !residue.isEmpty else { return }
        self.appendLog(
            level: "warning",
            message: self.tr("app.failover.residue", candidate.groupName, residue.count))
    }

    /// 当前选项与判定时一致才清理（读 proxyDetail；组不在或 now 已回旧值都放过）。
    private func failoverSelectionConfirmed(group: String, expected: String, client: MihomoAPIService) async -> Bool {
        guard let fresh: ProxyGroup = try? await client.request(.proxyDetail(name: group)) else { return false }
        return fresh.now?.trimmedNonEmpty == expected
    }

    /// 清理用客户端：与当前会话客户端同代次才可用（切机/重启后旧客户端的迟到结果不作数）。
    private func clientOrNilForFailoverCleanup() -> MihomoAPIService? {
        guard let client = try? self.clientOrThrow(), client === self.apiClient else { return nil }
        return client
    }

    // MARK: - 地区锁定预留：强制清理入口（不受普通开关控制）

    /// 重载前保存：各组的当前选择（旧路径）与当时挂在该路径上的连接 ID。
    /// 供重载后 performForcedFailoverCleanup 使用。
    func prepareForcedCleanupScopes(groups: [String]) async -> [FailoverForcedCleanupScope] {
        guard !groups.isEmpty, let client = self.clientOrNilForFailoverCleanup() else { return [] }

        let snapshot: ConnectionRoutesSnapshot
        do {
            snapshot = try await client.request(.connections(interval: nil))
        } catch {
            return []
        }
        guard client === self.apiClient else { return [] }

        var scopes: [FailoverForcedCleanupScope] = []
        for group in groups {
            guard let detail: ProxyGroup = try? await client.request(.proxyDetail(name: group)),
                  let revoked = detail.now?.trimmedNonEmpty
            else { continue }
            let connectionIDs = snapshot.connections
                .filter {
                    $0.type != "Inner"
                        && FailoverConnectionFilter.isOnRevokedPath($0, group: group, revokedSelection: revoked)
                }
                .map(\.id)
            scopes.append(
                FailoverForcedCleanupScope(
                    group: group,
                    revokedSelection: revoked,
                    savedConnectionIDs: connectionIDs))
        }
        return scopes
    }

    /// 各组当前选择的快照（重载前保存旧路径的轻量形态：组名 → 当前选择）。
    func snapshotSelectionsForForcedCleanup() -> [String: String] {
        var selections: [String: String] = [:]
        for group in self.proxyGroups {
            if let now = group.now?.trimmedNonEmpty {
                selections[group.name] = now
            }
        }
        return selections
    }

    /// 锁定范围强制清理（不受 clashbar.proxy.switch.close_connections 控制）。
    /// 关闭规则：当前路由相邻下级核对仍挂被撤销路径的连接；重载后组已消失时，
    /// 对保存过 ID 的连接按「被撤销节点仍在链上」兜底核对（ID 不跨重载复用，
    /// 但仍以链上证据为准，宁可漏关不误关）。
    func performForcedFailoverCleanup(_ scopes: [FailoverForcedCleanupScope]) async {
        guard !scopes.isEmpty, let client = self.clientOrNilForFailoverCleanup() else { return }
        let controllerAtStart = self.controller

        for scope in scopes {
            await self.performForcedCleanup(scope: scope, client: client, controller: controllerAtStart)
            // 补扫一轮晚到的连接（重载刚完成时连接表可能还在填充）。
            try? await Task.sleep(nanoseconds: Self.failoverSweepDelayNanoseconds)
            guard self.controller == controllerAtStart, self.clientOrNilForFailoverCleanup() === client else { return }
            await self.performForcedCleanup(scope: scope, client: client, controller: controllerAtStart)
        }
    }

    private func performForcedCleanup(
        scope: FailoverForcedCleanupScope,
        client: MihomoAPIService,
        controller: String) async
    {
        guard self.controller == controller else { return }

        let snapshot: ConnectionRoutesSnapshot
        do {
            snapshot = try await client.request(.connections(interval: nil))
        } catch {
            self.appendLog(
                level: "error",
                message: self.tr("app.failover.routes_unavailable", error.localizedDescription))
            return
        }
        guard self.controller == controller, client === self.apiClient else { return }

        let groupStillExists = self.failoverBaseline?[scope.group] != nil
            || self.manualSelectionBaseline?[scope.group] != nil
            || self.proxyGroups.contains { $0.name == scope.group }

        let ids = snapshot.connections
            .filter { route in
                guard route.type != "Inner" else { return false }
                if let probeKeys = self.failoverLastProbeEvidenceKeys,
                   FailoverConnectionFilter.isProbeConnection(route, keys: probeKeys)
                {
                    return false
                }
                if FailoverConnectionFilter.isOnRevokedPath(
                    route,
                    group: scope.group,
                    revokedSelection: scope.revokedSelection)
                {
                    return true
                }
                // 组在重载后消失：保存过 ID 的连接以「被撤销节点仍在链上」兜底。
                return !groupStillExists
                    && scope.savedConnectionIDs.contains(route.id)
                    && route.chains.contains(scope.revokedSelection)
            }
            .map(\.id)
        guard !ids.isEmpty else { return }

        let failures = await Self.closeConnections(ids, using: client)
        if failures > 0 {
            self.appendLog(
                level: "warning",
                message: self.tr("log.connection.close_partial_failure", failures, ids.count))
        } else {
            self.appendLog(
                level: "info",
                message: self.tr(
                    "app.failover.forced_closed",
                    scope.group,
                    scope.revokedSelection,
                    ids.count))
        }
    }
}

/// 强制清理范围（地区锁定批次预留）：组名＋被撤销的路径（旧选择）＋重载前挂在该路径上的连接 ID。
struct FailoverForcedCleanupScope: Equatable, Sendable {
    let group: String
    let revokedSelection: String
    let savedConnectionIDs: [String]
}
