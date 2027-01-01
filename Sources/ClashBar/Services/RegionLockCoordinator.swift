import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L L2.3）：AI 出口地区锁定编排的纯状态机。
// 输入事件 → 变更 AppViewModel 上的运行态（RegionLockRuntimeState）与控制态
// （RegionLockControlState）→ 产出副作用意图（RegionLockIntent）；不执行任何 IO。
// 副作用（合成、提交、读回、清连、落账、日志）由 AppViewModel+RegionLockOrchestration
// 执行并把结果回填为 applySettled／probeSettled 事件，形成闭环；测试可用替身
// 效果驱动全部流程。状态只存 AppViewModel，本文件不持有状态。
//
// 设计口径（:283/:325-:333/:343）：持久化的是用户意愿（策略记录）；运行态四态
// （待核验、已锁定、已阻断、保护未确认）与「应用失败」来自本代运行证据。开启与
// 改锁先把意愿写入策略记录再提交受限产物；首次启用不成功明确撤销，改锁技术失败
// 恢复旧锁或保持拒绝；控制器失联或拒绝产物无法验证时为「保护未确认」而非「已阻断」。
// 每代单任务（重复触发合并）；结果写回前核对探测代次、配置稳定 ID、策略指纹与
// 提交代次（沿用 configSubmitSequence），过期作废。

// MARK: - 事件

/// 编排输入事件：外部触发源与副作用回填。
enum RegionLockEvent: Equatable, Sendable {
    /// 首次启用（意愿；确认交互属 L2.3c）。
    case enable(group: String, option: String, country: String)
    /// 改锁（确认弹窗属 L2.3c，本事件为确认后入口）。
    case changeLock(option: String, country: String)
    /// 解除锁定。
    case disable
    /// D14 第三档：手工确认偏离恢复。
    case confirmDriftRecovery
    /// 内核就绪（completeCoreBootstrap 后）。
    case coreReady
    /// 订阅／provider 更新、外部重载完成。
    case externalInputChanged
    /// 周期到期（由排程任务触发）。
    case periodicDue
    /// 唤醒补到期检查。
    case wake
    /// 远程目标切换（预览远程／切回本地）。
    case remoteTargetChanged(isRemote: Bool)
    /// 手动发起一轮核验（供 L2.3c；测试同入口）。
    case manualProbeRequested
    /// 副作用回填：受限／解除产物提交并读回完成。
    case applySettled(reason: RegionLockApplyReason, outcome: RegionLockApplyOutcome)
    /// 副作用回填：一轮探测完成。
    case probeSettled(generation: Int, result: RegionExitProbeRunResult)
}

/// 启用／改锁的目标三元组（组、选项、国家；国家大写归一化由状态机执行）。
struct RegionLockTargetRequest: Equatable, Sendable {
    let group: String
    let option: String
    let country: String
}

/// 产物应用的原因（决定 applySettled 的处置分支）。
enum RegionLockApplyReason: Equatable, Sendable {
    case enablement
    case admissionUpdate
    case driftRevocation
    case lockChange
    case lockChangeRestore
    case unlock
    case recheckRestore
}

/// 产物应用结果。
struct RegionLockApplyOutcome: Equatable, Sendable {
    enum Result: Equatable, Sendable {
        /// 提交成功（或产物与运行产物逐字相同未提交）且读回一致。
        case applied
        /// 提交失败（非失联；含合成失败）。
        case submitFailed(reason: String)
        /// 控制器失联，无法验证。
        case controllerUnreachable(reason: String)
        /// 读回与期望不一致。
        case readbackInconsistent(detail: String)
        /// 被同代的后续提交取代（0.7 身份核对拦截），按无效果处理。
        case superseded
    }

    let result: Result
    /// 本次生效的受限映射说明（解除产物为 nil）。
    let note: RegionRestrictionNote?

    init(result: Result, note: RegionRestrictionNote? = nil) {
        self.result = result
        self.note = note
    }
}

