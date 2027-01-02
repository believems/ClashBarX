import AppKit
import Foundation

// v1.5 件L L2.3c2（CORE_UPGRADE_SPEC 件L L2.3「重测与结果复制」「启用／改锁／解除」
// 「通用组与空池策略」）：链路图视图的数据装配（纯逻辑、可单测）。目录（原始顺序）＋
// 准入账本＋映射说明＋运行态拼成行模型；未经核验的节点不得显示成已核验（:347）。
// 报告文本仅在用户点击复制时生成并写入剪贴板：只含组名／节点名／国家码／状态／地址族／
// 时间／未知原因，不含原始 IP、凭据、订阅地址与节点服务器地址；后台不复制、不记录。

// MARK: - 行模型（纯值）

/// 地址族展示三态（L4 第 6 项：显示实际地址族、未知及仅 v4 状态）。
enum RegionLockLinkGraphAddressFamily: Equatable, Sendable {
    case dualStack
    case ipv4Only
    case unknown
}

/// 链路图节点行：目录候选与账本记录按身份拼接；status 为 nil＝无记录（未核验）。
struct RegionLockLinkGraphRow: Equatable, Sendable {
    let identity: String
    /// 显示名（经名称映射解析后的原名）。
    let displayName: String
    let provider: String?
    let status: RegionAdmissionStatus?
    /// 记录可沿用（未到期、无时钟倒退、有效期可判定）；过期记录展示侧标注「已过期」。
    let isRecordUsable: Bool
    /// 实测国家（与期望分列；未知为 nil）。
    let measuredCountry: String?
    let expectedCountry: String
    let addressFamily: RegionLockLinkGraphAddressFamily
    let sampledAt: Date?
    let validUntil: Date?
    /// 未知原因（RegionProbeUnknownReason.rawValue；无则 nil）。
    let unknownReason: String?

    /// 已核验＝记录可沿用且结论明确（合格／不合格／不适用）；未知与未核验不算。
    var isVerified: Bool {
        self.isRecordUsable && self.status != nil && self.status != .unknown
    }
}

/// 通用出口组行（D20：区分已收窄／未同国／手选目标不可用／已阻断／豁免）。
struct RegionLockLinkGraphGeneralGroupRow: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case narrowed
        case notSameCountry
        case blocked
        case excluded
        case manualTargetUnavailable
        /// 保留原路径（无证据或同国可达，未改写）。
        case kept
    }

    let group: String
    let displayName: String
    let manualTarget: String?
    let state: State
}

/// 改锁地区选项（D16：空池不可新选；已锁地区变空仍在列可查看）。
struct RegionLockLinkGraphOption: Equatable, Sendable {
    let option: String
    let displayName: String
    /// 建议表国家码；nil＝无建议（链路图不可确认，须系统页手选国家）。
    let country: String?
    /// 候选节点数；nil＝目录不可判定（配置目录不可解析，同设置页口径，不可新选）。
    let candidateCount: Int?
    let isCurrent: Bool

    var isSelectable: Bool {
        (self.candidateCount ?? 0) > 0 && self.country != nil
    }
}

/// 改锁二次确认草稿（先显示旧目标与新目标；取消＝视图清空草稿，零写入）。
struct RegionLockLinkGraphChangeLockDraft: Equatable, Sendable {
    let oldOption: String
    let oldCountry: String
    let newOption: String
    let newCountry: String
    let isSelectable: Bool

    var isConfirmable: Bool {
        self.isSelectable
            && !self.newOption.isEmpty
            && !self.newCountry.isEmpty
            && !(self.newOption == self.oldOption && self.newCountry == self.oldCountry)
    }
}

