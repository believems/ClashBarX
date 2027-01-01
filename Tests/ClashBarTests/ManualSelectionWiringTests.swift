import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L1：快照消费接线（外部改选识别、固定自动组、首检提示、徽标）。
@MainActor
final class ManualSelectionWiringTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    private func makeModel() throws -> (AppViewModel, URL) {
        let (model, home, _) = try SelectionTestSupport.makeModel()
        self.home = home
        return (model, home)
    }

    private func response(_ groups: [ProxyGroup]) -> ProxyGroupsResponse {
        ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: groups.map { ($0.name, $0) }))
    }

    private func group(
        _ name: String, type: String, now: String?, all: [String], fixed: String? = nil,
        delayHistory: [Int] = []) -> ProxyGroup
    {
        ProxyGroup(name: name, type: type, now: now, all: all, fixed: fixed, delayHistory: delayHistory)
    }

    private func consume(_ model: AppViewModel, _ groups: [ProxyGroup]) {
        let token = model.nextProxyGroupsFetchToken()
        model.consumeProxyGroupsSnapshot(self.response(groups), fetchToken: token)
    }

    /// 日志断言不依赖本地化回退：以 model.tr 的同源输出做精确比较。
    private func logsContain(_ model: AppViewModel, expected: String) -> Bool {
        model.errorLogs.contains { $0.message == expected }
    }

    // MARK: - 外部改选识别

    /// 外部改选到非默认项：记 user（推断）。
    func testExternalChangeToNonDefaultRecordsInferredUser() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])])

        let record = model.manualSelectionStore.records(configID: configID)["GOOGLE"]
        XCTAssertEqual(record?.target, "美国")
        XCTAssertEqual(record?.origin, .user)
        XCTAssertEqual(record?.inferred, true)
        XCTAssertTrue(
            self.logsContain(model, expected: model.tr("app.manual_selection.external_detected", "GOOGLE", "美国")))
    }

    /// 外部改选回默认项（default-selected 来自选中配置 YAML）：清除推断记录。
    func testExternalChangeToDefaultClearsInferredRecord() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        // sample.yaml 里 GOOGLE 的 default-selected＝日本。
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])])
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: true)
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])

        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"])
        XCTAssertTrue(self.logsContain(model, expected: model.tr("app.manual_selection.external_reset", "GOOGLE")))
    }

    /// 回默认项只清推断记录：显式 user 保留（明确保持与外部变化冲突时保留保护）。
    func testExternalChangeToDefaultKeepsExplicitUser() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: false)
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])

        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "美国")
    }

    /// 自动组 now 波动不算外部选择（只有 select 组参与识别）。
    func testAutoGroupNowFluctuationIgnored() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("Auto", type: "URLTest", now: "node-a", all: ["node-a"])])
        self.consume(model, [self.group("Auto", type: "URLTest", now: "node-a", all: ["node-a"])])

        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["Auto"])
    }

    /// 延迟 provider 补全的同一响应重投（同令牌）只消费一次。
    func testSameTokenReplayConsumedOnce() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let groups1 = [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])]
        let token = model.nextProxyGroupsFetchToken()
        model.consumeProxyGroupsSnapshot(self.response(groups1), fetchToken: token)

        // 同令牌重投（now 已变化到美国）：不消费——不产生外部识别。
        let groups2 = [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])]
        model.consumeProxyGroupsSnapshot(self.response(groups2), fetchToken: token)
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"])

        // 令牌回退（乱序响应）也不消费。
        model.consumeProxyGroupsSnapshot(self.response(groups2), fetchToken: token - 1)
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"])

        // 新令牌：正常消费。
        self.consume(model, groups2)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "美国")
    }

    /// 会话代次切换后基线重建（第一次采样不算变化）。
    func testSessionChangeRebuildsBaseline() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])

        model.noteProxySelectionSessionChanged()
        XCTAssertNil(model.manualSelectionBaseline)

        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])])
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"], "重建基线后的第一次采样不算外部选择")
    }

    // MARK: - 固定自动组

    /// 自动组显式固定：固定值记 user（推断）；不覆盖已有显式 user。
    func testFixedAutoGroupRecordedAsManualEvidence() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(
            model,
            [self.group("Auto", type: "Fallback", now: "node-a", all: ["node-a", "node-b"], fixed: "node-b")])

        let record = model.manualSelectionStore.records(configID: configID)["Auto"]
        XCTAssertEqual(record?.target, "node-b")
        XCTAssertEqual(record?.origin, .user)
        XCTAssertEqual(record?.inferred, true)
    }

    func testFixedDoesNotOverwriteExplicitUserRecord() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "Auto",
            target: "node-a",
            origin: .user,
            inferred: false)
        self.consume(
            model,
            [self.group("Auto", type: "Fallback", now: "node-a", all: ["node-a", "node-b"], fixed: "node-b")])

        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["Auto"]?.target, "node-a")
    }

    // MARK: - 首检提示

    /// 候选 AI 分组首次出现且无组记录：提示条出现；「保留」记 user 后提示消失。
    func testFirstCheckPromptKeepConfirmsSelection() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("国外AI", type: "Selector", now: "美国AI", all: ["美国AI", "日本AI"])])

        XCTAssertEqual(model.manualSelectionFirstCheckPrompt?.group, "国外AI")
        XCTAssertEqual(model.manualSelectionFirstCheckPrompt?.currentSelection, "美国AI")
        XCTAssertEqual(model.manualSelectionPendingFirstCheckGroups, ["国外AI"])

        model.confirmManualSelectionFirstCheck(keep: true)
        XCTAssertNil(model.manualSelectionFirstCheckPrompt)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["国外AI"]?.target, "美国AI")
        XCTAssertTrue(model.manualSelectionPendingFirstCheckGroups.isEmpty)
    }

    /// 「改选」：隐藏提示条，但确认前该组仍暂停自动改选；产生组记录后解除。
    func testFirstCheckPromptChangeKeepsGroupPausedUntilRecorded() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("国外AI", type: "Selector", now: "美国AI", all: ["美国AI", "日本AI"])])

        model.confirmManualSelectionFirstCheck(keep: false)
        XCTAssertNil(model.manualSelectionFirstCheckPrompt)
        XCTAssertEqual(model.manualSelectionPendingFirstCheckGroups, ["国外AI"])

        // 用户在弹层改选 → 组记录出现 → 暂停解除。
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "国外AI",
            target: "日本AI",
            origin: .user,
            inferred: false)
        XCTAssertTrue(model.manualSelectionPendingFirstCheckGroups.isEmpty)
    }

    /// 已有组记录（含 auto）或非 AI 名称的组：不提示。
    func testFirstCheckPromptConditions() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "国外AI",
            target: "美国AI",
            origin: .auto,
            inferred: false)
        self.consume(model, [
            self.group("国外AI", type: "Selector", now: "美国AI", all: ["美国AI", "日本AI"]),
            self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"]),
        ])
        XCTAssertNil(model.manualSelectionFirstCheckPrompt, "已有组记录（含 auto）不提示")

        // 非 AI 名称的 select 组不提示。
        model.manualSelectionStore.removeRecord(configID: configID, group: "国外AI")
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])])
        XCTAssertNil(model.manualSelectionFirstCheckPrompt, "非候选名称不提示")

        // 待核对组（按过「改选」）不再重复弹提示。
        model.manualSelectionStore.clearInferredRecord(configID: configID, group: "国外AI")
        model.manualSelectionDismissedFirstChecks.insert("国外AI")
        self.consume(model, [self.group("国外AI", type: "Selector", now: "美国AI", all: ["美国AI", "日本AI"])])
        XCTAssertNil(model.manualSelectionFirstCheckPrompt, "会话内已按改选的组不再提示")
        XCTAssertEqual(model.manualSelectionPendingFirstCheckGroups, ["国外AI"])
    }

    // MARK: - 徽标与右键保持

    func testManualSelectionBadgeStates() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)

        // 无记录：无徽标。
        let liveGroup = self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])
        XCTAssertNil(model.manualSelectionBadge(for: liveGroup))

        // 保持且目标仍在成员内但最新测速为 0：不可用·已保持。
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: false)
        model.proxyDelaySamples = ["美国": [120, 0]]
        XCTAssertEqual(model.manualSelectionBadge(for: liveGroup), .unavailableKept)

        // 下一次测速可用：徽标消失。
        model.proxyDelaySamples = ["美国": [120, 96]]
        XCTAssertNil(model.manualSelectionBadge(for: liveGroup))

        // 目标已移除：手选目标已移除（保留记录，不改选）。
        let changedGroup = self.group("GOOGLE", type: "Selector", now: "日本", all: ["日本"])
        XCTAssertEqual(model.manualSelectionBadge(for: changedGroup), .targetMissing)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "美国")
    }

    /// 评审 M1：成员清空的组（订阅更新后常见）不压制「手选目标已移除」徽标。
    func testBadgeOnEmptyMemberGroup() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: false)

        let emptiedGroup = self.group("GOOGLE", type: "Selector", now: nil, all: [])
        XCTAssertEqual(model.manualSelectionBadge(for: emptiedGroup), .targetMissing)
    }

    /// 评审 S1：账本写入降级时模型的持续提示状态翻转（代理页横幅数据源）。
    func testPersistenceDegradedFlagFlipsOnWriteFailure() throws {
        let (model, home) = try self.makeModel()
        let stateDirectory = WorkingDirectoryManager(homeDirectory: home).stateDirectoryURL
        // 用同名目录占住 json 路径，使写入必然失败。
        let fileURL = stateDirectory.appendingPathComponent("manual-selections.json")
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)
        model.proxyGroups = [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])]

        model.keepManualSelection(group: "GOOGLE")
        XCTAssertTrue(model.manualSelectionPersistenceDegraded, "写入降级应反映到模型状态")

        // 故障恢复：状态复位。
        try FileManager.default.removeItem(at: fileURL)
        model.releaseManualSelection(group: "GOOGLE")
        XCTAssertFalse(model.manualSelectionPersistenceDegraded)
    }

    /// 评审 I4：损坏态回调接线——store 的损坏态翻转反映到模型（代理页横幅数据源）。
    func testLedgerCorruptedFlagReflectsStoreChanges() throws {
        let (model, _) = try self.makeModel()
        XCTAssertFalse(model.manualSelectionLedgerCorrupted, "无账本文件时健康")

        model.manualSelectionStore.onLedgerCorruptedChanged?(true)
        XCTAssertTrue(model.manualSelectionLedgerCorrupted, "损坏态翻转反映到模型")

        model.manualSelectionStore.onLedgerCorruptedChanged?(false)
        XCTAssertFalse(model.manualSelectionLedgerCorrupted)
    }

    func testKeepAndReleaseManualSelection() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        model.proxyGroups = [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])]

        model.keepManualSelection(group: "GOOGLE")
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.origin, .user)
        XCTAssertTrue(model.isManualGroupKept("GOOGLE"))

        model.releaseManualSelection(group: "GOOGLE")
        XCTAssertFalse(model.isManualGroupKept("GOOGLE"))
    }

    /// 选项等于默认项也记 user（右键保持默认项）。
    func testKeepDefaultSelectionAlsoRecordsUser() throws {
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        model.proxyGroups = [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])]

        model.keepManualSelection(group: "GOOGLE")
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "日本")
    }

    /// 本地配置提交（统一提交点入口）开始前重建选择基线：内核侧选择复位后的
    /// 第一次快照只建基线，不被识别为外部改选。
    func testConfigSubmitRebuildsSelectionBaseline() async throws {
        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            if method == "PUT", path == "/configs" {
                return .success((204, Data()))
            }
            if method == "GET", path == "/configs" {
                return .success((200, Data(#"{"mode":"rule"}"#.utf8)))
            }
            if method == "PATCH", path == "/configs" {
                return .success((204, Data()))
            }
            return .failure(.badServer)
        }
        let (model, _) = try self.makeModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])
        XCTAssertNotNil(model.manualSelectionBaseline)

        let configPath = try XCTUnwrap(model.configService.selectedConfig?.path)
        let launch = try model.prepareCoreLaunchConfig(configPath: configPath)
        _ = try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow())

        XCTAssertNil(model.manualSelectionBaseline, "本地提交开始前重建选择基线")
        // 提交后的第一次快照只建基线（复位差异不算外部选择）。
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "美国", all: ["美国", "日本"])])
        XCTAssertNil(
            model.manualSelectionStore.records(configID: configID)["GOOGLE"],
            "提交后的第一次采样不算外部选择")
    }

    /// 基线已建立时，核心操作读回后推进该组基线（下一次快照不误判本地写入）。
    func testBaselineUpdatedAfterSelection() async throws {
        SelectionRouterURLProtocol.reset { request in
            if request.httpMethod == "PUT" {
                return .success((204, Data()))
            }
            let google: (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) =
                ("GOOGLE", "Selector", "美国", ["美国", "日本"], nil, nil)
            return .success((200, SelectionTestSupport.proxiesJSON([google])))
        }
        let (model, _) = try self.makeModel()
        // 先建立基线（now＝日本）。
        self.consume(model, [self.group("GOOGLE", type: "Selector", now: "日本", all: ["美国", "日本"])])

        let result = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
        XCTAssertEqual(result, .confirmed)
        XCTAssertEqual(model.manualSelectionBaseline?["GOOGLE"]?.now, "美国")
    }
}
