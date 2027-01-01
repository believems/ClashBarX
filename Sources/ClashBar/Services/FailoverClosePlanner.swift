import Foundation

// v1.5 件F（CORE_UPGRADE_SPEC r10）：故障切换自动断连的纯逻辑层——
// 换选判定（可注入的纯函数）与受影响连接过滤；监视任务与执行接线在
// AppViewModel+FailoverCleanup。普通组受 clashbar.proxy.switch.close_connections
// 控制（默认关）；锁定范围强制清理入口不受该开关控制（供地区锁定批次调用）。

/// 一次待清理的候选。
enum FailoverCleanupCandidate: Equatable, Sendable {
    /// 组确实换选（fallback，或有失效证据的 url-test/smart）：清理仍挂在旧选择上的连接。
    case groupSwitched(group: String, oldSelection: String, newSelection: String)
    /// load-balance 无单一 now：按活连接的实际成员与健康状态判定，清理挂在失效成员上的连接。
    case loadBalanceStaleMembers(group: String, deadMembers: [String])

    var groupName: String {
        switch self {
        case let .groupSwitched(group, _, _): group
        case let .loadBalanceStaleMembers(group, _): group
        }
    }

    var deadMembers: [String] {
        switch self {
        case .groupSwitched: []
        case let .loadBalanceStaleMembers(_, deadMembers): deadMembers
        }
    }
}

/// 换选判定（纯函数）。输入为两次 /proxies 快照的基线（含全部代理与组的原始健康样本，
/// 未截断、未按展示过滤）与开关；输出待清理候选。load-balance 判定需要活连接路由，
/// 单独经 `loadBalanceStaleMembersCandidate` 在取到路由后计算。
enum FailoverCloseDecision {
    /// fallback／url-test／smart 的换选判定（不需要活连接路由）。
    static func switchCandidates(
        baseline: [String: ManualSelectionGroupBaseline]?,
        current: [String: ManualSelectionGroupBaseline],
        closeOrdinaryEnabled: Bool) -> [FailoverCleanupCandidate]
    {
        guard closeOrdinaryEnabled, let baseline else { return [] }

        var candidates: [FailoverCleanupCandidate] = []
        for (name, currentGroup) in current.sorted(by: { $0.key < $1.key }) {
            guard let prior = baseline[name], prior.members == currentGroup.members else { continue }
            let type = Self.normalizedType(currentGroup.type)

            switch type {
            case "fallback":
                // fallback 确实换选就清理。
                if let old = prior.now?.trimmedNonEmpty,
                   let new = currentGroup.now?.trimmedNonEmpty,
                   old != new
                {
                    candidates.append(.groupSwitched(group: name, oldSelection: old, newSelection: new))
                }
            case "urltest", "smart":
                // 必须有可比对的新旧路径和旧节点本代失效证据（本轮最新健康样本为 0）；
                // 纯延迟变化不动。
                if let old = prior.now?.trimmedNonEmpty,
                   let new = currentGroup.now?.trimmedNonEmpty,
                   old != new,
                   isNodeDeadInCurrent(old, current: current)
                {
                    candidates.append(.groupSwitched(group: name, oldSelection: old, newSelection: new))
                }
            default:
                continue
            }
        }
        return candidates
    }

    /// 需要做 load-balance 判定的组（成员未变且无单一 now）。
    static func loadBalanceGroupsToEvaluate(
        baseline: [String: ManualSelectionGroupBaseline]?,
        current: [String: ManualSelectionGroupBaseline]) -> [String]
    {
        guard let baseline else { return [] }
        var groups: [String] = []
        for (name, currentGroup) in current.sorted(by: { $0.key < $1.key }) {
            guard let prior = baseline[name], prior.members == currentGroup.members,
                  Self.normalizedType(currentGroup.type) == "loadbalance" else { continue }
            if currentGroup.now?.trimmedNonEmpty == nil {
                groups.append(name)
            }
        }
        return groups
    }