/// 链路图整页模型（运行态事实＋行模型；视图只读）。
struct RegionLockLinkGraphModel: Equatable, Sendable {
    let phase: RegionLockPhase
    let lockedGroup: String
    let lockedOption: String
    let expectedCountry: String
    /// 实测国家集合（排序稳定展示）。
    let measuredCountries: [String]
    let progress: RegionLockProgress?
    let lastVerifiedAt: Date?
    let nextRecheckAt: Date?
    let blockedReason: RegionLockBlockedReason?
    let driftPendingConfirmation: Bool
    let drifts: [RegionLockDriftRecord]
    let rows: [RegionLockLinkGraphRow]
    let generalGroups: [RegionLockLinkGraphGeneralGroupRow]
    let options: [RegionLockLinkGraphOption]
    let isRemoteTarget: Bool
    /// 评审 I2：探测在途（activeProbe 非 nil）——重测按钮在途禁用，避免静默被拒。
    let isProbeInFlight: Bool
    /// r19 D35：零证据提示（重试已排程／封顶停止／仅手动；摘要区与设置区同口径）。
    var zeroEvidencePrompt: RegionLockZeroEvidencePrompt?

    /// 未启用＝空态（紧凑提示＋关闭）。
    var isEmpty: Bool {
        self.phase == .idle
    }
}

// MARK: - 装配（纯函数，供单测直测）

/// 与 RegionLockCoordinator 同款形态：纯逻辑但标注 @MainActor（消费账本的
/// MainActor 判定函数 isRecordUsable；无 IO、无网络，单测同入口直测）。
@MainActor
enum RegionLockLinkGraphAssembler {
    /// 锁定选项子树候选（目录顺序、按身份去重）拼接账本记录。
    static func rows(
        option: String,
        catalog: RegionCandidateCatalog,
        records: [RegionAdmissionRecord],
        expectedCountry: String,
        displayName: (String) -> String = { $0 },
        now: Date) -> [RegionLockLinkGraphRow]
    {
        let byIdentity = Dictionary(records.map { ($0.identity, $0) }, uniquingKeysWith: { _, last in last })
        return self.subtreeCandidates(option: option, catalog: catalog).map { candidate in
            let record = byIdentity[candidate.identity]
            let usable = record.map {
                RegionAdmissionStore.isRecordUsable($0, identity: candidate.identity, now: now)
            } ?? false
            return RegionLockLinkGraphRow(
                identity: candidate.identity,
                displayName: displayName(candidate.name),
                provider: candidate.provider,
                status: record?.status,
                isRecordUsable: usable,
                measuredCountry: record?.country,
                expectedCountry: expectedCountry,
                addressFamily: self.addressFamily(of: record),
                sampledAt: record?.sampledAt,
                validUntil: record?.validUntil,
                unknownReason: record?.unknownReason)
        }
    }

    /// 通用组行：note.generalGroups 逐组取状态；手选目标被准入剔除（hints）优先呈现。
    static func generalGroupRows(
        note: RegionRestrictionNote?,
        hints: [RegionLockHint],
        displayName: (String) -> String = { $0 }) -> [RegionLockLinkGraphGeneralGroupRow]
    {
        guard let note else { return [] }
        let unavailableGroups = Set(hints.filter { $0.kind == .manualTargetUnavailable }.map(\.group))
        return note.generalGroups.map { status in
            let state: RegionLockLinkGraphGeneralGroupRow.State = if unavailableGroups.contains(status.group) {
                .manualTargetUnavailable
            } else if status.excluded {
                .excluded
            } else if status.narrowed {
                .narrowed
            } else if status.blocked {
                .blocked
            } else if status.sameCountryPathAvailable == false {
                .notSameCountry
            } else {
                .kept
            }
            return RegionLockLinkGraphGeneralGroupRow(
                group: status.group,
                displayName: displayName(status.group),
                manualTarget: status.manualTarget.map(displayName),
                state: state)
        }
    }

    /// 改锁选项（原始目录顺序；空池计数 0／目录不可判定 nil 均不可新选；国家取
    /// 三态推导的 derived 投影——组名优先、节点名兜底，与弹层／代理页同口径）。
    static func changeLockOptions(
        originalOptions: [String],
        catalog: RegionCandidateCatalog?,
        lockedOption: String,
        countryTable: RegionCountryTable?,
        displayName: (String) -> String = { $0 }) -> [RegionLockLinkGraphOption]
    {
        originalOptions.map { option in
            let subtree = catalog.map {
                RegionLockProbeTargetCollector.subtreeCandidates(option: option, catalog: $0)
            }
            let suggestion = RegionLockCountryDerivation.suggest(
                option: option, nodeNames: subtree?.nodeNames ?? [], table: countryTable)
            return RegionLockLinkGraphOption(
                option: option,
                displayName: displayName(option),
                country: suggestion.derivedCode,
                candidateCount: subtree?.candidateCount,
                isCurrent: option == lockedOption)
        }
    }

