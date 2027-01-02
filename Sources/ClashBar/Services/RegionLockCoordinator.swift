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
    /// v1.5 件L L2.3c1：关闭严格模式——解除锁定并转仅提醒（记录与策略删除同一次原子提交）。
    case disableToNotifyOnly
    /// v1.5 件L L2.3c1：实测频率变更——取消已排定周期任务并按新频率重排（0＝不排程）。
    case probeIntervalChanged(hours: Int)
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
    /// 手动发起一轮核验（供 L2.3c；测试同入口）。identities 非 nil＝单节点重测，
    /// 过滤身份随事件绑定到本轮探测（评审 I1：不用共享存储过滤器，杜绝被偏离重测等
    /// 非手动轮误消费）；nil＝整组。
    case manualProbeRequested(identities: Set<String>?)
    /// 设置变化（v1.5 件L L2.3c1：产物字段变化，意愿经本事件落盘后重合成提交读回）。
    case settingsChanged(record: RegionLockPolicyRecord)
    /// 副作用回填：受限／解除产物提交并读回完成。
    case applySettled(reason: RegionLockApplyReason, outcome: RegionLockApplyOutcome)
    /// 副作用回填：一轮探测完成。
    case probeSettled(generation: Int, result: RegionExitProbeRunResult)
    /// 副作用回填：意愿落盘失败（执行层拒绝推进后续意图）。
    case policyWriteFailed
    /// v1.5 件L L2.3d：主核纠偏取证结论回填（触发源与执行见 AppViewModel+RegionLockEvidence；
    /// :341 每轮准入后、件E 手动检测、守护恢复及重载后）。
    case evidenceSettled(RegionLockEvidenceOutcome)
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
    /// 收窄方向技术失败后的最小拒绝产物提交（仅锁定组 REJECT，:343）。
    case rejectProduct
}

/// 产物应用结果。
struct RegionLockApplyOutcome: Equatable, Sendable {
    enum Result: Equatable, Sendable {
        /// 提交成功（或产物与运行产物逐字相同未提交）且读回一致。
        case applied
        /// 提交失败（非失联）。
        case submitFailed(reason: String)
        /// 合成失败（受限产物未生成／不可读）：无法证明旧产物仍安全。
        case productUnavailable(reason: String)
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
    /// r19 D35：零证据退避重试到期（经 .periodicDue 分流发起，不清零阶梯）。
    case zeroEvidenceRetry
}

// MARK: - 意图

/// 副作用意图（由 AppViewModel+RegionLockOrchestration 执行）。
enum RegionLockIntent: Equatable, Sendable {
    case writePolicy(RegionLockPolicyRecord)
    /// 删除策略意愿；notifyOnly 非 nil 时同一次原子提交写入仅提醒记录，nil 清除既有记录。
    case removePolicy(notifyOnly: RegionLockNotifyOnlyRecord?)
    /// v1.5 件L L2.3c1：单独写入／清除仅提醒记录（解除应用失败恢复旧锁时撤下记录）。
    case setNotifyOnly(RegionLockNotifyOnlyRecord?)
    case applyRestricted(reason: RegionLockApplyReason)
    case applyUnrestricted
    /// 收窄方向技术失败后的最小拒绝产物提交（先对受保护路径提交并验证拒绝产物）。
    case applyRejectProduct
    case cancelActiveProbe
    case startProbe(reason: RegionLockProbeReason)
    case recordAdmissions([RegionAdmissionEntry])
    case cleanupDriftConnections(nodeNames: [String])
    case notice(RegionLockNotice)
    case notifyUser(titleKey: String, bodyKey: String, arguments: [String])
    /// 清除「保护未确认」已发通知（状态恢复后撤下告警）。
    case retractProtectionNotice
    /// 协同修正（重要2 持久化）：写「解除后待回放」标记（停核／远程解除的意愿持久化
    /// 路径；运行中解除与切回本地补解除在编排侧读回通过后直接写入同一标记）。
    case markPostUnlockReplay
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
        /// 单节点重测的过滤身份（评审 I1：随本轮登记绑定；nil＝整组）。组级核验时间
        /// 只在整组轮刷新（评审 M1）；非手动轮恒 nil，不会被单节点过滤收窄。
        let identities: Set<String>?
    }

    var probeGenerationSequence = 0
    var activeProbe: ActiveProbe?
    /// 改锁期间暂存的旧策略（技术提交失败恢复旧锁用）。
    var pendingRestorePolicy: RegionLockPolicyRecord?
    /// D14 第三档：重测通过也须手工确认才恢复。
    var awaitingDriftConfirmation = false
    /// 待发起的偏离重测（在产物应用完成后发起，代次快照才正确）。
    var pendingDriftRecheck = false
    /// v1.5 件L L2.3c1：设置变化改变判定指纹后，待产物应用完成发起一轮重新核验。
    var pendingSettingsRecheck = false
    /// v1.5 件L L2.3c1：本次解除是「转仅提醒」——解除应用失败恢复旧锁时一并撤下记录。
    var unlockRestoreClearsNotifyOnly = false
}

// MARK: - 世界快照

