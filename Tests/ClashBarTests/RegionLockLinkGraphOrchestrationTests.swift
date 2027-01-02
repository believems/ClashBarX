import AppKit
import Foundation
import XCTest
@testable import ClashBar

private typealias Fixture = RegionLockLinkGraphFixture
private typealias Recorder = RegionLockLinkGraphFixture.Recorder
private typealias ProbeGate = RegionLockLinkGraphFixture.ProbeGate

/// v1.5 件L L2.3c2（CORE_UPGRADE_SPEC 件L L2.3）：链路图编排级测试——单节点重测过滤
/// 与落账、在途反馈（忙碌提示／静默合并／发布代次）、缓存键控（配置稳定 ID＋分钟桶）、
/// 组级核验时间、改锁取消零写入与空池拒绝、空态入口与复制报告脱敏（替身效果注入，
/// 不启动内核、不联网；夹具见 RegionLockLinkGraphTestSupport。复验 Minor-3 拆分自原
/// 单文件测试类，断言原样平移）。
@MainActor
final class RegionLockLinkGraphOrchestrationTests: XCTestCase {
    private var fixture: Fixture.Environment!

    // MARK: - 环境与装配

    /// UserDefaults 隔离沿用 RegionLockOrchestrationTests 先例（argumentDomain 快照恢复式）。
    private func preparedModel(coreRunning: Bool = true) throws -> (AppViewModel, String) {
        self.fixture = try Fixture.makeEnvironment()
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let model = Fixture.makeModel(environment: self.fixture, coreRunning: coreRunning)
        model.configService.setConfigDirectory(self.fixture.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(self.fixture.configURL)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        return (model, configID)
    }

    private func waitUntil(
        _ message: String = "condition not met",
        timeout: TimeInterval = 30,
        condition: @MainActor () -> Bool) async
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail(message)
    }

    private func enableUntilLocked(_ model: AppViewModel, recorder: Recorder) async {
        // 生产入口（regionLockRequestManualProbe 等）消费 regionLockEffectsOverride；
        // 注入替身使后续手动重测同样走替身效果（不触网、不起核）。
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await model.regionLockHandle(
            .enable(group: "国外AI", option: "美国", country: "US"),
            effects: recorder.effects(for: model))
        await self.waitUntil("enable 流程应完成到 locked") {
            model.regionLockState.phase == .locked
        }
    }

    // MARK: - 单节点重测（编排级）

    func testSingleNodeProbeFiltersTargetsAndOnlyRecordsThatNode() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = Fixture.subtreeTargets(catalog)
        let identityA = candidates[0].identity
        let sampledBefore = try XCTUnwrap(model.regionAdmissionStore.records(configID: configID, group: "国外AI")
            .first { $0.identity == candidates[1].identity }).sampledAt
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("单节点重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        let request = try XCTUnwrap(recorder.probeRequests.last)
        XCTAssertEqual(request.nodes.map(\.identity), [identityA], "只探测请求的身份")
        XCTAssertNil(model.regionLockControl.activeProbe, "本轮探测登记已收束")
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        let recordA = try XCTUnwrap(records.first { $0.identity == identityA })
        let recordB = try XCTUnwrap(records.first { $0.identity == candidates[1].identity })
        XCTAssertEqual(recordA.sampledAt, recorder.now, "请求节点落新账")
        XCTAssertEqual(recordB.sampledAt, sampledBefore, "未请求节点账本不动")
    }