/// 探测发起原因。
enum RegionLockProbeReason: Equatable, Sendable {
    /// 首次启用后的初始核验。
    case enablement
    /// 内核就绪（启动后立即）。
    case startup
    /// provider 更新／外部重载后。
    case externalChange
    /// 周期到期。
    case periodic
    /// 唤醒补到期检查。
    case wakeDue
    /// D14 偏离重测（纠偏重试不递归触发自身）。
    case driftRecheck
    /// 手动发起。
    case manual
    /// 改锁后的新路径核验。
    case lockChange
    /// 切回本地后的核对。
    case switchBack
}

// MARK: - 意图

/// 副作用意图（由 AppViewModel+RegionLockOrchestration 执行）。
enum RegionLockIntent: Equatable, Sendable {
    case writePolicy(RegionLockPolicyRecord)
    case removePolicy
    case applyRestricted(reason: RegionLockApplyReason)
    case applyUnrestricted
    case cancelActiveProbe
    case startProbe(reason: RegionLockProbeReason)
    case recordAdmissions([RegionAdmissionEntry])
    case cleanupDriftConnections(nodeNames: [String])
    case notice(RegionLockNotice)
    case notifyUser(titleKey: String, bodyKey: String, arguments: [String])
    case scheduleCheck(at: Date)
    case cancelScheduledCheck
    case invalidateAdmissionScope
}

/// 日志意图：级别 + 本地化 key + 格式参数（不得含节点地址、IP、凭据）。
struct RegionLockNotice: Equatable, Sendable {
    let level: String
    let key: String
    let arguments: [String]

    init(level: String = "info", key: String, arguments: [String] = []) {
        self.level = level
        self.key = key
        self.arguments = arguments
    }

    /// 包成日志意图。
    var intent: RegionLockIntent { .notice(self) }
}

/// D14 偏离发现：此前合格的身份实测落到别国（按节点身份定位）。
struct RegionLockDriftFinding: Equatable, Sendable {
    let identity: String
    let nodeName: String
    let expectedCountry: String
    /// 实测国家码；探测判未知（回显失败等）时为 nil，不写成不合格。
    let measuredCountry: String?
}

// MARK: - 控制态

/// 编排控制态（非 UI 状态；存 AppViewModel）。
struct RegionLockControlState: Equatable, Sendable {
    struct ActiveProbe: Equatable, Sendable {
        let generation: Int
        let reason: RegionLockProbeReason
        let configID: String
        let policyFingerprint: String
        /// 发起时的提交代次快照（沿用 configSubmitSequence）：期间有任何提交即视为过期。
        let submitBaseline: Int
    }

    var probeGenerationSequence = 0
    var activeProbe: ActiveProbe?
    /// 改锁期间暂存的旧策略（技术提交失败恢复旧锁用）。
    var pendingRestorePolicy: RegionLockPolicyRecord?
    /// D14 第三档：重测通过也须手工确认才恢复。
    var awaitingDriftConfirmation = false
    /// 待发起的偏离重测（在产物应用完成后发起，代次快照才正确）。
    var pendingDriftRecheck = false
}

// MARK: - 世界快照

/// 事件处理所需的事实快照（由 AppViewModel 装配；纯值）。
struct RegionLockWorld: Equatable, Sendable {
    struct Evidence: Equatable, Sendable {
        /// 当前有效（未到期、指纹相符）的合格记录数。
        var qualified = 0
        /// 实测异国（不合格）记录数。
        var deviated = 0
        /// 未知记录数。
        var unknown = 0
        var hasEvidence = false
        /// 期望与实测分列的实测国家集合（有效合格 + 偏离）。
        var measuredCountries: Set<String> = []
        /// 此前合格（含已到期）的身份集合：偏离检测用。
        var previouslyQualifiedIdentities: Set<String> = []
    }

    let configID: String?
    let policy: RegionLockPolicyRecord?
    let evidence: Evidence
    let isRemoteTarget: Bool
    let isRemoteOnly: Bool
    let isCoreRunning: Bool
    /// 当前运行产物的映射说明（冷启动状态推导与改锁核对用）。
    let runningNote: RegionRestrictionNote?
    /// D16 改锁入口的原始选项目录（来自运行产物 note.originalOptions）。
    let originalOptions: [String]
    /// 各选项子树下的节点候选数（0＝空池，不可新选）。
    let optionCandidateCounts: [String: Int]
    let now: Date
    let submitSequence: Int
}