/// 事件处理所需的事实快照（由 AppViewModel 装配；纯值）。
struct RegionLockWorld: Equatable, Sendable {
    struct Evidence: Equatable, Sendable {
        /// 当前有效（未到期、指纹相符）的合格记录数。
        var qualified = 0
        /// 不合格的记录数（首启即异国＝不可用；「此前合格落别国」的偏离由
        /// runtime.drifts 承载——落账后的世界快照已无法区分此前是否合格）。
        var unavailable = 0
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
    /// 各选项子树下的节点候选数（0＝空池，不可新选；nil＝目录不可判定，与空池分列）。
    let optionCandidateCounts: [String: Int?]
    /// v1.5 件L L2.3c1 评审 M2：启用空池复核事实（未启用时按 select 组装配；
    /// 组 → 选项 → 候选数；仅 enable 事件装配，避免常规事件的全组遍历开销）。
    var enableOptionCandidateCounts: [String: [String: Int?]] = [:]
    let now: Date
    let submitSequence: Int
}

extension Dictionary where Value == Int? {
    /// 展平取值：键缺失与值为 nil 均归 nil（目录不可判定，与空池 0 分列）。
    func flattenedValue(_ key: Key) -> Int? {
        guard let value = self[key] else { return nil }
        return value
    }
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
        let phaseBefore = runtime.phase
        var intents = switch event {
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
        case .disableToNotifyOnly:
            self.handleDisableToNotifyOnly(control: &control, runtime: &runtime, world: world)
        case let .probeIntervalChanged(hours):
            self.handleProbeIntervalChanged(
                hours: hours, control: &control, runtime: &runtime, world: world)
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
        case let .manualProbeRequested(identities):
            self.beginProbe(
                control: &control, runtime: &runtime, world: world, reason: .manual, identities: identities)
        case let .settingsChanged(record):
            self.handleSettingsChanged(
                record: record,
                control: &control,
                runtime: &runtime,
                world: world)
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
        case .policyWriteFailed:
            self.handlePolicyWriteFailed(control: &control, runtime: &runtime, world: world)
        case let .evidenceSettled(outcome):
            self.handleEvidenceSettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        }
        // 重要2：统一出口对比「进入前／离开后相位」——凡离开「保护未确认」即撤下
        // 持续告警通知（改锁成功、手动重试、内核重启核对、解除、落盘失败恢复等
        // 全部离开路径都在此覆盖，替代散落在 applySettled 局部的判定）。
        if phaseBefore == .protectionUnconfirmed, runtime.phase != .protectionUnconfirmed {
            intents.append(.retractProtectionNotice)
        }
        return intents
    }

    /// 作废在途探测（B41 同族根因收口）：代次 +1、清在途登记、清进度。凡作废在途
    /// 探测的路径（解除／切远程／settle 作废／设置指纹变更／改锁）统一走此函数，
    /// 保证不变量「progress 非空当且仅当有在途探测或刚登记的新轮」——忙循环交错
    /// （作废事件先消化、settle 后消化走作废分支）不再残留「核验中 6/6」。
    fileprivate static func invalidateActiveProbe(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState)
    {
        control.probeGenerationSequence += 1
        control.activeProbe = nil
        runtime.progress = nil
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
        // v1.5 件L L2.3c1 评审 I2：新启用不继承上一轮遗留的待重测标记。
        control.pendingSettingsRecheck = false
        // v1.5 件L L2.3c1 评审 M2：与改锁同款空池复核——选项须在锁定组原始目录内
        // 且子树有候选；候选数 nil（目录不可判定，含提供者内容不可得）按不可判定
        // 拒绝，不静默启用即断流，也不冒充空池。
        let enableCounts = world.enableOptionCandidateCounts[request.group] ?? [:]
        guard let count = enableCounts.flattenedValue(request.option) else {
            return [RegionLockNotice(
                level: "warning",
                key: "log.region_lock.enable_rejected_undeterminable",
                arguments: [request.option]).intent]
        }
        guard count > 0 else {
            return [RegionLockNotice(
                level: "warning",
                key: "log.region_lock.enable_rejected_empty_pool",
                arguments: [request.option]).intent]
        }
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
        world: RegionLockWorld,
        notifyOnly: RegionLockNotifyOnlyRecord? = nil) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty else { return [] }
        // 作废在途探测：旧回包不得重锁或覆盖新选择（连带清进度，B41）。
        self.invalidateActiveProbe(control: &control, runtime: &runtime)
        control.pendingDriftRecheck = false
        control.awaitingDriftConfirmation = false
        // v1.5 件L L2.3c1 评审 I2：解除即作废设置待重测（重开后不得消费陈旧标记）。
        control.pendingSettingsRecheck = false
        var intents: [RegionLockIntent] = [
            .cancelActiveProbe,
            .cancelScheduledCheck,
            .removePolicy(notifyOnly: notifyOnly),
        ]
        if world.isRemoteTarget {
            // 预览远程：不触发本机重载（:332）；策略已删，切回本地时再重合成解除。
            // idle 不残留作用域字段（组／选项／国家／证据全部清空）。
            // 协同修正（重要2 持久化）：解除意愿已成立即写「解除后待回放」标记——若
            // 未及切回本地即重启，下次启动按原名回放锁期手选（:331「保留原手选」）。
            control.pendingRestorePolicy = nil
            control.unlockRestoreClearsNotifyOnly = false
            runtime.phase = .idle
            runtime.resetScopedFields()
            intents.append(.markPostUnlockReplay)
            intents.append(RegionLockNotice(key: "log.region_lock.disable_deferred_until_local").intent)
            return intents
        }
        guard world.isCoreRunning else {
            // 停核：持久化意愿（策略已删），下次启动生效（:331）；idle 不残留作用域字段。
            // 协同修正（重要2 持久化）：停核解除同样写「解除后待回放」标记——下次启动
            // 的首份快照按原名回放锁期手选（:331「保留原手选」）。
            control.pendingRestorePolicy = nil
            control.unlockRestoreClearsNotifyOnly = false
            runtime.phase = .idle
            runtime.resetScopedFields()
            intents.append(.markPostUnlockReplay)
            intents.append(RegionLockNotice(key: "log.region_lock.disable_deferred_to_next_start").intent)
            return intents
        }
        control.pendingRestorePolicy = policy
        // v1.5 件L L2.3c1：转仅提醒的解除应用失败恢复旧锁时，一并撤下已写入的记录。
        control.unlockRestoreClearsNotifyOnly = notifyOnly != nil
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
        // 空池地区不可新选（只约束改选其他地区）；同选项仅改期望国家豁免空池检查
        // （:330 已锁地区变空仍可改锁——无合格成员时由准入账本保持阻断，不静默拒绝）。
        // 新选项须在原始目录内（D16：不能从收窄后的 all 取）；候选数 nil＝目录不可
        // 判定（含提供者内容不可得），与空池分列拒绝原因。
        let rejection: RegionLockNotice? = if !world.originalOptions.contains(option) {
            RegionLockNotice(level: "warning", key: "log.region_lock.change_rejected", arguments: [option])
        } else if option != policy.option, let count = world.optionCandidateCounts.flattenedValue(option), count == 0 {
            RegionLockNotice(level: "warning", key: "log.region_lock.change_rejected_empty_pool", arguments: [option])
        } else if option != policy.option, world.optionCandidateCounts.flattenedValue(option) == nil {
            RegionLockNotice(
                level: "warning",
                key: "log.region_lock.change_rejected_undeterminable",
                arguments: [option])
        } else {
            nil
        }
        if let rejection {
            return [rejection.intent]
        }
        var record = policy
        record.option = option
        record.country = country.uppercased()
        runtime.lockedOption = option
        runtime.expectedCountry = record.country
        runtime.drifts = []
        runtime.measuredCountries = []
        runtime.driftPendingConfirmation = false
        runtime.blockedReason = nil
        runtime.lastVerifiedAt = nil
        runtime.nextRecheckAt = nil
        runtime.phase = .pendingVerification
        // r19 D35：改锁即撤下零证据提示并结束阶梯（lockChange 轮开始时也清零）。
        self.clearZeroEvidenceLadder(runtime: &runtime)
        // 作废在途探测（停核／运行两路都要：旧回包不得覆盖新目标；连带清进度，B41）。
        self.invalidateActiveProbe(control: &control, runtime: &runtime)
        control.pendingDriftRecheck = false
        control.awaitingDriftConfirmation = false
        // 停核：只写新意愿，不提交（与启用同口径）；下次启动 launch 链按新意愿带上
        // 受限／拒绝产物，coreReady 再核验。
        guard world.isCoreRunning else {
            return [
                .cancelActiveProbe,
                .cancelScheduledCheck,
                .writePolicy(record),
                RegionLockNotice(key: "log.region_lock.change_deferred_to_core_start").intent,
            ]
        }
        // 改锁前不先发切换请求；全程不对锁定组发任何改选请求。
        control.pendingRestorePolicy = policy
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