    func testSingleNodeProbeEmptyIdentitiesFallsBackToWholeGroup() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        await model.regionLockRequestManualProbe(identities: [])
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "空身份集等价整组重测")
    }

    func testRejectedSingleNodeRequestDoesNotNarrowInFlightRound() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(Fixture.subtreeTargets(catalog).first?.identity)
        // 挂起一轮整组探测（在途），期间的单节点请求被状态机拒绝。
        let gate = ProbeGate()
        recorder.probeHandler = { request in
            await gate.wait()
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("首轮探测应在途") { gate.isWaiting }
        let requestsBefore = recorder.probeRequests.count
        await model.regionLockRequestManualProbe(identities: [identityA])
        // 评审 I1：事件级绑定——被拒的单节点请求不收窄在途整组轮（无共享过滤器可泄漏）。
        XCTAssertNil(model.regionLockControl.activeProbe?.identities, "在途整组轮 identities 恒 nil")
        XCTAssertEqual(recorder.probeRequests.count, requestsBefore, "被拒请求未发起新探测")
        XCTAssertTrue(model.regionLockLinkGraphModel().isProbeInFlight, "评审 I2：在途标记暴露")
        gate.open()
        await self.waitUntil("在途探测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "在途整组轮不受单节点请求影响")
        // 后续整组重测同样不受影响。
        recorder.probeHandler = nil
        await model.regionLockRequestManualProbe()
        await self.waitUntil("后续整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2)
        XCTAssertFalse(model.regionLockLinkGraphModel().isProbeInFlight, "收束后在途标记复位")
    }

    // MARK: - 评审修复（I1 事件级绑定／I2 在途反馈／I3 缓存／M1 组级时间／M2 偏离落点）

    /// I1：挂起 applyRestricted 期间发起单节点请求，偏离重测轮仍整组、随后手动轮只探子集。
    func testDriftRecheckRoundStaysWholeGroupDespitePendingSingleNodeRequest() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(Fixture.subtreeTargets(catalog).first?.identity)
        // 偏离轮：节点甲落别国（默认 driftAction notifyAndRecheck → 应用后自动重测）。
        recorder.probeHandler = { request in
            Recorder.deviatedResult(
                for: request, deviatedIdentities: [identityA], measured: "JP", at: recorder.now)
        }
        // 挂起读回制造 applyRestricted 的 await 间隙。
        let gate = ProbeGate()
        recorder.readbackHandler = { _ in
            await gate.wait()
            return .consistent
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离轮读回应挂起") { gate.isWaiting }
        // 间隙内发起单节点请求（并入待处理队列，随后被在途的偏离重测轮拒绝）。
        await model.regionLockRequestManualProbe(identities: [identityA])
        gate.open()
        recorder.readbackHandler = nil
        await self.waitUntil("偏离重测轮应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        // probeRequests＝启用轮＋偏离轮＋偏离重测轮（被拒单节点请求未发起探测）。
        XCTAssertEqual(recorder.probeRequests.count, 3, "被拒单节点请求未发起探测")
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "偏离重测轮仍整组（未被单节点请求收窄）")
        // M2：偏离明细落点（节点甲期望 US 实测 JP）。
        let drifts = model.regionLockLinkGraphModel().drifts
        XCTAssertTrue(
            drifts.contains { $0.nodeName == "节点甲" && $0.expectedCountry == "US" && $0.measuredCountry == "JP" },
            "链路图模型携带偏离明细")
        // 随后的手动单节点轮只探子集。
        recorder.probeHandler = nil
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("手动单节点轮应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.map(\.identity), [identityA], "随后手动轮只探子集")
    }

    /// I2：在途时手动重测被拒给 probe_busy 提示，且在途登记不被收窄。
    func testManualProbeBusyNoticeWhenInFlight() {
        var control = RegionLockControlState()
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1,
            reason: .periodic,
            configID: "cfg",
            policyFingerprint: "fp",
            submitBaseline: 0,
            identities: nil)
        var runtime = RegionLockRuntimeState()
        let intents = RegionLockCoordinator.step(
            event: .manualProbeRequested(identities: ["x"]),
            control: &control,
            runtime: &runtime,
            world: Fixture.makeWorld())
        XCTAssertEqual(intents.count, 1, "被拒手动轮只产出提示意图")
        guard case let .notice(notice) = intents.first else {
            return XCTFail("应产出日志提示意图")
        }
        XCTAssertEqual(notice.key, "log.region_lock.probe_busy")
        XCTAssertNil(control.activeProbe?.identities, "在途整组登记不被单节点请求收窄")
    }

    /// I2：自动轮（周期）在途被拒仍静默合并，不发 probe_busy。
    func testAutomaticProbeRejectedSilentlyWhenInFlight() {
        var control = RegionLockControlState()
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1,
            reason: .manual,
            configID: "cfg",
            policyFingerprint: "fp",
            submitBaseline: 0,
            identities: nil)
        var runtime = RegionLockRuntimeState()
        runtime.nextRecheckAt = Date(timeIntervalSince1970: 0)
        let intents = RegionLockCoordinator.step(
            event: .periodicDue,
            control: &control,
            runtime: &runtime,
            world: Fixture.makeWorld())
        let hasBusy = intents.contains { intent in
            if case let .notice(notice) = intent { return notice.key == "log.region_lock.probe_busy" }
            return false
        }
        XCTAssertFalse(hasBusy, "自动轮被拒静默合并，不发忙碌提示")
    }

    /// I3：无关键点变化重复读模型不重算目录；关键点后重算一次。
    func testLinkGraphModelCatalogCachedAcrossReads() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        _ = model.regionLockLinkGraphModel()
        let baseline = model.regionLockLinkGraphCatalogBuildCount
        _ = model.regionLockLinkGraphModel()
        _ = model.regionLockLinkGraphModel()
        _ = model.regionLockLinkGraphModel()
        XCTAssertEqual(model.regionLockLinkGraphCatalogBuildCount, baseline, "无关键点变化重复读模型不重算目录")
        await model.regionLockRequestManualProbe()
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        _ = model.regionLockLinkGraphModel()
        XCTAssertEqual(model.regionLockLinkGraphCatalogBuildCount, baseline + 1, "关键点后目录重算一次")
    }

    /// M1：单节点重测不刷新组级「上次核验」；整组重测刷新。
    /// 时钟取过去域（链尾 admissionView 用真实 Date() 判时钟倒退，未来采样会被作废）。
    func testSingleNodeRetestDoesNotRefreshGroupLastVerifiedAt() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        recorder.now = Date().addingTimeInterval(-3600)
        await self.enableUntilLocked(model, recorder: recorder)
        let groupVerifiedAt = try XCTUnwrap(model.regionLockState.lastVerifiedAt)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(Fixture.subtreeTargets(catalog).first?.identity)
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("单节点重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockState.lastVerifiedAt, groupVerifiedAt, "单节点重测不刷新组级时间")
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe()
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockState.lastVerifiedAt, recorder.now, "整组重测刷新组级时间")
    }

    func testUnknownReasonWrittenToLedgerOnProbe() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = Fixture.subtreeTargets(catalog)
        recorder.probeHandler = { request in
            Recorder.mixedResult(
                for: request,
                unknownIdentities: [candidates[1].identity],
                reason: .timedOut,
                at: recorder.now)
        }
        await self.enableUntilLocked(model, recorder: recorder)
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        let recordA = try XCTUnwrap(records.first { $0.identity == candidates[0].identity })
        let recordB = try XCTUnwrap(records.first { $0.identity == candidates[1].identity })
        XCTAssertEqual(recordA.status, .qualified)
        XCTAssertNil(recordA.unknownReason)
        XCTAssertEqual(recordB.status, .unknown)
        XCTAssertEqual(recordB.unknownReason, "timedOut", "未知原因随落账写入")
        // 链路图行模型消费该原因。
        let graph = model.regionLockLinkGraphModel()
        XCTAssertEqual(graph.rows.first { $0.identity == candidates[1].identity }?.unknownReason, "timedOut")
    }

    // MARK: - 缓存键控（复验 Important-1/Minor-2 及追加批）

    /// 复验 Important-1：整页模型缓存键＝配置稳定 ID＋远程态＋分钟桶——配置切换后
    /// （内核停转时 restartCoreIfNeededForConfigSwitch 的 guard 直接返回、不发任何
    /// region-lock 事件；此处直接切选中配置等价复现该无事件终态）读取必须按新配置
    /// 重建，不串用上一配置的行数据。
    func testLinkGraphModelRebuiltAfterConfigSwitch() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let before = model.regionLockLinkGraphModel()
        XCTAssertEqual(before.rows.count, 2, "配置甲：锁定选项下两行节点")
        // 配置乙：组图无「美国」子树。
        let secondYAML = """
        proxies:
          - {name: 节点丁, type: socks5, server: 10.9.0.4, port: 1080}
        proxy-groups:
          - name: 其他组
            type: select
            proxies: [节点丁]
        rules:
          - MATCH,其他组
        """
        let secondURL = self.fixture.directories.configDirectoryURL
            .appendingPathComponent("wt-l3c2-second.yaml")
        try secondYAML.data(using: .utf8)?.write(to: secondURL, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(secondURL)
        let catalogBuildsBefore = model.regionLockLinkGraphCatalogBuildCount
        let after = model.regionLockLinkGraphModel()
        XCTAssertTrue(after.rows.isEmpty, "切换后按配置乙重建（无「美国」子树），不串用配置甲行数据")
        XCTAssertEqual(
            model.regionLockLinkGraphCatalogBuildCount,
            catalogBuildsBefore + 1,
            "目录按新配置稳定 ID 重算一次")
    }

    /// 复验 Minor-2：模型缓存键含分钟桶——同桶命中（有效期内显示可沿用），跨桶且超
    /// 有效期后重建、如实不再显示成可沿用；目录缓存不做时间键（跨桶重建零目录合成）。
    func testLinkGraphModelRefreshedAcrossMinuteBucket() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let sampledAt = recorder.now
        let withinValidity = model.regionLockLinkGraphModel(now: sampledAt.addingTimeInterval(30))
        XCTAssertEqual(withinValidity.rows.count, 2)
        XCTAssertTrue(withinValidity.rows.allSatisfy(\.isRecordUsable), "有效期内记录可沿用")
        let catalogBuildsAfterFirstRead = model.regionLockLinkGraphCatalogBuildCount
        // 默认 probeIntervalHours＝6：跨分钟桶且超有效期（＋7 小时）。
        let expired = model.regionLockLinkGraphModel(now: sampledAt.addingTimeInterval(7 * 3600))
        XCTAssertEqual(expired.rows.count, 2)
        XCTAssertFalse(expired.rows.contains { $0.isRecordUsable }, "超有效期记录不得显示成可沿用")
        XCTAssertEqual(
            model.regionLockLinkGraphCatalogBuildCount,
            catalogBuildsAfterFirstRead,
            "目录缓存不随时间桶重算（跨桶重建零目录合成）")
    }

    /// 复验追加：缓存键含远程目标机器 ID（remoteMachineStore.activeTargetID，UUID——
    /// 创建即定、机器改名不改、两机必异）——远程 A→B 切换后、remoteTargetChanged 事件
    /// 尚未消化时读取即重建。真实流程 activateRemoteDashboard 先同步 selectTarget 改
    /// activeTargetID、事件经 Task 异步消化；测试按同一时序直改 store（先例
    /// ConfigCommitGateTests），事件走真实 fire-and-forget 入口。
    func testLinkGraphModelRebuiltAfterRemoteTargetSwitchBeforeEventDigested() async throws {
        let (model, _) = try self.preparedModel()
        let machineA = RemoteMachine(name: "机甲", host: "10.8.0.1", port: 19090)
        let machineB = RemoteMachine(name: "机乙", host: "10.8.0.2", port: 19091)
        model.remoteMachineStore.addMachine(machineA)
        model.remoteMachineStore.addMachine(machineB)
        // 预览远程机甲：建缓存（键含机甲 ID）。两次读取用同一 now——失配只可能来自机器 ID。
        model.remoteMachineStore.activeTargetID = machineA.id
        model.regionLockNoteRemoteTargetChanged(isRemote: true)
        let fixedNow = Date()
        let modelA = model.regionLockLinkGraphModel(now: fixedNow)
        XCTAssertTrue(modelA.isRemoteTarget)
        XCTAssertEqual(model.regionLockLinkGraphModelCache?.remoteTargetID, machineA.id)
        // 切换机乙：事件尚未消化（消化会递增探测代次）——读取即按键失配重建。
        let generationBefore = model.regionLockControl.probeGenerationSequence
        model.remoteMachineStore.activeTargetID = machineB.id
        model.regionLockNoteRemoteTargetChanged(isRemote: true)
        XCTAssertEqual(
            model.regionLockControl.probeGenerationSequence,
            generationBefore,
            "remoteTargetChanged 事件尚未消化")
        let modelB = model.regionLockLinkGraphModel(now: fixedNow)
        XCTAssertTrue(modelB.isRemoteTarget)
        XCTAssertEqual(
            model.regionLockLinkGraphModelCache?.remoteTargetID,
            machineB.id,
            "读取即重建：缓存键随新远程目标更新（未修复时命中机甲旧模型）")
        // 收尾：等待排队事件消化完毕。
        await self.waitUntil("远程切换事件应消化") {
            model.regionLockControl.probeGenerationSequence > generationBefore
        }
    }

    // MARK: - 探测活动发布（复验 Minor-1）

    /// 复验 Minor-1：driftRecheck 轮被接受（登记 activeProbe、phase 不变、无进度回调）
    /// 时编排层已发布探测活动代次——重测按钮的在途禁用不必等首个进度回调刷新。
    func testDriftRecheckRoundPublishesInFlightImmediately() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        // 第三档偏离处置：重测通过也保持阻断至手工确认——driftRecheck 轮 phase 不变。
        var policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        policy.driftAction = .notifyRecheckAndBlock
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, policy))
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(Fixture.subtreeTargets(catalog).first?.identity)
        // 探测替身：偏离发现轮（第一次）节点甲落别国；偏离重测轮（第二次）挂起模拟在途。
        let gate = ProbeGate()
        var probeCalls = 0
        recorder.probeHandler = { request in
            probeCalls += 1
            if probeCalls == 2 {
                await gate.wait()
            }
            return Recorder.deviatedResult(
                for: request, deviatedIdentities: [identityA], measured: "JP", at: recorder.now)
        }
        let tickBefore = model.regionLockProbeActivityTick
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离重测轮应在途且已发布探测活动代次") {
            model.regionLockControl.activeProbe?.reason == .driftRecheck
                && model.regionLockProbeActivityTick > tickBefore
        }
        XCTAssertEqual(
            model.regionLockState.phase,
            .locked,
            "第三档 driftRecheck 轮 phase 不变——这正是无 @Published 变化的场景前提")
        XCTAssertTrue(model.regionLockLinkGraphModel().isProbeInFlight, "首个进度回调前在途已可见")
        gate.open()
        await self.waitUntil("偏离重测轮应收束") { model.regionLockControl.activeProbe == nil }
    }

    // MARK: - 改锁取消零写入与空池拒绝（编排级）

    func testChangeLockCancelWritesNothingAndEmptyPoolRejected() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let policyBefore = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        let submitsBefore = recorder.submittedLaunches.count
        // 取消路径＝视图仅清空草稿、不调用任何编排入口：意愿与产物零写入。
        let graph = model.regionLockLinkGraphModel()
        let japan = try XCTUnwrap(graph.options.first { $0.option == "日本" })
        let draft = RegionLockLinkGraphChangeLockDraft(
            oldOption: graph.lockedOption,
            oldCountry: graph.expectedCountry,
            newOption: japan.option,
            newCountry: japan.country ?? "",
            isSelectable: japan.isSelectable)
        XCTAssertTrue(draft.isConfirmable)
        // （取消：不调用 changeRegionLock）
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID), policyBefore)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)
        // 空池新选被状态机拒绝，意愿不变。
        await model.changeRegionLock(option: "空池地区", country: "US")
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID), policyBefore)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)
        // 确认后改锁成功（对照：确认路径才写入）。
        await model.changeRegionLock(option: "日本", country: "JP")
        await self.waitUntil("改锁应完成") {
            model.regionLockState.lockedOption == "日本" && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.option, "日本")
    }

    // MARK: - 空态与入口

    func testEmptyStateAndSheetEntry() throws {
        let (model, _) = try self.preparedModel()
        let graph = model.regionLockLinkGraphModel()
        XCTAssertTrue(graph.isEmpty, "未启用＝空态")
        XCTAssertTrue(graph.rows.isEmpty)
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible)
        model.presentRegionLockLinkGraph()
        XCTAssertTrue(model.isRegionLockLinkGraphSheetVisible)
        model.dismissRegionLockLinkGraph()
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible)
    }

    /// 协同评审次要修正1：预览远程即关闭链路图 sheet——sheet 挂在设置区容器上，
    /// 远程分支只替换容器内部内容不会自动收起；远程态不得继续展示上一台机器的
    /// 检测结果（切回本地不强制打开）。
    func testLinkGraphSheetClosedOnRemoteTargetSwitch() async throws {
        let (model, _) = try self.preparedModel()
        let machine = RemoteMachine(name: "机甲", host: "10.8.0.1", port: 19090)
        model.remoteMachineStore.addMachine(machine)
        model.presentRegionLockLinkGraph()
        XCTAssertTrue(model.isRegionLockLinkGraphSheetVisible)
        model.remoteMachineStore.activeTargetID = machine.id
        model.regionLockNoteRemoteTargetChanged(isRemote: true)
        let generationBefore = model.regionLockControl.probeGenerationSequence
        await self.waitUntil("远程切换事件应消化") {
            model.regionLockControl.probeGenerationSequence > generationBefore
        }
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible, "预览远程即关闭链路图")
        // 切回本地（贴真实流程：先同步切回本地目标，再走 fire-and-forget 通知）。
        model.remoteMachineStore.activeTargetID = nil
        model.regionLockNoteRemoteTargetChanged(isRemote: false)
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible, "切回本地不强制打开")
        // 切回本地不递增探测代次（状态机仅切远程时递增），以链路图模型缓存被事件
        // 消化置 nil 为消化信号：先读一次模型确保缓存非 nil，再等事件消化清空。
        _ = model.regionLockLinkGraphModel()
        XCTAssertNotNil(model.regionLockLinkGraphModelCache)
        await self.waitUntil("切回本地事件应消化") {
            model.regionLockLinkGraphModelCache == nil
        }
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible, "切回本地事件消化后 sheet 不自动打开")
    }

    func testGraphModelExposesRuntimeFacts() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let graph = model.regionLockLinkGraphModel()
        XCTAssertEqual(graph.phase, .locked)
        XCTAssertEqual(graph.lockedGroup, "国外AI")
        XCTAssertEqual(graph.lockedOption, "美国")
        XCTAssertEqual(graph.expectedCountry, "US")
        XCTAssertEqual(graph.rows.count, 2)
        XCTAssertEqual(graph.lastVerifiedAt, recorder.now)
        XCTAssertFalse(graph.isRemoteTarget)
        XCTAssertEqual(graph.options.map(\.option), ["美国", "日本", "空池地区"])
    }

    // MARK: - 复制报告（仅用户点击、脱敏）

    func testReportCopyIsUserTriggeredAndSanitized() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = Fixture.subtreeTargets(catalog)
        recorder.probeHandler = { request in
            Recorder.mixedResult(
                for: request,
                unknownIdentities: [candidates[1].identity],
                reason: .timedOut,
                at: recorder.now)
        }
        // 本用例验证 D20 开启形态的报告（通用组状态入报告）；默认值已改关
        // （BOSS 2027-01-02：默认只影响 AI 分组），预置显式开启（enable 沿用既有记录字段）。
        var prealignPolicy = RegionLockPolicyRecord.defaults()
        prealignPolicy.enabled = false
        prealignPolicy.alignGeneralExit = true
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, prealignPolicy))
        await self.enableUntilLocked(model, recorder: recorder)
        let table = try Fixture.zhLocalizationTable()
        let t = Fixture.fileBackedT(table)
        let pasteboard = try XCTUnwrap(NSPasteboard.withUniqueName())
        defer { pasteboard.releaseGlobally() }
        // 装配与展示不复制：只有用户点击复制入口才写剪贴板。
        _ = model.regionLockLinkGraphModel()
        let text = model.regionLockLinkGraphReportText(t: t)
        XCTAssertNil(pasteboard.string(forType: .string), "后台不复制")
        // 事实要素：机器、时间、锁定目标、节点状态／国家／地址族／时间／未知原因、通用组。
        let machineName = Host.current().localizedName ?? t("ui.regionlock.linkgraph.report.local_machine", [])
        XCTAssertTrue(text.contains(machineName))
        XCTAssertTrue(text.contains(ValueFormatter.dateTime(recorder.now)), "检测时间＝上次核验时间")
        XCTAssertTrue(text.contains("国外AI"))
        XCTAssertTrue(text.contains("美国"))
        XCTAssertTrue(text.contains("US"))
        XCTAssertTrue(text.contains("节点甲"))
        XCTAssertTrue(text.contains("节点乙"))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.qualified", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.unknown", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.unknown_reason.timed_out", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.family.dual_stack", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.family.unknown", [])), "未知节点地址族如实标未知")
        XCTAssertTrue(text.contains("代理连接"), "通用组状态在报告内")
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.boundary.routing", [])))
        // 脱敏：原始 IP、凭据、订阅地址、节点服务器地址一律不入报告。
        XCTAssertFalse(text.contains("10.9.0."), "不得含服务器地址")
        XCTAssertFalse(text.contains("secret-user"))
        XCTAssertFalse(text.contains("secret-pass"))
        XCTAssertFalse(text.contains("secret-uuid"))
        XCTAssertFalse(text.contains("sub.example.com"))
        XCTAssertFalse(text.contains("secret-token"))
        XCTAssertFalse(text.contains("https://"))
        XCTAssertFalse(text.contains("http://"))
        XCTAssertFalse(text.contains("1080"), "端口亦不入报告")
        // 用户点击复制入口：写入剪贴板的内容与报告文本一致。
        model.copyRegionLockLinkGraphReport(to: pasteboard)
        XCTAssertEqual(pasteboard.string(forType: .string), model.regionLockLinkGraphReportText())
    }
}
