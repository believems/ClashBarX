import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L r19 B39（D35）：零证据退避重试——整组轮零证据且非取消→按
/// 30 秒／2 分／5 分／15 分／30 分阶梯登记；限流耗尽从 15 分档起；第 5 次重试后
/// 仍零证据封顶归零、回常规周期并提示；任一轮取得实测证据即结束阶梯；按
/// active.reason 清零（manual／externalChange／lockChange／switchBack 清，
/// 其余六类不清）；仅手动模式不自动重试；.periodicDue 按 pending 分流。
@MainActor
final class RegionLockZeroEvidenceRetryTests: XCTestCase {
    private var policy: RegionLockPolicyRecord = {
        var record = RegionLockPolicyRecord.defaults()
        record.enabled = true
        record.group = "国外AI"
        record.option = "美国AI"
        record.country = "US"
        record.probeIntervalHours = 6
        return record
    }()

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - 夹具

    private func makeWorld(
        policy: RegionLockPolicyRecord? = nil,
        isCoreRunning: Bool = true,
        originalOptions: [String] = [],
        optionCandidateCounts: [String: Int?] = [:]) -> RegionLockWorld
    {
        RegionLockWorld(
            configID: "cfg",
            policy: policy ?? self.policy,
            evidence: .init(),
            isRemoteTarget: false,
            isRemoteOnly: false,
            isCoreRunning: isCoreRunning,
            runningNote: nil,
            originalOptions: originalOptions,
            optionCandidateCounts: optionCandidateCounts,
            enableOptionCandidateCounts: [:],
            now: self.now,
            submitSequence: 0)
    }