    /// 地址族：无记录或未知＝unknown（不冒充双栈）；其余按 ipv4Only 标志。
    static func addressFamily(of record: RegionAdmissionRecord?) -> RegionLockLinkGraphAddressFamily {
        guard let record, record.status != .unknown else { return .unknown }
        return record.ipv4Only ? .ipv4Only : .dualStack
    }

    /// 子树候选遍历（与探测目标装配同序：目录 nodes 顺序、子组递归、按身份去重；
    /// 不做 nodeJSON 可序列化过滤——展示面收全部有身份的候选）。
    private static func subtreeCandidates(
        option: String, catalog: RegionCandidateCatalog) -> [RegionNodeCandidate]
    {
        var visitedGroups: Set<String> = []
        var seenIdentities: Set<String> = []
        var result: [RegionNodeCandidate] = []
        func walk(_ name: String) {
            for candidate in catalog.nodes[name] ?? [] where seenIdentities.insert(candidate.identity).inserted {
                result.append(candidate)
            }
            guard let info = catalog.groups[name], !visitedGroups.contains(name) else { return }
            visitedGroups.insert(name)
            for member in info.members {
                switch member {
                case let .node(nodeName, _):
                    walk(nodeName)
                case let .group(subName):
                    walk(subName)
                case .builtin, .unresolved:
                    continue
                }
            }
        }
        walk(option)
        return result
    }
}

// MARK: - 展示文案（视图与报告共用；key 统一 ui.regionlock.linkgraph.*）

enum RegionLockLinkGraphText {
    static func statusText(_ row: RegionLockLinkGraphRow, t: (String) -> String) -> String {
        guard let status = row.status else { return t("ui.regionlock.linkgraph.status.unverified") }
        guard row.isRecordUsable else { return t("ui.regionlock.linkgraph.status.expired") }
        return switch status {
        case .qualified:
            t("ui.regionlock.linkgraph.status.qualified")
        case .unqualified:
            t("ui.regionlock.linkgraph.status.unqualified")
        case .unknown:
            t("ui.regionlock.linkgraph.status.unknown")
        case .notApplicable:
            t("ui.regionlock.linkgraph.status.not_applicable")
        }
    }

    static func familyText(_ family: RegionLockLinkGraphAddressFamily, t: (String) -> String) -> String {
        switch family {
        case .dualStack:
            t("ui.regionlock.linkgraph.family.dual_stack")
        case .ipv4Only:
            t("ui.regionlock.linkgraph.family.ipv4_only")
        case .unknown:
            t("ui.regionlock.linkgraph.family.unknown")
        }
    }

    static func phaseText(_ phase: RegionLockPhase, t: (String) -> String) -> String {
        switch phase {
        case .idle:
            t("ui.regionlock.linkgraph.phase.idle")
        case .pendingVerification:
            t("ui.regionlock.linkgraph.phase.pending_verification")
        case .locked:
            t("ui.regionlock.linkgraph.phase.locked")
        case .blocked:
            t("ui.regionlock.linkgraph.phase.blocked")
        case .applyFailed:
            t("ui.regionlock.linkgraph.phase.apply_failed")
        case .protectionUnconfirmed:
            t("ui.regionlock.linkgraph.phase.protection_unconfirmed")
        }
    }

    static func blockedReasonText(_ reason: RegionLockBlockedReason, t: (String) -> String) -> String {
        switch reason {
        case .unverified:
            t("ui.regionlock.linkgraph.blocked.unverified")
        case .unknown:
            t("ui.regionlock.linkgraph.blocked.unknown")
        case .deviated:
            t("ui.regionlock.linkgraph.blocked.deviated")
        case .unavailable:
            t("ui.regionlock.linkgraph.blocked.unavailable")
        case .optionInvalid:
            t("ui.regionlock.linkgraph.blocked.option_invalid")
        }
    }