    /// load-balance 判定：按活连接的实际成员与健康状态，找出挂在失效成员上的连接候选。
    static func loadBalanceStaleMembersCandidate(
        group: String,
        members: [String],
        routes: [ConnectionRoutesSnapshot.Route],
        current: [String: ManualSelectionGroupBaseline]) -> FailoverCleanupCandidate?
    {
        let deadMembers = self.liveMembers(group: group, routes: routes, members: members)
            .filter { self.isNodeDeadInCurrent($0, current: current) }
        guard !deadMembers.isEmpty else { return nil }
        return .loadBalanceStaleMembers(group: group, deadMembers: deadMembers)
    }

    /// mihomo /proxies 的 type 取值是 Selector/URLTest/Fallback/LoadBalance 等
    /// （无连字符），YAML 声明风格是 url-test/load-balance：去连字符小写后比较，两种形态都兼容。
    static func normalizedType(_ type: String?) -> String {
        (type ?? "").lowercased().replacingOccurrences(of: "-", with: "")
    }

    /// 旧节点本代失效证据：本轮该节点（/proxies 条目）最新健康样本为 0；
    /// 用响应内原始样本，不用 UI 合并后的历史零值。无样本不算证据。
    static func isNodeDeadInCurrent(_ node: String, current: [String: ManualSelectionGroupBaseline]) -> Bool {
        guard let history = current[node]?.delayHistory, let latest = history.last else {
            return false
        }
        return latest == 0
    }

    /// load-balance 活连接实际使用的成员（该组相邻下级）。
    static func liveMembers(
        group: String,
        routes: [ConnectionRoutesSnapshot.Route],
        members: [String]) -> [String]
    {
        let memberSet = Set(members)
        var live: [String] = []
        for route in routes where route.chains.contains(group) {
            guard let index = route.chains.firstIndex(of: group), index > 0 else { continue }
            let below = route.chains[index - 1]
            if memberSet.contains(below), !live.contains(below) {
                live.append(below)
            }
        }
        return live
    }
}

/// 受影响连接过滤（纯函数）：按 chains 中组与其相邻下级核对，排除 Inner、
/// 探测连接与无关流量。
enum FailoverConnectionFilter {
    /// 待清理连接 ID。
    static func connectionIDs(
        routes: [ConnectionRoutesSnapshot.Route],
        candidate: FailoverCleanupCandidate,
        probeKeys: TunnelConnectionCorrelationKeys?) -> [String]
    {
        routes.filter { route in
            guard route.type != "Inner" else { return false }
            if let probeKeys, isProbeConnection(route, keys: probeKeys) {
                return false
            }
            switch candidate {
            case let .groupSwitched(group, oldSelection, _):
                return self.isOnRevokedPath(route, group: group, revokedSelection: oldSelection)
            case let .loadBalanceStaleMembers(group, deadMembers):
                guard let index = route.chains.firstIndex(of: group), index > 0 else { return false }
                return deadMembers.contains(route.chains[index - 1])
            }
        }
        .map(\.id)
    }

    /// 连接在组下方挂的正是被撤销的选择（相邻下级核对；嵌套组经该下级进链同样命中）。
    static func isOnRevokedPath(
        _ route: ConnectionRoutesSnapshot.Route,
        group: String,
        revokedSelection: String) -> Bool
    {
        guard let index = route.chains.firstIndex(of: group), index > 0 else { return false }
        return route.chains[index - 1] == revokedSelection
    }

    /// 探测连接：与本进程最近一次隧道探测的关联键匹配（本机源地址＋临时源端口＋
    /// 目标主机与端口＋网络；地址键为 nil 时退化为不按地址核对）。
    static func isProbeConnection(
        _ route: ConnectionRoutesSnapshot.Route,
        keys: TunnelConnectionCorrelationKeys) -> Bool
    {
        guard let metadata = route.metadata else { return false }
        if let requiredAddress = keys.sourceAddress {
            guard metadata.sourceIP?.trimmedNonEmpty == requiredAddress else { return false }
        }
        return metadata.sourcePort == keys.sourcePort
            && metadata.host?.trimmedNonEmpty == keys.targetHost
            && metadata.destinationPort == keys.targetPort
            && (metadata.network?.trimmedNonEmpty ?? "tcp") == keys.network
    }
}