    // MARK: 远程

    private static func handleRemoteTargetChanged(
        isRemote: Bool,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        if isRemote {
            // 预览远程：取消本机探测任务、不触发重载；本机内核维持受限产物与到期保护（:332）。
            self.invalidateActiveProbe(control: &control, runtime: &runtime)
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
            // v1.5 件L L2.3c1 评审 I2/M3：被同代后续提交取代——待重测与改锁恢复暂存
            // 一并作废（陈旧标记不得在后续轮引发未经用户请求的全量探测；恢复旧锁
            // 不得回滚取代它的新操作）。重核由取代方承接（外部重载／订阅更新触发的
            // externalInputChanged 会按最新输入发起核验；仅手动模式〔探测频率为 0〕
            // 则由取代方撤销准入并提示重测，不发探测）。
            control.pendingSettingsRecheck = false
            control.pendingRestorePolicy = nil
            control.unlockRestoreClearsNotifyOnly = false
            return [RegionLockNotice(level: "info", key: "log.region_lock.apply_superseded").intent]
        }
        return switch reason {
        case .enablement:
            self.handleEnablementApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .admissionUpdate, .driftRevocation, .recheckRestore, .lockChangeRestore:
            self.handleAdmissionApplySettled(
                reason: reason,
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .lockChange:
            self.handleLockChangeApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .unlock:
            self.handleUnlockApplySettled(
                outcome: outcome,
                control: &control,
                runtime: &runtime,
                world: world)
        case .rejectProduct:
            self.handleRejectProductApplySettled(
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
        case .submitFailed, .readbackInconsistent, .productUnavailable:
            // 首次启用不成功明确撤销（:283）；不显示已锁定。
            runtime.phase = .applyFailed
            runtime.blockedReason = nil
            return [
                .removePolicy(notifyOnly: nil),
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.enable_failed",
                    arguments: [self.reasonText(outcome.result)]).intent,
            ]
        case .controllerUnreachable:
            runtime.phase = .protectionUnconfirmed
            return self.protectionUnconfirmedIntents(outcome.result)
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
        // v1.5 件L L2.3c1：设置指纹变化的待重测只消费一次——应用成功才发起，
        // 失败分支不遗留（用户可手动重新检测）。
        let settingsRecheck = control.pendingSettingsRecheck
        control.pendingSettingsRecheck = false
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
            // v1.5 件L L2.3c1：判定指纹已变（IPv6 校验／期望国家），旧结论作废，
            // 应用完成后重新核验（重测在产物应用完成后发起，代次快照才正确）。
            intents.append(contentsOf: self.settingsRecheckProbeIntents(
                settingsRecheck, control: &control, runtime: &runtime, world: world))
            return intents
        case .readbackInconsistent, .controllerUnreachable:
            runtime.phase = .protectionUnconfirmed
            return self.protectionUnconfirmedIntents(outcome.result)
        case .submitFailed:
            if reason == .admissionUpdate {
                // I1 扩充方向（本轮无撤销，成员只增或不变）：旧产物仍安全，不切换，
                // 仅告警（新策略无法应用时不切换，:343）；相位按当前证据恢复推导
                // （探测期是待核验，落定后回到锁定／阻断的实际态）。
                self.derivePhaseAfterApply(runtime: &runtime, world: world, note: world.runningNote)
                return [RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.expand_apply_failed",
                    arguments: [self.reasonText(outcome.result)]).intent]
            }
            // I1 收窄方向（driftRevocation／lockChangeRestore）：旧产物不再安全——先对
            // 受保护路径提交并验证「仅锁定组 REJECT」的最小拒绝产物（:343）；拒绝产物
            // 也无法提交／验证时才保护未确认（该提交的回填走 rejectProduct 分支）。
            return [.applyRejectProduct]
        case .productUnavailable:
            // 合成失败（产物未生成／不可读）：无法证明旧产物仍安全，同收窄方向先提交
            // 拒绝产物兜底。
            return [.applyRejectProduct]
        case .superseded:
            return []
        }
    }