    static func generalStateText(
        _ state: RegionLockLinkGraphGeneralGroupRow.State, t: (String) -> String) -> String
    {
        switch state {
        case .narrowed:
            t("ui.regionlock.linkgraph.general.state.narrowed")
        case .notSameCountry:
            t("ui.regionlock.linkgraph.general.state.not_same_country")
        case .blocked:
            t("ui.regionlock.linkgraph.general.state.blocked")
        case .excluded:
            t("ui.regionlock.linkgraph.general.state.excluded")
        case .manualTargetUnavailable:
            t("ui.regionlock.linkgraph.general.state.manual_unavailable")
        case .kept:
            t("ui.regionlock.linkgraph.general.state.kept")
        }
    }

    /// 改锁下拉选项文案：当前标注；目录不可判定（nil）／空池（0）／无国家建议标注
    /// 不可选原因（协同评审次要修正3：目录不可判定不冒充空池，与设置页口径一致）。
    static func changeOptionLabel(
        _ option: RegionLockLinkGraphOption, t: (String) -> String) -> String
    {
        var label = option.displayName
        if let country = option.country {
            label += " (\(country))"
        }
        if option.isCurrent {
            label += " · " + t("ui.regionlock.linkgraph.change.current")
        }
        if option.candidateCount == nil {
            label += " · " + t("ui.regionlock.linkgraph.change.undeterminable")
        } else if option.candidateCount == 0 {
            label += " · " + t("ui.regionlock.linkgraph.change.empty_pool")
        } else if option.country == nil {
            label += " · " + t("ui.regionlock.linkgraph.change.no_country")
        }
        return label
    }

    /// 未知原因文案：rawValue → 语言包 key；无法识别回退通用未知；nil 不显示。
    static func unknownReasonText(_ rawValue: String?, t: (String) -> String) -> String? {
        guard let rawValue else { return nil }
        let key = switch RegionProbeUnknownReason(rawValue: rawValue) {
        case .portExhausted:
            "ui.regionlock.linkgraph.unknown_reason.port_exhausted"
        case .portConflict:
            "ui.regionlock.linkgraph.unknown_reason.port_conflict"
        case .startupFailed:
            "ui.regionlock.linkgraph.unknown_reason.startup_failed"
        case .cancelled:
            "ui.regionlock.linkgraph.unknown_reason.cancelled"
        case .timedOut:
            "ui.regionlock.linkgraph.unknown_reason.timed_out"
        case .noResponse:
            "ui.regionlock.linkgraph.unknown_reason.no_response"
        case .connectionFailed:
            "ui.regionlock.linkgraph.unknown_reason.connection_failed"
        case .redirectAnomaly:
            "ui.regionlock.linkgraph.unknown_reason.redirect_anomaly"
        case .rateLimited:
            "ui.regionlock.linkgraph.unknown_reason.rate_limited"
        case .authFailed:
            "ui.regionlock.linkgraph.unknown_reason.auth_failed"
        case .wrongAddressFamily:
            "ui.regionlock.linkgraph.unknown_reason.wrong_address_family"
        case .serviceConflict:
            "ui.regionlock.linkgraph.unknown_reason.service_conflict"
        case .invalidResponse:
            "ui.regionlock.linkgraph.unknown_reason.invalid_response"
        case .environmentUnequivalent:
            "ui.regionlock.linkgraph.unknown_reason.environment_unequivalent"
        case .indeterminable:
            "ui.regionlock.linkgraph.unknown_reason.indeterminable"
        case nil:
            "ui.regionlock.linkgraph.unknown_reason.generic"
        }
        return t(key)
    }
}

// MARK: - 报告文本（纯函数；仅用户点击复制时消费）