    private func armedControl(reason: RegionLockProbeReason, identities: Set<String>? = nil) -> RegionLockControlState {
        var control = RegionLockControlState()
        control.probeGenerationSequence = 1
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1,
            reason: reason,
            configID: "cfg",
            policyFingerprint: self.policy.judgmentFingerprint,
            submitBaseline: 0,
            identities: identities)
        return control
    }

    /// 整组零证据轮（全员未知、无实测）。
    private func zeroEvidenceResult(interruption: RegionExitProbeRunResult
        .Interruption? = nil) -> RegionExitProbeRunResult
    {
        let outcome = RegionNodeProbeOutcome(
            nodeName: "美国AI-节点1",
            identity: "id-1",
            status: .unknown,
            ipv4Only: true,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(.noResponse)),
            ipv6Evidence: nil,
            sampledAt: self.now,
            port: nil)
        return RegionExitProbeRunResult(
            outcomes: [outcome],
            didComplete: interruption == nil,
            interruption: interruption)
    }

    /// 有实测证据的轮（合格）。
    private func evidenceResult() -> RegionExitProbeRunResult {
        let outcome = RegionNodeProbeOutcome(
            nodeName: "美国AI-节点1",
            identity: "id-1",
            status: .qualified,
            ipv4Only: true,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: nil,
            sampledAt: self.now,
            port: nil)
        return RegionExitProbeRunResult(outcomes: [outcome], didComplete: true, interruption: nil)
    }

    @discardableResult
    private func settleZeroEvidence(
        reason: RegionLockProbeReason,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        interruption: RegionExitProbeRunResult.Interruption? = nil,
        policy: RegionLockPolicyRecord? = nil) -> [RegionLockIntent]
    {
        control = self.armedControl(reason: reason)
        runtime.nextRecheckAt = nil
        return RegionLockCoordinator.step(
            event: .probeSettled(generation: 1, result: self.zeroEvidenceResult(interruption: interruption)),
            control: &control,
            runtime: &runtime,
            world: self.makeWorld(policy: policy))
    }

    // MARK: - 阶梯 0→30秒→…→封顶归零→常规周期轮再零证据重新起

    func testLadderProgressionThroughAllTiersThenCapResetsAndRestarts() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        let tiers: [TimeInterval] = [30, 120, 300, 900, 1800]
        for (index, tier) in tiers.enumerated() {
            let intents = self.settleZeroEvidence(
                reason: .periodic, control: &control, runtime: &runtime)
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, index + 1, "第 \(index + 1) 次登记")
            let pending = runtime.pendingZeroEvidenceRetryAt
            XCTAssertEqual(
                pending?.timeIntervalSince(self.now) ?? -1,
                tier,
                accuracy: 0.5,
                "第 \(index + 1) 档取 \(tier) 秒")
            XCTAssertEqual(runtime.nextRecheckAt, pending, "nextRecheckAt 与 pending 同值")
            XCTAssertTrue(
                intents.contains { if case let .scheduleCheck(at) = $0 { at == pending } else { false } },
                "经既有 .scheduleCheck 排程")
        }

        // 第 5 次重试仍零证据：封顶归零、回常规周期并提示。
        let capped = self.settleZeroEvidence(reason: .zeroEvidenceRetry, control: &control, runtime: &runtime)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "封顶即计数归零")
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
        XCTAssertEqual((runtime.nextRecheckAt?.timeIntervalSince(self.now) ?? -1), 6 * 3600, accuracy: 0.5, "回常规周期")
        XCTAssertTrue(runtime.zeroEvidenceRetryExhausted, "提示「自动重试已停止」")
        XCTAssertTrue(capped.contains { if case .scheduleCheck = $0 { true } else { false } })

        // 封顶后常规周期轮再零证据：新一轮从 30 秒档起。
        self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 1, "重新起阶梯")
        XCTAssertEqual((runtime.pendingZeroEvidenceRetryAt?.timeIntervalSince(self.now) ?? -1), 30, accuracy: 0.5)
        XCTAssertFalse(runtime.zeroEvidenceRetryExhausted, "提示随之改为「第 1/5 次」")
    }

    func testRateBudgetExhaustedTakesFifteenMinuteTierThenThirty() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        self.settleZeroEvidence(
            reason: .periodic, control: &control, runtime: &runtime, interruption: .rateBudgetExhausted)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 1)
        XCTAssertEqual(
            (runtime.pendingZeroEvidenceRetryAt?.timeIntervalSince(self.now) ?? -1), 15 * 60, accuracy: 0.5,
            "限流耗尽首次跳过 30 秒／2 分／5 分，从 15 分档起")
        self.settleZeroEvidence(
            reason: .zeroEvidenceRetry, control: &control, runtime: &runtime, interruption: .rateBudgetExhausted)
        XCTAssertEqual(
            (runtime.pendingZeroEvidenceRetryAt?.timeIntervalSince(self.now) ?? -1), 30 * 60, accuracy: 0.5,
            "后续仍限流取 30 分档")
        // 非限流的零证据轮回到正常阶梯档位。
        self.settleZeroEvidence(reason: .zeroEvidenceRetry, control: &control, runtime: &runtime)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 3)
        XCTAssertEqual((runtime.pendingZeroEvidenceRetryAt?.timeIntervalSince(self.now) ?? -1), 5 * 60, accuracy: 0.5)
    }

    // MARK: - 清零：任一轮取得实测证据

    func testMeasuredEvidenceEndsLadderWithoutTouchingSchedule() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
        self.settleZeroEvidence(reason: .zeroEvidenceRetry, control: &control, runtime: &runtime)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2)
        let scheduled = runtime.pendingZeroEvidenceRetryAt

        // 第三轮取得实测证据：计数归零、清 pending；nextRecheckAt 按常规收尾重写。
        control = self.armedControl(reason: .zeroEvidenceRetry)
        let intents = RegionLockCoordinator.step(
            event: .probeSettled(generation: 1, result: self.evidenceResult()),
            control: &control,
            runtime: &runtime,
            world: self.makeWorld())
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "任一轮取得实测证据即结束阶梯")
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
        XCTAssertFalse(runtime.zeroEvidenceRetryExhausted)
        XCTAssertFalse(runtime.zeroEvidenceManualOnly)
        // 常规收尾照常排程（清零本身不改排程，收尾按常规周期重写 nextRecheckAt）。
        XCTAssertEqual((runtime.nextRecheckAt?.timeIntervalSince(self.now) ?? -1), 6 * 3600, accuracy: 0.5)
        XCTAssertTrue(intents.contains { if case .scheduleCheck = $0 { true } else { false } })
        XCTAssertNotEqual(runtime.nextRecheckAt, scheduled)
    }

    // MARK: - 按 active.reason 清零（四类清／六类不清）

    func testReasonClearingMatrix() {
        let clearingReasons: [(RegionLockProbeReason, RegionLockEvent)] = [
            (.manual, .manualProbeRequested(identities: nil)),
            (.externalChange, .externalInputChanged),
        ]
        for (reason, event) in clearingReasons {
            var control = RegionLockControlState()
            var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
            self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 1)
            _ = RegionLockCoordinator.step(event: event, control: &control, runtime: &runtime, world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "\(reason) 发轮时清零")
            XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
        }

        // lockChange：changeLock 事件即撤提示；发轮（应用回填）时清零。
        do {
            var control = RegionLockControlState()
            var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
            self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
            _ = RegionLockCoordinator.step(
                event: .changeLock(option: "日本AI", country: "JP"),
                control: &control,
                runtime: &runtime,
                world: self.makeWorld(
                    originalOptions: ["美国AI", "日本AI"],
                    optionCandidateCounts: ["日本AI": 1]))
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "改锁即撤下提示并清零")
        }

        // switchBack：recheckRestore 应用回填后的 switchBack 轮发轮时清零。
        do {
            var control = RegionLockControlState()
            var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
            self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
            control.probeGenerationSequence = 1
            control.activeProbe = nil
            _ = RegionLockCoordinator.step(
                event: .applySettled(
                    reason: .recheckRestore,
                    outcome: RegionLockApplyOutcome(
                        result: .applied,
                        note: RegionRestrictionNote(
                            lockedGroup: "国外AI",
                            lockedOption: "美国AI",
                            lockedCountry: "US",
                            rejected: false,
                            rejectReason: nil,
                            originalOptions: ["美国AI"],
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
                            nameMapping: [:]))),
                control: &control,
                runtime: &runtime,
                world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "switchBack 发轮时清零")
        }

        // 六类不清零：startup／enablement／periodic／wakeDue／driftRecheck／zeroEvidenceRetry。
        do {
            var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
            runtime.zeroEvidenceRetryCount = 2
            runtime.pendingZeroEvidenceRetryAt = self.now.addingTimeInterval(30)
            var control = RegionLockControlState()
            // startup：coreReady 发轮不清零。
            _ = RegionLockCoordinator.step(
                event: .coreReady, control: &control, runtime: &runtime, world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "startup 发轮不清零")
            // periodic（到期）发轮不清零。
            runtime.nextRecheckAt = self.now
            _ = RegionLockCoordinator.step(
                event: .periodicDue, control: &control, runtime: &runtime, world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "periodic 发轮不清零")
            control.activeProbe = nil
            // wakeDue（到期）发轮不清零。
            _ = RegionLockCoordinator.step(
                event: .wake, control: &control, runtime: &runtime, world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "wakeDue 发轮不清零")
            control.activeProbe = nil
            // driftRecheck：偏离重测发轮不清零。
            control.pendingDriftRecheck = true
            var policy = self.policy
            policy.driftAction = .notifyAndRecheck
            _ = RegionLockCoordinator.step(
                event: .applySettled(reason: .admissionUpdate, outcome: RegionLockApplyOutcome(result: .applied)),
                control: &control,
                runtime: &runtime,
                world: self.makeWorld(policy: policy))
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "driftRecheck 发轮不清零")
            control.activeProbe = nil
            // enablement：启用轮发轮不清零（应用回填路径）。
            _ = RegionLockCoordinator.step(
                event: .applySettled(reason: .enablement, outcome: RegionLockApplyOutcome(result: .applied)),
                control: &control,
                runtime: &runtime,
                world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "enablement 发轮不清零")
            control.activeProbe = nil
            // zeroEvidenceRetry：重试轮发轮不清零（只清 pending，不清计数）。
            runtime.pendingZeroEvidenceRetryAt = self.now.addingTimeInterval(-1)
            runtime.nextRecheckAt = self.now.addingTimeInterval(-1)
            _ = RegionLockCoordinator.step(
                event: .periodicDue, control: &control, runtime: &runtime, world: self.makeWorld())
            XCTAssertEqual(runtime.zeroEvidenceRetryCount, 2, "zeroEvidenceRetry 发轮不清零")
            XCTAssertNil(runtime.pendingZeroEvidenceRetryAt, "重试已发出，不再待发")
        }
    }

    // MARK: - .periodicDue 分流

    func testPeriodicDueDispatchesZeroEvidenceRetryOnlyWhenPendingDue() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        // pending 未到期（未来）→ 常规周期分流（先登记一次重试使 pending 非空）。
        self.settleZeroEvidence(reason: .periodic, control: &control, runtime: &runtime)
        control.activeProbe = nil
        runtime.nextRecheckAt = runtime.pendingZeroEvidenceRetryAt
        // world.now 固定：pending 在未来 → isDue 不满足，不发轮。改到期再分流。
        runtime.nextRecheckAt = self.now.addingTimeInterval(-1)
        runtime.pendingZeroEvidenceRetryAt = self.now.addingTimeInterval(-1)
        _ = RegionLockCoordinator.step(
            event: .periodicDue, control: &control, runtime: &runtime, world: self.makeWorld())
        XCTAssertEqual(control.activeProbe?.reason, .zeroEvidenceRetry, "pending 已到期→zeroEvidenceRetry")
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)

        // pending 为空（已清零）且到期 → 常规 periodic。
        control.activeProbe = nil
        runtime.zeroEvidenceRetryCount = 0
        runtime.nextRecheckAt = self.now.addingTimeInterval(-1)
        _ = RegionLockCoordinator.step(
            event: .periodicDue, control: &control, runtime: &runtime, world: self.makeWorld())
        XCTAssertEqual(control.activeProbe?.reason, .periodic, "pending 为空→periodic")
    }

    // MARK: - 整轮取消不登记

    func testCancelledRoundDoesNotRegister() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        _ = self.settleZeroEvidence(
            reason: .periodic, control: &control, runtime: &runtime, interruption: .cancelled)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "整轮取消不登记重试")
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
        XCTAssertEqual((runtime.nextRecheckAt?.timeIntervalSince(self.now) ?? -1), 6 * 3600, accuracy: 0.5, "回常规周期")
    }

    // MARK: - 仅手动模式不自动重试

    func testManualOnlyModeDoesNotAutoRetry() {
        var policy = self.policy
        policy.probeIntervalHours = 0
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .pendingVerification)
        let intents = self.settleZeroEvidence(
            reason: .manual, control: &control, runtime: &runtime, policy: policy)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "仅手动模式不自动重试")
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
        XCTAssertNil(runtime.nextRecheckAt)
        XCTAssertTrue(runtime.zeroEvidenceManualOnly, "提示「可手动重新核验」")
        XCTAssertFalse(
            intents.contains { if case .scheduleCheck = $0 { true } else { false } },
            "不排程")
    }

    // MARK: - 单节点重测轮不登记

    func testSingleNodeRetestRoundDoesNotRegister() {
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        control = self.armedControl(reason: .driftRecheck, identities: ["id-1"])
        _ = RegionLockCoordinator.step(
            event: .probeSettled(generation: 1, result: self.zeroEvidenceResult()),
            control: &control,
            runtime: &runtime,
            world: self.makeWorld())
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0, "单节点重测（identities 非 nil）不登记")
        XCTAssertEqual((runtime.nextRecheckAt?.timeIntervalSince(self.now) ?? -1), 6 * 3600, accuracy: 0.5, "常规收尾")
    }

    // MARK: - 解除／改锁撤下提示

    func testUnlockWithdrawsPrompts() {
        var runtime = RegionLockRuntimeState(policy: self.policy, phase: .pendingVerification)
        runtime.zeroEvidenceRetryExhausted = true
        runtime.zeroEvidenceManualOnly = true
        runtime.zeroEvidenceRetryCount = 1
        var control = RegionLockControlState()
        _ = RegionLockCoordinator.step(
            event: .disable, control: &control, runtime: &runtime, world: self.makeWorld(isCoreRunning: false))
        XCTAssertEqual(runtime.phase, .idle)
        XCTAssertFalse(runtime.zeroEvidenceRetryExhausted, "解除撤下提示")
        XCTAssertFalse(runtime.zeroEvidenceManualOnly)
        XCTAssertEqual(runtime.zeroEvidenceRetryCount, 0)
        XCTAssertNil(runtime.pendingZeroEvidenceRetryAt)
    }

    // MARK: - 提示行派生（设置区与链路图共用）

    func testZeroEvidencePromptDerivation() {
        var state = RegionLockRuntimeState()
        XCTAssertNil(AppViewModel.regionLockZeroEvidencePrompt(state: state))

        state.pendingZeroEvidenceRetryAt = self.now
        state.zeroEvidenceRetryCount = 3
        XCTAssertEqual(
            AppViewModel.regionLockZeroEvidencePrompt(state: state),
            .retryScheduled(at: self.now, attempt: 3))

        state.pendingZeroEvidenceRetryAt = nil
        state.zeroEvidenceRetryExhausted = true
        XCTAssertEqual(
            AppViewModel.regionLockZeroEvidencePrompt(state: state),
            .retryExhausted)

        state.zeroEvidenceRetryExhausted = false
        state.zeroEvidenceManualOnly = true
        XCTAssertEqual(
            AppViewModel.regionLockZeroEvidencePrompt(state: state),
            .manualOnly)
    }
}