    /// 最小拒绝产物提交的回填：拒绝产物已提交并读回验证 → 受保护路径显式阻断；
    /// 无法提交／验证 → 保护未确认（持续告警，:343）。
    private static func handleRejectProductApplySettled(
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            runtime.hints = self.hints(from: outcome.note)
            runtime.phase = .blocked
            runtime.blockedReason = self.classifyBlocked(
                world: world,
                note: outcome.note ?? RegionRestrictionNote(
                    lockedGroup: "",
                    lockedOption: "",
                    lockedCountry: "",
                    rejected: true,
                    rejectReason: nil,
                    originalOptions: [],
                    replacements: [],
                    generalGroups: [],
                    conflicts: [],
                    sniffer: .init(
                        performed: false,
                        skippedReason: nil,
                        removedReferences: [],
                        unresolvableRemaining: []),
                    readback: [],
                    inlineProviderName: "",
                    storeSelectedDisabled: true,
                    nameMapping: [:]),
                hasDriftHistory: !runtime.drifts.isEmpty)
            var intents: [RegionLockIntent] = [
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.reject_product_applied",
                    arguments: [world.policy?.group ?? ""]).intent,
            ]
            if control.pendingDriftRecheck {
                // 次要2：兜底成功不吞 D14 重测——仍按偏离档位排重测（仅提示档除外），
                // 口径与 handleAdmissionApplySettled 的重测一致（纠偏重试不递归触发自身）。
                control.pendingDriftRecheck = false
                if let policy = world.policy, policy.enabled, policy.driftAction != .notifyOnly {
                    if policy.driftAction == .notifyRecheckAndBlock {
                        control.awaitingDriftConfirmation = true
                    }
                    intents.append(contentsOf: self.beginProbe(
                        control: &control,
                        runtime: &runtime,
                        world: world,
                        reason: .driftRecheck))
                }
            }
            return intents
        case .submitFailed, .readbackInconsistent, .controllerUnreachable, .productUnavailable:
            runtime.phase = .protectionUnconfirmed
            return self.protectionUnconfirmedIntents(outcome.result)
        case .superseded:
            return []
        }
    }

    /// 意愿落盘失败（M4）：拒绝推进，运行态回到策略实际状态并告警。
    private static func handlePolicyWriteFailed(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        // v1.5 件L L2.3c1：设置变化未落盘即未生效，待重测一并作废。
        control.pendingSettingsRecheck = false
        control.unlockRestoreClearsNotifyOnly = false
        if let policy = world.policy, policy.enabled, !policy.group.isEmpty {
            runtime.syncPolicyFields(policy)
            runtime.hints = self.hints(from: world.runningNote)
            self.derivePhaseAfterApply(runtime: &runtime, world: world, note: world.runningNote)
        } else if world.runningNote == nil {
            // 无策略且运行产物已非受限（或无产物）：确已回到未启用态，才回 idle 清残留。
            runtime.phase = .idle
            runtime.resetScopedFields()
        }
        // 其余（无策略但受限产物仍在运行——解除失败的「恢复写盘」也失败）：按 :331
        // 「失败时保留原状态」，相位与作用域字段原样保留，如实反映运行产物仍是受限版，
        // 不置 idle；待解除真正成功（策略已删且产物已回退）时才走上面的 idle。
        return [RegionLockNotice(
            level: "warning",
            key: "log.region_lock.policy_write_failed",
            arguments: [world.policy?.group ?? ""]).intent]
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
            // 同代探测已结束：作废在途登记（连带清进度，B41），不得永久阻塞后续「每代单任务」。
            if control.activeProbe?.generation == generation {
                self.invalidateActiveProbe(control: &control, runtime: &runtime)
            }
            return [RegionLockNotice(level: "info", key: "log.region_lock.probe_result_discarded").intent]
        }
        control.activeProbe = nil
        runtime.progress = nil
        // 评审 M1：组级「上次核验」只在整组轮刷新；单节点重测（identities 非 nil）
        // 不代表整组完成核验，不刷新组级时间。
        if active.identities == nil {
            runtime.lastVerifiedAt = world.now
        }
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
                policyFingerprint: policy.judgmentFingerprint,
                unknownReason: outcome.unknownReasonRawValue,
                unknownReasonDetail: outcome.unknownReasonDetail))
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

        // r19 D35：任一轮取得实测证据即结束阶梯（计数归零、清 pending、撤两类提示；
        // 不改 nextRecheckAt、不取消已排程任务——常规收尾按既有规则重写与重排）。
        // 整组轮零证据且非取消→登记退避重试（改写 nextRecheckAt 与
        // pendingZeroEvidenceRetryAt 并经 .scheduleCheck 排程；限流耗尽从 15 分档起）。
        // 单节点重测轮（identities 非 nil）不登记；被取消的整轮不登记；偏离重测轮
        // 零证据同样登记（置于 drift-confirmation 早退之前，早退分支同样生效）。
        let hasMeasuredEvidence = result.outcomes.contains { outcome in
            outcome.status == .qualified || outcome.status == .unqualified
        }
        if hasMeasuredEvidence {
            self.clearZeroEvidenceLadder(runtime: &runtime)
        }
        let zeroEvidenceRound = active.identities == nil && !hasMeasuredEvidence
            && result.interruption != .cancelled
        var didRegisterZeroEvidence = false
        if zeroEvidenceRound {
            intents.append(contentsOf: self.registerZeroEvidenceRetry(
                runtime: &runtime,
                policy: policy,
                world: world,
                interruption: result.interruption))
            didRegisterZeroEvidence = runtime.pendingZeroEvidenceRetryAt != nil
                || runtime.zeroEvidenceManualOnly
                || runtime.zeroEvidenceRetryExhausted
        }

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

        if didRegisterZeroEvidence, policy.probeIntervalHours > 0 {
            // 登记已改写 nextRecheckAt／pending 并排程（或封顶回常规周期），此处不重写。
        } else if zeroEvidenceRound, policy.probeIntervalHours == 0 {
            // 仅手动模式：不自动重试、不排程（提示已在登记路径置位）。
            runtime.nextRecheckAt = nil
        } else if policy.probeIntervalHours > 0 {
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
        reason: RegionLockProbeReason,
        identities: Set<String>? = nil) -> [RegionLockIntent]
    {
        guard let configID = world.configID,
              let policy = world.policy, policy.enabled, !policy.group.isEmpty,
              !world.isRemoteTarget, !world.isRemoteOnly
        else { return [] }
        if control.activeProbe != nil {
            // 评审 I2：在途时手动重测被拒给明确反馈（自动轮仍按「重复请求合并」静默）。
            return reason == .manual
                ? [RegionLockNotice(level: "info", key: "log.region_lock.probe_busy").intent]
                : []
        }
        control.probeGenerationSequence += 1
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: control.probeGenerationSequence,
            reason: reason,
            configID: configID,
            policyFingerprint: policy.judgmentFingerprint,
            submitBaseline: world.submitSequence,
            identities: identities)
        // r19 D35：按发轮原因清零阶梯（合并轮按在途轮 reason 判定——在途时新请求
        // 被「每代单任务」合并，不会走到这里）。manual／externalChange／lockChange／
        // switchBack 清零；startup／enablement／periodic／wakeDue／driftRecheck／
        // zeroEvidenceRetry 不清（zeroEvidenceRetry 只消费 pending，不清计数）。
        switch reason {
        case .manual, .externalChange, .lockChange, .switchBack:
            self.clearZeroEvidenceLadder(runtime: &runtime)
        case .startup, .enablement, .periodic, .wakeDue, .driftRecheck, .zeroEvidenceRetry:
            break
        }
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
            runtime.blockedReason = self.classifyBlocked(
                world: world, note: note, hasDriftHistory: !runtime.drifts.isEmpty)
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
        note: RegionRestrictionNote,
        hasDriftHistory: Bool) -> RegionLockBlockedReason
    {
        // 次要3：有偏离历史优先按偏离呈现——偏离撤销轮「尚有合格成员但提交失败」走
        // 兜底后仍应显示偏离（而非选项失效）。冷启动的偏离因无运行历史，在落账快照
        // 里显示为「不可用」（unavailable）属近似值——快照无法回溯此前是否合格。
        if hasDriftHistory { return .deviated }
        if world.evidence.qualified > 0 {
            // 有合格成员却仍拒绝：锁定组不可判定或选项失效（builder 拒绝原因）。
            return .optionInvalid
        }
        if world.evidence.unavailable > 0 { return .unavailable }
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

    /// 实测国家（I2）：双族不一致时优先取异国证据（合格判定按最严族算不合格，
    /// 实测国也按异国报告，避免「期望 US 实测 US」的自相矛盾文案）；其次同国；全
    /// 未知为 nil（不写成不合格）。
    static func measuredCountry(of outcome: RegionNodeProbeOutcome) -> String? {
        var sameCountry: String?
        for evidence in [outcome.ipv4Evidence, outcome.ipv6Evidence] {
            guard let evidence else { continue }
            switch evidence.state {
            case let .differentCountry(country):
                return country.uppercased()
            case let .sameCountry(country):
                sameCountry = country.uppercased()
            case .unknown:
                continue
            }
        }
        return sameCountry
    }

    private static func reasonText(_ result: RegionLockApplyOutcome.Result) -> String {
        switch result {
        case .applied:
            ""
        case let .submitFailed(reason), let .productUnavailable(reason),
             let .controllerUnreachable(reason), let .readbackInconsistent(reason):
            reason
        case .superseded:
            ""
        }
    }

    /// 「保护未确认」持续告警（:343）：日志＋系统通知（同标识符相互替换，不堆叠）；
    /// 状态恢复后由 retractProtectionNotice 撤下。
    private static func protectionUnconfirmedIntents(_ result: RegionLockApplyOutcome.Result) -> [RegionLockIntent] {
        self.protectionUnconfirmedIntents(reasonText: self.reasonText(result))
    }

    /// v1.5 件L L2.3d：取证路径的告警装配（原因已是文本，无 Apply 结果可直接释义）。
    private static func protectionUnconfirmedIntents(reasonText: String) -> [RegionLockIntent] {
        [
            RegionLockNotice(
                level: "warning",
                key: "log.region_lock.protection_unconfirmed",
                arguments: [reasonText]).intent,
            .notifyUser(
                titleKey: "app.region_lock.protection_unconfirmed_notice_title",
                bodyKey: "app.region_lock.protection_unconfirmed_notice_body",
                arguments: [reasonText]),
        ]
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

// MARK: - 主核纠偏取证回填（v1.5 件L L2.3d；按声明体分计迁入扩展，语义不变）

extension RegionLockCoordinator {
    /// 取证结论处置：过期作废（对象指纹与当前运行产物／策略不符）；一致→更新实测与
    /// 核验时间并重推导相位；偏离→撤销叶子准入（unqualified、country＝实测）＋清经
    /// 该节点的连接＋重合成提交（D14 既有流程；无法定位节点→隔离该受保护路径＝最小
    /// 拒绝产物）；回显服务异常→记「未知」不改准入不动相位（:328）；保护入口未按
    /// 预期生效→保护未确认（:343／A6）。记录期望与实测地区，不把一次回显服务异常
    /// 说成整组全挂。
    private static func handleEvidenceSettled(
        outcome: RegionLockEvidenceOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning
        else { return [] }
        // 过期作废：取证对象须与当前运行产物和策略一致（飞行期间产物或策略可能已换，
        // 与探测回填同口径——旧结论不得覆盖新状态）。
        guard let listener = world.runningNote?.verificationListener,
              listener.branch == outcome.branch,
              listener.port == outcome.port,
              policy.country == outcome.expectedCountry
        else {
            return [RegionLockNotice(level: "info", key: "log.region_lock.evidence_discarded").intent]
        }
        switch outcome.verdict {
        case let .consistent(country):
            runtime.measuredCountries.insert(country)
            runtime.lastVerifiedAt = world.now
            // 相位按当前证据重推导（离开「保护未确认」等恢复路径由此覆盖）。
            Self.derivePhaseAfterApply(runtime: &runtime, world: world, note: world.runningNote)
            return [RegionLockNotice(key: "log.region_lock.evidence_consistent", arguments: [country]).intent]
        case let .deviated(country, leafNodeName, _):
            let finding = RegionLockDriftFinding(
                identity: outcome.identity ?? "",
                nodeName: leafNodeName ?? "?",
                expectedCountry: outcome.expectedCountry,
                measuredCountry: country)
            runtime.appendDrifts([finding], now: world.now)
            var intents: [RegionLockIntent] = []
            if let identity = outcome.identity, let nodeName = leafNodeName {
                // :328 立即撤销对应准入、清相关连接，走既有 D14 流程。
                intents.append(.recordAdmissions([RegionAdmissionEntry(
                    identity: identity,
                    country: country,
                    status: .unqualified,
                    ipv4Only: !policy.probeIPv6,
                    sampledAt: world.now,
                    validUntil: nil,
                    portHint: nil,
                    policyFingerprint: policy.judgmentFingerprint)]))
                intents.append(.cleanupDriftConnections(nodeNames: [nodeName]))
                intents.append(.applyRestricted(reason: .driftRevocation))
            } else {
                // 无法定位节点→隔离该受保护路径（先提交并验证拒绝产物；无可信成员即拒绝产物）。
                intents.append(.applyRejectProduct)
            }
            intents.append(contentsOf: Self.driftNoticeIntents([finding]))
            // D14 三档与探测侧（handleProbeSettled）同口径：仅提示档不排重测；
            // notifyRecheckAndBlock 档同时置 awaitingDriftConfirmation——证据偏离同样
            // 须重测通过＋手工确认才恢复（重测由产物应用回填消费，纠偏重试不递归
            // 触发自身）。
            switch policy.driftAction {
            case .notifyOnly:
                break
            case .notifyAndRecheck:
                control.pendingDriftRecheck = true
            case .notifyRecheckAndBlock:
                control.pendingDriftRecheck = true
                control.awaitingDriftConfirmation = true
            }
            return intents
        case let .echoUnknown(reason):
            return [RegionLockNotice(
                level: "warning",
                key: "log.region_lock.evidence_unknown",
                arguments: [reason]).intent]
        case let .protectionUnconfirmed(reason):
            runtime.phase = .protectionUnconfirmed
            return Self.protectionUnconfirmedIntents(reasonText: reason)
        }
    }
}

// MARK: - 设置变化与改锁／解除回填（v1.5 件L L2.3c1；放扩展以控制枚举体长度）

extension RegionLockCoordinator {
    /// 改锁产物应用回填：成功再核验新路径；技术失败恢复旧目标（只回滚 option/country，
    /// 策略已被外部删除时不回写旧快照）；失联保留新意愿、保护未确认。
    fileprivate static func handleLockChangeApplySettled(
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
        case .submitFailed, .readbackInconsistent, .productUnavailable:
            // 技术提交失败：恢复仍有效的旧锁（恢复旧目标并重合成提交）。
            guard let old = control.pendingRestorePolicy else {
                runtime.phase = .protectionUnconfirmed
                return self.protectionUnconfirmedIntents(outcome.result)
            }
            control.pendingRestorePolicy = nil
            // v1.5 件L L2.3c1 评审 M3：只回滚改锁目标（option/country），不回滚整份
            // 旧快照——改锁窗口内落盘的其他设置变化（探测周期／账号地区等）保留。
            // 评审 Minor-2：策略已不存在（外部删除／篡改）时不得整份回写旧快照复活
            // 策略——跳过 writePolicy 与应用，只回 runtime 相位并如实提示。
            guard let current = world.policy else {
                runtime.lockedOption = old.option
                runtime.expectedCountry = old.country
                runtime.phase = .pendingVerification
                return [RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.change_failed_policy_gone",
                    arguments: [Self.reasonText(outcome.result)]).intent]
            }
            var restored = current
            restored.option = old.option
            restored.country = old.country
            runtime.lockedOption = old.option
            runtime.expectedCountry = restored.country
            runtime.phase = .pendingVerification
            return [
                .writePolicy(restored),
                .applyRestricted(reason: .lockChangeRestore),
                RegionLockNotice(
                    level: "warning",
                    key: "log.region_lock.change_failed_restored",
                    arguments: [Self.reasonText(outcome.result)]).intent,
            ]
        case .controllerUnreachable:
            // 失联（无法验证任何产物）：按 :283「意愿与生效结果分离——先把待处理意愿
            // 写入可恢复记录」的口径，保留新的待处理意愿（策略已写盘，重试入口与下次
            // 冷启动都按新意愿恢复），运行态如实为保护未确认。〔裁决点定档：改锁失败
            // 的「保留原意愿」取保留新的待处理意愿；技术提交失败（有明确失败证据）则
            // 走上面的恢复旧锁路径。〕
            runtime.phase = .protectionUnconfirmed
            return self.protectionUnconfirmedIntents(outcome.result)
        case .superseded:
            return []
        }
    }

    /// 解除产物应用回填：成功回 idle；失败保留原状态（恢复策略意愿，转仅提醒的
    /// 解除一并撤下已写入的仅提醒记录）。
    fileprivate static func handleUnlockApplySettled(
        outcome: RegionLockApplyOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        switch outcome.result {
        case .applied:
            control.pendingRestorePolicy = nil
            control.unlockRestoreClearsNotifyOnly = false
            // v1.5 件L L2.3c1 评审 I2：解除成功即作废设置待重测（兜底收束点）。
            control.pendingSettingsRecheck = false
            runtime.phase = .idle
            runtime.resetScopedFields()
            return [
                .cancelScheduledCheck,
                RegionLockNotice(key: "log.region_lock.disabled").intent,
            ]
        case .submitFailed, .readbackInconsistent, .controllerUnreachable, .productUnavailable:
            // 失败时保留原状态（:331）：恢复策略意愿、相位原样不动（运行产物仍是
            // 受限版），如实提示。
            var intents: [RegionLockIntent] = []
            if let old = control.pendingRestorePolicy {
                control.pendingRestorePolicy = nil
                intents.append(.writePolicy(old))
            }
            if control.unlockRestoreClearsNotifyOnly {
                // v1.5 件L L2.3c1：转仅提醒的解除未生效——撤下已写入的仅提醒记录，
                // 回到解除前的锁定状态（不残留「已锁定且有仅提醒记录」的矛盾态）。
                control.unlockRestoreClearsNotifyOnly = false
                intents.append(.setNotifyOnly(nil))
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

    /// 产物字段设置变化：意愿先行落盘再重合成提交读回；判定指纹变化（IPv6 校验／
    /// 期望国家）作废旧探测并按收窄方向处置（失败走最小拒绝产物兜底），应用完成后
    /// 重新核验。组／选项变化不走本事件（启用／D16 改锁各有入口）。
    fileprivate static func handleSettingsChanged(
        record: RegionLockPolicyRecord,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              record.enabled, record.group == policy.group, record.option == policy.option
        else { return [] }
        guard !world.isRemoteTarget, !world.isRemoteOnly else {
            return [RegionLockNotice(level: "warning", key: "log.region_lock.enable_refused_remote").intent]
        }
        var record = record
        record.normalizeCountryCase()
        let fingerprintChanged = record.judgmentFingerprint != policy.judgmentFingerprint
        runtime.syncPolicyFields(record)
        guard world.isCoreRunning else {
            // 停核：只写新意愿，下次启动 launch 链按新设置合成（与启用同口径）。
            return [
                .writePolicy(record),
                RegionLockNotice(key: "log.region_lock.settings_deferred_to_core_start").intent,
            ]
        }
        var intents: [RegionLockIntent] = []
        if fingerprintChanged {
            // 旧判定结论作废：作废在途探测（旧回包按指纹不符自然作废，这里一并取消，
            // 连带清进度，B41），应用完成后发起一轮重新核验（用户请求语义）。
            self.invalidateActiveProbe(control: &control, runtime: &runtime)
            control.pendingSettingsRecheck = true
            intents.append(.cancelActiveProbe)
        }
        intents.append(.writePolicy(record))
        intents.append(.applyRestricted(reason: fingerprintChanged ? .driftRevocation : .admissionUpdate))
        return intents
    }

    /// 设置指纹变化后的重新核验（应用完成后发起，代次快照才正确；用户请求语义）。
    fileprivate static func settingsRecheckProbeIntents(
        _ pending: Bool,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard pending else { return [] }
        return self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .manual)
    }

    /// v1.5 件L L2.3c1：关闭严格模式——按当前锁定目标生成仅提醒记录并走解除流程
    /// （记录与策略删除同一次原子提交；解除应用失败恢复旧锁时撤下记录）。
    fileprivate static func handleDisableToNotifyOnly(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty else { return [] }
        let record = RegionLockNotifyOnlyRecord(
            group: policy.group, option: policy.option, country: policy.country)
        return self.handleDisable(control: &control, runtime: &runtime, world: world, notifyOnly: record)
    }

    /// v1.5 件L L2.3c1：实测频率变更——取消已排定的周期任务并按新频率重排
    /// （0＝仅手动不排程；基准取上次核验时间，尚无核验取当前时间）。停核只取消，
    /// 下次启动由 coreReady 按策略重新排程。
    fileprivate static func handleProbeIntervalChanged(
        hours: Int,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly
        else { return [] }
        var intents: [RegionLockIntent] = [.cancelScheduledCheck]
        guard world.isCoreRunning, hours > 0 else {
            runtime.nextRecheckAt = nil
            return intents
        }
        let base = runtime.lastVerifiedAt ?? world.now
        let next = base.addingTimeInterval(Double(hours) * 3600)
        runtime.nextRecheckAt = next
        intents.append(.scheduleCheck(at: next))
        return intents
    }
}

// MARK: - 零证据退避重试（r19 D35；按声明体分计迁入扩展，语义不变）

extension RegionLockCoordinator {
    /// 阶梯档位（秒）：计数 1～5 → 30 秒／2 分／5 分／15 分／30 分。
    static let zeroEvidenceLadder: [Int: TimeInterval] = [1: 30, 2: 120, 3: 300, 4: 900, 5: 1800]

    /// 阶梯容量（第 5 次重试仍零证据即封顶）。
    static let zeroEvidenceMaxAttempts = 5

    /// 结束阶梯：计数归零、清 pending、撤「已停止」与「仅手动」提示（不动 nextRecheckAt）。
    fileprivate static func clearZeroEvidenceLadder(runtime: inout RegionLockRuntimeState) {
        runtime.zeroEvidenceRetryCount = 0
        runtime.pendingZeroEvidenceRetryAt = nil
        runtime.zeroEvidenceRetryExhausted = false
        runtime.zeroEvidenceManualOnly = false
    }

    /// 登记一次零证据重试：计数加一取档排程；第 5 次重试后仍零证据（计数已达上限）
    /// 封顶——计数归零、清 pending、回常规周期并提示「自动重试已停止」；仅手动模式
    /// （频率 0）不自动重试，只提示可手动重验。限流耗尽中断的整轮跳过 30 秒／2 分／
    /// 5 分，从 15 分档起；后续仍限流取 30 分档。
    private static func registerZeroEvidenceRetry(
        runtime: inout RegionLockRuntimeState,
        policy: RegionLockPolicyRecord,
        world: RegionLockWorld,
        interruption: RegionExitProbeRunResult.Interruption?) -> [RegionLockIntent]
    {
        // 仅手动模式（频率 0）：不自动重试，只提示「可手动重新核验」。
        guard policy.probeIntervalHours > 0 else {
            runtime.pendingZeroEvidenceRetryAt = nil
            runtime.zeroEvidenceRetryCount = 0
            runtime.zeroEvidenceRetryExhausted = false
            runtime.zeroEvidenceManualOnly = true
            return []
        }
        let rateLimited = interruption == .rateBudgetExhausted
        if runtime.zeroEvidenceRetryCount >= Self.zeroEvidenceMaxAttempts {
            // 第 5 次重试仍零证据：结束本阶梯——计数归零、清 pending、nextRecheckAt
            // 回常规周期并提示；封顶后常规周期轮再零证据按新一轮阶梯从 30 秒档起。
            runtime.zeroEvidenceRetryCount = 0
            runtime.pendingZeroEvidenceRetryAt = nil
            runtime.zeroEvidenceRetryExhausted = true
            runtime.zeroEvidenceManualOnly = false
            runtime.nextRecheckAt = world.now.addingTimeInterval(Double(policy.probeIntervalHours) * 3600)
            return [.scheduleCheck(at: runtime.nextRecheckAt!)]
        }
        runtime.zeroEvidenceRetryCount += 1
        let attempt = runtime.zeroEvidenceRetryCount
        let ladderTier = Self.zeroEvidenceLadder[attempt] ?? 1800
        let delay: TimeInterval = if rateLimited {
            // 限流档位：首次（本阶梯首个登记）从 15 分档起、后续取 30 分档；
            // 不短于正常阶梯档位（只跳高不调低）。
            max(ladderTier, attempt == 1 ? 15 * 60 : 30 * 60)
        } else {
            ladderTier
        }
        runtime.zeroEvidenceRetryExhausted = false
        runtime.zeroEvidenceManualOnly = false
        let retryAt = world.now.addingTimeInterval(delay)
        runtime.pendingZeroEvidenceRetryAt = retryAt
        runtime.nextRecheckAt = retryAt
        return [.scheduleCheck(at: retryAt)]
    }
}

// MARK: 周期与唤醒（按声明体分计迁入扩展，语义不变）

extension RegionLockCoordinator {
    // MARK: 周期与唤醒

    private static func handlePeriodicDue(
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        guard let policy = world.policy, policy.enabled, !policy.group.isEmpty, world.configID != nil,
              !world.isRemoteTarget, !world.isRemoteOnly, world.isCoreRunning, policy.probeIntervalHours > 0,
              isDue(runtime: runtime, world: world) else { return [] }
        // r19 D35：待发的零证据重试已到期→以 .zeroEvidenceRetry 发轮（并消费 pending，
        // 重试轮仍在途；计数保留供下一次登记）；否则按常规 .periodic。
        if let pending = runtime.pendingZeroEvidenceRetryAt, pending <= world.now {
            runtime.pendingZeroEvidenceRetryAt = nil
            return self.beginProbe(control: &control, runtime: &runtime, world: world, reason: .zeroEvidenceRetry)
        }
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
}