// MARK: - 状态机

/// 纯状态机：事件 → 状态变更 + 副作用意图。不执行 IO、不启动内核、不联网。
@MainActor
enum RegionLockCoordinator {
    static func step(
        event: RegionLockEvent,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch event {
        case let .enable(group, option, country):
            self.handleEnable(
                request: RegionLockTargetRequest(group: group, option: option, country: country),
                control: &control,
                runtime: &runtime,
                world: world)
        case let .changeLock(option, country):
            self.handleChangeLock(
                option: option,
                country: country,
                control: &control,
                runtime: &runtime,
                world: world)
        case .disable:
            self.handleDisable(control: &control, runtime: &runtime, world: world)
        case .confirmDriftRecovery:
            self.handleConfirmDriftRecovery(control: &control, runtime: &runtime, world: world)
        case .coreReady:
            self.handleCoreReady(control: &control, runtime: &runtime, world: world)
        case .externalInputChanged:
            self.handleExternalInputChanged(control: &control, runtime: &runtime, world: world)
        case .periodicDue:
            self.handlePeriodicDue(control: &control, runtime: &runtime, world: world)
        case .wake:
            self.handleWake(control: &control, runtime: &runtime, world: world)
        case let .remoteTargetChanged(isRemote):
            self.handleRemoteTargetChanged(
                isRemote: isRemote,
                control: &control,
                runtime: &runtime,
                world: world)
        case .manualProbeRequested:
            self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .manual)
        case let .applySettled(reason, outcome):
            self.handleApplySettled(
                reason: reason,
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case let .probeSettled(generation, result):
            self.handleProbeSettled(
                generation: generation,
                result: result,
                control: &control,
                runtime: &runtime,
                world: world)
        }
    }

    // MARK: 启用

    private static func handleEnable(
        request: RegionLockTargetRequest,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard world.configID != nil, !world.isRemoteTarget, !world.isRemoteOnly else {
            return [RegionLockNotice(level: "warning", key: "log.region_lock.enable_refused_remote").intent]
        }
        guard world.policy?.enabled != true else { return [] }
        var record = world.policy ?? RegionLockPolicyRecord.defaults()
        record.enabled = true
        record.group = request.group
        record.option = request.option
        record.country = request.country.uppercased()
        runtime = RegionLockRuntimeState(policy: record, phase: .pendingVerification)
        control.pendingRestorePolicy = nil
        // 意愿先行写入可恢复记录，再提交受限产物和校验（:283）。
        guard world.isCoreRunning else {
            return [
                .writePolicy(record),
                RegionLockNotice(key: "log.region_lock.enable_deferred_to_core_start").intent,
            ]
        }
        return [.writePolicy(record), .applyRestricted(reason: .enablement)]
    }

    // MARK: 解除

    private static func handleDisable(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty else { return [] }
        // 作废在途探测：旧回包不得重锁或覆盖新选择。
        control.probeGenerationSequence += 1
        control.activeProbe = nil
        control.pendingDriftRecheck = false
        control.awaitingDriftConfirmation = false
        var intents: [RegionLockIntent] = [.cancelActiveProbe, .cancelScheduledCheck, .removePolicy]
        if world.isRemoteTarget {
            // 预览远程：不触发本机重载（:332）；策略已删，切回本地时再重合成解除。
            control.pendingRestorePolicy = nil
            runtime = RegionLockRuntimeState(policy: policy, phase: .idle)
            intents.append(RegionLockNotice(key: "log.region_lock.disable_deferred_until_local").intent)
            return intents
        }
        guard world.isCoreRunning else {
            // 停核：持久化意愿（策略已删），下次启动生效（:331）。
            control.pendingRestorePolicy = nil
            runtime = RegionLockRuntimeState(policy: policy, phase: .idle)
            intents.append(RegionLockNotice(key: "log.region_lock.disable_deferred_to_next_start").intent)
            return intents
        }
        control.pendingRestorePolicy = policy
        intents.append(.applyUnrestricted)
        return intents
    }

    // MARK: 改锁（D16）