enum RegionLockLinkGraphReportBuilder {
    /// 脱敏口径：只消费行模型字段（组名／节点显示名／国家码／状态／地址族／时间／
    /// 未知原因），不接触节点 payload——原始 IP、凭据、订阅地址、服务器地址结构性不入报告。
    static func text(
        model: RegionLockLinkGraphModel,
        machineName: String,
        timestamp: String,
        t: (String, [CVarArg]) -> String) -> String
    {
        func plain(_ key: String) -> String {
            t(key, [])
        }
        let none = plain("ui.regionlock.linkgraph.report.none")
        let notVerified = plain("ui.regionlock.linkgraph.report.not_verified")
        var lines: [String] = [
            plain("ui.regionlock.linkgraph.report.title"),
            t("ui.regionlock.linkgraph.report.machine", [machineName]),
            t("ui.regionlock.linkgraph.report.time", [timestamp]),
            t("ui.regionlock.linkgraph.report.target", [model.lockedGroup, model.lockedOption, model.expectedCountry]),
            t("ui.regionlock.linkgraph.report.phase", [RegionLockLinkGraphText.phaseText(model.phase, t: plain)]),
            plain("ui.regionlock.linkgraph.report.nodes_title"),
        ]
        if model.rows.isEmpty {
            lines.append("- " + none)
        }
        for row in model.rows {
            lines.append(t("ui.regionlock.linkgraph.report.node_line", [
                row.displayName,
                RegionLockLinkGraphText.statusText(row, t: plain),
                row.expectedCountry,
                row.measuredCountry ?? none,
                RegionLockLinkGraphText.familyText(row.addressFamily, t: plain),
                row.sampledAt.map(ValueFormatter.dateTime) ?? notVerified,
                row.validUntil.map(ValueFormatter.dateTime) ?? none,
                RegionLockLinkGraphText.unknownReasonText(row.unknownReason, t: plain) ?? none,
            ]))
        }
        lines.append(plain("ui.regionlock.linkgraph.report.general_title"))
        if model.generalGroups.isEmpty {
            lines.append("- " + none)
        }
        for group in model.generalGroups {
            lines.append(t("ui.regionlock.linkgraph.report.general_line", [
                group.displayName,
                group.manualTarget ?? none,
                RegionLockLinkGraphText.generalStateText(group.state, t: plain),
            ]))
        }
        lines.append(plain("ui.regionlock.linkgraph.report.boundary_title"))
        for key in [
            "ui.regionlock.linkgraph.boundary.routing",
            "ui.regionlock.linkgraph.boundary.node_name",
            "ui.regionlock.linkgraph.boundary.machine",
            "ui.regionlock.linkgraph.boundary.dns",
        ] {
            lines.append("- " + plain(key))
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - 模型缓存条目

/// 整页模型缓存条目（键＋模型）。键＝配置稳定 ID＋远程态＋远程目标机器 ID＋分钟桶
/// （复验 Important-1/Minor-2 及追加批）：内核停转下切换配置不发事件也不串用上一配置
/// 的模型；远程目标切换（selectTarget 同步改 activeTargetID、remoteTargetChanged 事件
/// 异步消化）在事件消化前读取即按机器 ID 失配重建；跨分钟桶重建让「合格／已过期」
/// 徽标随时钟推进刷新。缓存仍由编排关键点（每事件／进度发布）整体失效。
struct RegionLockLinkGraphModelCacheEntry {
    let configID: String?
    let isRemote: Bool
    /// 远程目标机器 ID（remoteMachineStore.activeTargetID；本地恒 nil）。
    let remoteTargetID: UUID?
    /// 分钟桶（Int(now.timeIntervalSince1970 / 60)）。
    let minuteBucket: Int
    let model: RegionLockLinkGraphModel

    func matches(configID: String?, isRemote: Bool, remoteTargetID: UUID?, minuteBucket: Int) -> Bool {
        self.configID == configID
            && self.isRemote == isRemote
            && self.remoteTargetID == remoteTargetID
            && self.minuteBucket == minuteBucket
    }
}

// MARK: - AppViewModel 接入

@MainActor
extension AppViewModel {
    // MARK: 入口（L2.3c1 接线呈现）

    /// 呈现链路图 sheet（入口按钮由 L2.3c1 放置；sheet 挂点同先例
    /// ExitRegionSectionView 的 isPresented 形态）。
    func presentRegionLockLinkGraph() {
        self.isRegionLockLinkGraphSheetVisible = true
    }

    func dismissRegionLockLinkGraph() {
        self.isRegionLockLinkGraphSheetVisible = false
    }

    // MARK: 单节点重测

    /// 单节点重测（链路图行入口）：复用整组手动探测的单飞行、代次与落账流程，仅按
    /// 身份过滤探测目标。空身份集等价整组重测。评审 I1：过滤身份随事件关联值绑定到
    /// 本轮探测登记（ActiveProbe.identities），不用共享存储过滤器——偏离重测等非手动
    /// 轮恒整组，天然不泄漏；在途被拒由状态机给 probe_busy 提示（评审 I2）。
    func regionLockRequestManualProbe(identities: [String]) async {
        let filter = Set(identities)
        guard !filter.isEmpty else {
            await self.regionLockRequestManualProbe()
            return
        }
        await self.regionLockHandle(
            .manualProbeRequested(identities: filter), effects: self.regionLockEffectsOverride)
    }

    // MARK: 数据装配（评审 I3：缓存化，装配移出 View 热路径）

    /// 链路图整页模型（View body 只读此入口）：按缓存条目键（配置稳定 ID＋远程态＋
    /// 远程目标机器 ID＋分钟桶，见 RegionLockLinkGraphModelCacheEntry）命中——内核停转
    /// 下切换配置、远程目标 A→B 切换在事件消化前、跨分钟桶均按键失配重建；重建用缓存
    /// 目录＋缓存国家表，无关键点变化时零合成。
    func regionLockLinkGraphModel(now: Date = Date()) -> RegionLockLinkGraphModel {
        let configID = self.manualSelectionConfigID
        let isRemote = self.isRemoteTarget
        let remoteTargetID = self.remoteMachineStore.activeTargetID
        let minuteBucket = Int(now.timeIntervalSince1970 / 60)
        if let cached = self.regionLockLinkGraphModelCache,
           cached.matches(
               configID: configID,
               isRemote: isRemote,
               remoteTargetID: remoteTargetID,
               minuteBucket: minuteBucket)
        {
            return cached.model
        }
        let model = self.buildRegionLockLinkGraphModel(now: now)
        self.regionLockLinkGraphModelCache = RegionLockLinkGraphModelCacheEntry(
            configID: configID,
            isRemote: isRemote,
            remoteTargetID: remoteTargetID,
            minuteBucket: minuteBucket,
            model: model)
        return model
    }

    /// 编排事件消化后的缓存失效（编排循环逐事件调用）：整页模型每事件失效；目录在
    /// 配置／证据关键点（内核就绪／外部输入变化／探测落定／产物应用落定／远程切换）失效。
    func regionLockLinkGraphNoteEventDigested(_ event: RegionLockEvent) {
        self.regionLockLinkGraphModelCache = nil
        switch event {
        case .coreReady, .externalInputChanged, .probeSettled, .applySettled, .remoteTargetChanged:
            self.regionLockLinkGraphCatalogCache = nil
        default:
            break
        }
    }

    /// 缓存目录（按配置稳定 ID＋远程态键控；键不符或关键点失效后重算一次并计数）。
    /// 与编排世界快照用的 regionLockCurrentCatalog() 分离——后者每次新鲜计算，保证
    /// 外部输入变化当轮的世界快照不被缓存遮蔽。
    private func regionLockLinkGraphCachedCatalog() -> RegionCandidateCatalog? {
        let configID = self.manualSelectionConfigID
        let isRemote = self.isRemoteTarget
        if let cache = self.regionLockLinkGraphCatalogCache,
           cache.configID == configID, cache.isRemote == isRemote
        {
            return cache.catalog
        }
        let catalog = self.regionLockCurrentCatalog()
        self.regionLockLinkGraphCatalogCache = (configID: configID, isRemote: isRemote, catalog: catalog)
        self.regionLockLinkGraphCatalogBuildCount += 1
        return catalog
    }

    /// 整页模型重建（纯读）：运行态＋策略＋缓存目录＋账本＋映射说明拼接。
    private func buildRegionLockLinkGraphModel(now: Date) -> RegionLockLinkGraphModel {
        let runtime = self.regionLockState
        let policy = self.manualSelectionConfigID.flatMap { self.regionLockPolicyStore.policy(configID: $0) }
        let note = self.confirmedRunningLaunchForCurrentSource?.launch.regionLockMapping
        let catalog = self.regionLockLinkGraphCachedCatalog()
        let group = runtime.lockedGroup.isEmpty ? (policy?.group ?? "") : runtime.lockedGroup
        let option = runtime.lockedOption.isEmpty ? (policy?.option ?? "") : runtime.lockedOption
        let expectedCountry = runtime.expectedCountry.isEmpty ? (policy?.country ?? "") : runtime.expectedCountry
        let records: [RegionAdmissionRecord] = if let configID = self.manualSelectionConfigID, !group.isEmpty {
            self.regionAdmissionStore.records(configID: configID, group: group)
        } else {
            []
        }
        let displayName: (String) -> String = { self.regionLockDisplayName($0) }
        let rows = RegionLockLinkGraphAssembler.rows(
            option: option,
            catalog: catalog ?? RegionCandidateCatalog.empty(),
            records: records,
            expectedCountry: expectedCountry,
            displayName: displayName,
            now: now)
        let generalGroups = RegionLockLinkGraphAssembler.generalGroupRows(
            note: note, hints: runtime.hints, displayName: displayName)
        let originalOptions = note?.originalOptions
            ?? catalog?.groups[group]?.members.map(\.displayName)
            ?? []
        let options = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: originalOptions,
            catalog: catalog,
            lockedOption: option,
            countryTable: RegionCountryTable.load(),
            displayName: displayName)
        return RegionLockLinkGraphModel(
            phase: runtime.phase,
            lockedGroup: group,
            lockedOption: option,
            expectedCountry: expectedCountry,
            measuredCountries: runtime.measuredCountries.sorted(),
            progress: runtime.progress,
            lastVerifiedAt: runtime.lastVerifiedAt,
            nextRecheckAt: runtime.nextRecheckAt,
            blockedReason: runtime.blockedReason,
            driftPendingConfirmation: runtime.driftPendingConfirmation,
            drifts: runtime.drifts,
            rows: rows,
            generalGroups: generalGroups,
            options: options,
            isRemoteTarget: self.isRemoteTarget,
            isProbeInFlight: self.regionLockControl.activeProbe != nil,
            zeroEvidencePrompt: AppViewModel.regionLockZeroEvidencePrompt(state: runtime))
    }

    // MARK: 复制报告（仅用户点击）

    /// 报告文本（机器名＋时间＋锁定目标＋逐节点事实＋通用组状态＋能力边界）。
    /// 检测时间取上次核验时间（本次检测的时刻）；尚无核验退回当前时间。
    /// t 缺省走语言包；测试可注入确定性文案表（xctest 宿主不解析资源 bundle）。
    func regionLockLinkGraphReportText(
        now: Date = Date(),
        t: ((String, [CVarArg]) -> String)? = nil) -> String
    {
        let model = self.regionLockLinkGraphModel(now: now)
        // 评审 M4：机器名空串／纯空白按缺省「本机」处理。
        let machineName = Host.current().localizedName.trimmedNonEmpty
            ?? self.tr("ui.regionlock.linkgraph.report.local_machine")
        let translate = t ?? { key, args in L10n.t(key, language: self.uiLanguage, args: args) }
        return RegionLockLinkGraphReportBuilder.text(
            model: model,
            machineName: machineName,
            timestamp: ValueFormatter.dateTime(model.lastVerifiedAt ?? now),
            t: translate)
    }

    /// 复制报告：仅用户点击入口调用；后台不复制、不记录明文 IP（日志只记事件本身）。
    func copyRegionLockLinkGraphReport(to pasteboard: NSPasteboard = .general) {
        let text = self.regionLockLinkGraphReportText()
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        self.appendLog(level: "info", message: self.tr("log.region_lock.linkgraph_copied"))
    }
}