    private static func handleChangeLock(
        option: String,
        country: String,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil else {
            return []
        }
        guard !world.isRemoteTarget, !world.isRemoteOnly else {
            return [RegionLockNotice(level: "warning", key: "log.region_lock.enable_refused_remote").intent]
        }
        // 空池地区不可新选（已锁地区变空仍可改锁／解锁——本条只约束新选目标）；
        // 新选项须在原始目录内（D16：不能从收窄后的 all 取）。
        let rejection: RegionLockNotice? = if !world.originalOptions.contains(option) {
            RegionLockNotice(level: "warning", key: "log.region_lock.change_rejected", arguments: [option])
        } else if (world.optionCandidateCounts[option] ?? 0) == 0 {
            RegionLockNotice(level: "warning", key: "log.region_lock.change_rejected_empty_pool", arguments: [option])
        } else {
            nil
        }
        if let rejection {
            return [rejection.intent]
        }
        // 改锁前不先发切换请求；全程不对锁定组发任何改选请求。
        control.pendingRestorePolicy = policy
        control.probeGenerationSequence += 1
        control.activeProbe = nil
        control.pendingDriftRecheck = false
        control.awaitingDriftConfirmation = false
        var record = policy
        record.option = option
        record.country = country.uppercased()
        runtime.lockedOption = option
        runtime.expectedCountry = record.country
        runtime.drifts = []
        runtime.measuredCountries = []
        runtime.driftPendingConfirmation = false
        runtime.blockedReason = nil
        runtime.progress = nil
        runtime.phase = .pendingVerification
        return [
            .cancelActiveProbe,
            .cancelScheduledCheck,
            .writePolicy(record),
            .applyRestricted(reason: .lockChange),
        ]
    }

    // MARK: 偏离手工确认（D14 第三档）

    private static func handleConfirmDriftRecovery(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard control.awaitingDriftConfirmation else { return [] }
        control.awaitingDriftConfirmation = false
        runtime.driftPendingConfirmation = false
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning
        else { return [] }
        return [
            .applyRestricted(reason: .admissionUpdate),
            RegionLockNotice(key: "log.region_lock.drift_confirmed").intent,
        ]
    }

    // MARK: 内核就绪（冷启动）

    private static func handleCoreReady(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly
        else { return [] }
        runtime.syncPolicyFields(policy)
        runtime.hints = Self.hints(from: world.runningNote)
        // 冷启动状态推导：启动链已按策略带上受限／拒绝产物（:325「新核首次载入就带保护」）。
        Self.derivePhaseAfterApply(runtime: &runtime, world: world, note: world.runningNote)
        var intents: [RegionLockIntent] = []
        if policy.probeIntervalHours > 0 {
            // 启动后立即逐节点校验；每代单任务（重复触发合并）。
            intents.append(contentsOf: self.beginProbe(
                control: &control,
                runtime: &runtime,
                world: world,
                reason: .startup))
            intents.append(.scheduleCheck(at: world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)))
        } else if world.evidence.hasEvidence, world.evidence.qualified == 0 {
            // 仅手动：失效仍撤销旧准入并提示重测，不静默发请求（D13 调度优先级）。
            intents.append(.invalidateAdmissionScope)
            intents.append(.applyRestricted(reason: .admissionUpdate))
            intents.append(contentsOf: Self.recheckPromptIntents())
        }
        return intents
    }

    // MARK: 外部输入变化（provider 更新／外部重载）

    private static func handleExternalInputChanged(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning
        else { return [] }
        if policy.probeIntervalHours > 0 {
            // 更新及重载后逐节点校验（:327）；自动检测开启时不再沿用陈旧合格结论（L2.2.6），
            // 探测结果逐身份覆盖，旧身份记录自然失配。
            return self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .externalChange)
        }
        // 显式 0＝仅手动：更新或失效仍撤销旧准入并提示重测，不静默发请求。
        return [.invalidateAdmissionScope, .applyRestricted(reason: .admissionUpdate)]
            + Self.recheckPromptIntents()
    }

    // MARK: 周期与唤醒

    private static func handlePeriodicDue(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning, policy.probeIntervalHours > 0,
              isDue(runtime: runtime, world: world) else { return [] }
        return self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .periodic)
    }

    private static func handleWake(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning
        else { return [] }
        if policy.probeIntervalHours > 0 {
            // 唤醒补到期检查。
            guard Self.isDue(runtime: runtime, world: world) else { return [] }
            return self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .wakeDue)
        }
        // 仅手动模式：唤醒只补「失效撤销 + 提示」，不发请求。
        guard world.evidence.hasEvidence, world.evidence.qualified == 0 else { return [] }
        return [.invalidateAdmissionScope, .applyRestricted(reason: .admissionUpdate)]
            + Self.recheckPromptIntents()
    }

    private static func isDue(runtime: RegionLockRuntimeState, world: RegionLockWorld) -> Bool {
        guard let next = runtime.nextRecheckAt else { return runtime.lastVerifiedAt == nil }
        return next <= world.now
    }

    // MARK: 远程

    private static func handleRemoteTargetChanged(
        isRemote: Bool,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        if isRemote {
            // 预览远程：取消本机探测任务、不触发重载；本机内核维持受限产物与到期保护（:332）。
            control.probeGenerationSequence += 1
            control.activeProbe = nil
            control.pendingDriftRecheck = false
            return [.cancelActiveProbe, .cancelScheduledCheck]
        }
        guard world.configID != nil, world.isCoreRunning else { return [] }
        // 切回本地：先读实况再核对（读回，必要时重合成）。
        if let policy = world.policy, policy.enabled, !policy.group.isEmpty {
            var intents: [RegionLockIntent] = [.applyRestricted(reason: .recheckRestore)]
            if policy.probeIntervalHours > 0 {
                intents
                    .append(.scheduleCheck(at: world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)))
            }
            return intents
        }
        // 策略已删但运行产物仍受限（远程期间解除）：切回时补解除。
        if world.runningNote != nil {
            return [.applyUnrestricted]
        }
        return []
    }

    // MARK: 产物应用回填

    private static func handleApplySettled(
        reason: RegionLockApplyReason,
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard outcome.result != .superseded else {
            return [RegionLockNotice(level: "info", key: "log.region_lock.apply_superseded").intent]
        }
        switch reason {
        case .enablement:
            return self.handleEnablementApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .admissionUpdate, .driftRevocation, .recheckRestore, .lockChangeRestore:
            return self.handleAdmissionApplySettled(
                reason: reason,
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .lockChange:
            return self.handleLockChangeApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .unlock:
            return self.handleUnlockApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        }
    }

    private static func handleEnablementApplySettled(
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            runtime.hints = self.hints(from: outcome.note)
            self.derivePhaseAfterApply(runtime: &runtime, world: world, note: outcome.note)
            // 随后启动探测（首次启用必核验，与周期设置无关，:325「再探测」）。
            var intents = self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .enablement)
            if let policy = world.policy, policy.enabled, policy.probeIntervalHours > 0 {
                intents
                    .append(.scheduleCheck(at: world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)))
            }
            return intents
        case .submitFailed, .readbackInconsistent:
            // 首次启用不成功明确撤销（:283）；不显示已锁定。
            runtime.phase = .applyFailed
            runtime.blockedReason = nil
            return [
                .removePolicy,
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.enable_failed",
                    arguments: [self.reasonText(outcome.result)]).intent,
            ]
        case .controllerUnreachable:
            runtime.phase = .protectionUnconfirmed
            return [self.protectionUnconfirmedNotice(outcome.result)]
        case .superseded:
            return []
        }
    }

    /// 准入更新／偏离撤销／恢复核对类应用回填：读回一致才 locked／blocked（:326）；
    /// 读回不一致或控制器失联 → 保护未确认（:343，持续告警、可重试）。
    private static func handleAdmissionApplySettled(
        reason: RegionLockApplyReason,
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            runtime.hints = self.hints(from: outcome.note)
            self.derivePhaseAfterApply(runtime: &runtime, world: world, note: outcome.note)
            var intents: [RegionLockIntent] = []
            if control.pendingDriftRecheck {
                // D14：提示＋重测（默认）／提示＋重测并保持阻断至确认。重测在产物应用
                // 完成后发起，提交代次快照才正确（纠偏重试不递归触发自身）。
                control.pendingDriftRecheck = false
                if let policy = world.policy, policy.enabled, policy.driftAction == .notifyRecheckAndBlock {
                    control.awaitingDriftConfirmation = true
                }
                intents.append(contentsOf: self.beginProbe(
                    control: &control,
                    runtime: &runtime,
                    world: world,
                    reason: .driftRecheck))
            }
            if reason == .recheckRestore, let policy = world.policy, policy.enabled, policy.probeIntervalHours > 0 {
                intents.append(contentsOf: self.beginProbe(
                    control: &control,
                    runtime: &runtime,
                    world: world,
                    reason: .switchBack))
            }
            return intents
        case .readbackInconsistent, .controllerUnreachable:
            runtime.phase = .protectionUnconfirmed
            return [self.protectionUnconfirmedNotice(outcome.result)]
        case .submitFailed:
            // 新策略无法应用时不切换（:343）：旧产物是否仍安全无法证明，按保护未确认
            // 处理并持续告警，不假报已拦截。
            runtime.phase = .protectionUnconfirmed
            return [self.protectionUnconfirmedNotice(outcome.result)]
        case .superseded:
            return []
        }
    }

    private static func handleLockChangeApplySettled(
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            runtime.hints = self.hints(from: outcome.note)
            self.derivePhaseAfterApply(runtime: &runtime, world: world, note: outcome.note)
            // 再核验新路径（探测→落账→重合成→提交→读回）。
            var intents = self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .lockChange)
            if let policy = world.policy, policy.enabled, policy.probeIntervalHours > 0 {
                intents
                    .append(.scheduleCheck(at: world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)))
            }
            return intents
        case .submitFailed, .readbackInconsistent:
            // 技术提交失败：恢复仍有效的旧锁（恢复旧策略并重合成提交）。
            guard let old = control.pendingRestorePolicy else {
                runtime.phase = .protectionUnconfirmed
                return [self.protectionUnconfirmedNotice(outcome.result)]
            }
            control.pendingRestorePolicy = nil
            runtime.lockedOption = old.option
            runtime.expectedCountry = old.country
            runtime.phase = .pendingVerification
            return [
                .writePolicy(old),
                .applyRestricted(reason: .lockChangeRestore),
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.change_failed_restored",
                    arguments: [Self.reasonText(outcome.result)]).intent,
            ]
        case .controllerUnreachable:
            // 失联：保留新意愿（改锁失败保留原意愿，:283），状态如实为保护未确认。
            runtime.phase = .protectionUnconfirmed
            return [self.protectionUnconfirmedNotice(outcome.result)]
        case .superseded:
            return []
        }
    }

    private static func handleUnlockApplySettled(
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            control.pendingRestorePolicy = nil
            runtime.phase = .idle
            runtime.resetScopedFields()
            return [
                .cancelScheduledCheck,
                RegionLockNotice(key: "log.region_lock.disabled").intent,
            ]
        case .submitFailed, .readbackInconsistent, .controllerUnreachable:
            // 失败时保留原状态（:331）：恢复策略意愿、相位原样不动（运行产物仍是
            // 受限版），如实提示。
            var intents: [RegionLockIntent] = []
            if let old = control.pendingRestorePolicy {
                control.pendingRestorePolicy = nil
                intents.append(.writePolicy(old))
            }
            intents.append(
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.disable_failed",
                    arguments: [Self.reasonText(outcome.result)]).intent)
            return intents
        case .superseded:
            return []
        }
    }

    // MARK: 探测回填

    private static func handleProbeSettled(
        generation: Int,
        result: RegionExitProbeRunResult,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let active = control.activeProbe, active.generation == generation,
              let policy = world.policy, policy.enabled, !policy.group.isEmpty,
              let configID = world.configID,
              configID == active.configID,
              policy.judgmentFingerprint == active.policyFingerprint,
              world.submitSequence == active.submitBaseline
        else {
            // 结果过期作废（代次／配置稳定 ID／策略指纹／提交代次任一不符，:327）。
            // 同代探测已结束：清掉在途登记，不得永久阻塞后续「每代单任务」。
            if control.activeProbe?.generation == generation {
                control.activeProbe = nil
            }
            return [RegionLockNotice(level: "info", key: "log.region_lock.probe_result_discarded").intent]
        }
        control.activeProbe = nil
        runtime.progress = nil
        runtime.lastVerifiedAt = world.now
        let isRecheck = active.reason == .driftRecheck

        // 逐节点落账（同一套判据；country 取实测国家码大写；未知不写不合格）。
        let ipv4Only = !policy.probeIPv6
        var entries: [RegionAdmissionEntry] = []
        var driftFindings: [RegionLockDriftFinding] = []
        for outcome in result.outcomes {
            entries.append(RegionAdmissionEntry(
                identity: outcome.identity,
                country: Self.measuredCountry(of: outcome),
                status: outcome.status,
                ipv4Only: ipv4Only,
                sampledAt: outcome.sampledAt,
                validUntil: RegionAdmissionStore.effectiveValidUntil(
                    sampledAt: outcome.sampledAt,
                    recheckIntervalHours: policy.probeIntervalHours),
                portHint: outcome.port,
                policyFingerprint: policy.judgmentFingerprint))
            if outcome.status == .unqualified,
               world.evidence.previouslyQualifiedIdentities.contains(outcome.identity)
            {
                driftFindings.append(RegionLockDriftFinding(
                    identity: outcome.identity,
                    nodeName: outcome.nodeName,
                    expectedCountry: policy.country,
                    measuredCountry: Self.measuredCountry(of: outcome)))
            }
        }
        var intents: [RegionLockIntent] = [.recordAdmissions(entries)]

        if control.awaitingDriftConfirmation {
            // 提示＋重测并保持阻断至确认：重测通过也须手工确认（D14 第三档）；
            // 证据落账但不重建产物，保持拒绝路径。
            runtime.driftPendingConfirmation = true
            if !driftFindings.isEmpty {
                runtime.appendDrifts(driftFindings, now: world.now)
                intents.append(contentsOf: Self.driftNoticeIntents(driftFindings))
            }
            return intents
        }

        let applyReason: RegionLockApplyReason = driftFindings.isEmpty ? .admissionUpdate : .driftRevocation
        intents.append(.applyRestricted(reason: applyReason))

        if !driftFindings.isEmpty {
            runtime.appendDrifts(driftFindings, now: world.now)
            // 立即撤销准入（记录 unqualified）→ 清经该节点的连接（按 chains 精确）→
            // 重合成提交（applyRestricted 意图）。
            intents.append(.cleanupDriftConnections(nodeNames: driftFindings.map(\.nodeName)))
            intents.append(contentsOf: Self.driftNoticeIntents(driftFindings))
            // D14 三档处置：重测（纠偏重试不递归触发自身——重测轮的落点不再排重测）。
            if !isRecheck {
                switch policy.driftAction {
                case .notifyOnly:
                    break
                case .notifyAndRecheck, .notifyRecheckAndBlock:
                    control.pendingDriftRecheck = true
                }
            }
        }

        if policy.probeIntervalHours > 0 {
            runtime.nextRecheckAt = world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)
            intents.append(.scheduleCheck(at: runtime.nextRecheckAt!))
        } else {
            runtime.nextRecheckAt = nil
        }
        return intents
    }

    // MARK: 探测发起（每代单任务）

    private static func beginProbe(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld,
        reason: RegionLockProbeReason) -> [RegionLockIntent]
    {
        guard let configID = world.configID,
              let policy = world.policy, policy.enabled, !policy.group.isEmpty,
              !world.isRemoteTarget, !world.isRemoteOnly,
              control.activeProbe == nil
        else { return [] }
        control.probeGenerationSequence += 1
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: control.probeGenerationSequence,
            reason: reason,
            configID: configID,
            policyFingerprint: policy.judgmentFingerprint,
            submitBaseline: world.submitSequence)
        if !(control.awaitingDriftConfirmation && reason == .driftRecheck) {
            runtime.phase = .pendingVerification
        }
        runtime.progress = nil
        return [.startProbe(reason: reason)]
    }

    // MARK: 派生

    /// 应用回填后的相位推导（:325/:326）：仅有效成员且路径通过才 locked；
    /// 无合格成员 blocked 并区分未知／偏离／不可用；选项失效→拒绝产物。
    private static func derivePhaseAfterApply(
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld,
        note: RegionRestrictionNote?)
    {
        runtime.measuredCountries.formUnion(world.evidence.measuredCountries)
        if let note, note.rejected {
            runtime.phase = .blocked
            runtime.blockedReason = self.classifyBlocked(world: world, note: note)
            return
        }
        if world.evidence.qualified > 0 {
            runtime.phase = .locked
            runtime.blockedReason = nil
            return
        }
        runtime.phase = .blocked
        runtime.blockedReason = .unverified
    }

    private static func classifyBlocked(
        world: RegionLockWorld,
        note: RegionRestrictionNote) -> RegionLockBlockedReason
    {
        if world.evidence.qualified > 0 {
            // 有合格成员却仍拒绝：锁定组不可判定或选项失效（builder 拒绝原因）。
            return .optionInvalid
        }
        if world.evidence.deviated > 0 { return .deviated }
        if world.evidence.unknown > 0 { return .unknown }
        if world.evidence.hasEvidence { return .unavailable }
        return .unverified
    }

    private static func hints(from note: RegionRestrictionNote?) -> [RegionLockHint] {
        guard let note else { return [] }
        var hints: [RegionLockHint] = []
        for status in note.generalGroups {
            if status.excluded {
                hints.append(RegionLockHint(kind: .generalGroupExcluded, group: status.group, detail: nil))
            } else if status.narrowed {
                hints.append(RegionLockHint(
                    kind: .generalGroupNarrowed,
                    group: status.group,
                    detail: status.narrowedBranchName))
            } else if status.blocked {
                hints.append(RegionLockHint(kind: .generalGroupBlocked, group: status.group, detail: nil))
            } else if status.sameCountryPathAvailable == false {
                hints.append(RegionLockHint(
                    kind: .generalGroupNotSameCountry,
                    group: status.group,
                    detail: status.manualTarget))
            }
        }
        for conflict in note.conflicts {
            let kind: RegionLockHint.Kind = conflict.reason == "targetRemovedByRestriction"
                ? .manualTargetUnavailable
                : .manualConflict
            hints.append(RegionLockHint(kind: kind, group: conflict.group, detail: conflict.manualTarget))
        }
        return hints
    }

    private static func measuredCountry(of outcome: RegionNodeProbeOutcome) -> String? {
        for evidence in [outcome.ipv4Evidence, outcome.ipv6Evidence] {
            guard let evidence else { continue }
            switch evidence.state {
            case let .sameCountry(country):
                return country.uppercased()
            case let .differentCountry(country):
                return country.uppercased()
            case .unknown:
                continue
            }
        }
        return nil
    }

    private static func reasonText(_ result: RegionLockApplyOutcome.Result) -> String {
        switch result {
        case .applied:
            ""
        case let .submitFailed(reason), let .controllerUnreachable(reason), let .readbackInconsistent(reason):
            reason
        case .superseded:
            ""
        }
    }

    private static func protectionUnconfirmedNotice(_ result: RegionLockApplyOutcome.Result) -> RegionLockIntent {
        RegionLockNotice(
            level: "warning",
            key: "log.region_lock.protection_unconfirmed",
            arguments: [self.reasonText(result)]).intent
    }

    private static func driftNoticeIntents(_ findings: [RegionLockDriftFinding]) -> [RegionLockIntent] {
        let measured = Array(findings.compactMap(\.measuredCountry).prefix(4)).sorted()
        let measuredText = measured.isEmpty ? "?" : measured.joined(separator: ",")
        return [
            RegionLockNotice(
                level: "warning",
                key: "log.region_lock.drift_detected",
                arguments: [findings.first?.expectedCountry ?? "", measuredText]).intent,
            .notifyUser(
                titleKey: "app.region_lock.drift_notice_title",
                bodyKey: "app.region_lock.drift_notice_body",
                arguments: [findings.first?.expectedCountry ?? "", measuredText]),
        ]
    }

    private static func recheckPromptIntents() -> [RegionLockIntent] {
        [
            RegionLockNotice(level: "warning", key: "log.region_lock.recheck_prompt").intent,
            .notifyUser(
                titleKey: "app.region_lock.recheck_notice_title",
                bodyKey: "app.region_lock.recheck_notice_body",
                arguments: []),
        ]
    }
}
