import XCTest
@testable import ClashBar

/// v1.5 件L L1（D10）：外部改选识别判定（纯逻辑）。
final class ManualSelectionChangeDetectorTests: XCTestCase {
    private func baseline(
        now: String?,
        members: [String],
        type: String = "Selector",
        fixed: String? = nil) -> ManualSelectionGroupBaseline
    {
        ManualSelectionGroupBaseline(now: now, members: members, type: type, fixed: fixed)
    }

    private let defaults = ["GOOGLE": "日本"]

    private func makeInput(
        previous: [String: ManualSelectionGroupBaseline]?,
        current: [String: ManualSelectionGroupBaseline],
        inFlight: Set<String> = [],
        recovery: Bool = false,
        defaultSelected: [String: String] = ["GOOGLE": "日本"]) -> ManualSelectionChangeDetector.Input
    {
        ManualSelectionChangeDetector.Input(
            previous: previous,
            current: current,
            inFlightGroups: inFlight,
            recoveryPeriod: recovery,
            defaultSelected: defaultSelected)
    }

    // MARK: - 识别

    /// 外部改选到非默认项：识别为变化（调用方记 user）。
    func testExternalChangeToNonDefaultDetected() throws {
        let previous = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        let current = ["GOOGLE": baseline(now: "美国", members: ["美国", "日本"])]
        let changes = ManualSelectionChangeDetector.externalChanges(self.makeInput(
            previous: previous,
            current: current))
        XCTAssertEqual(changes.count, 1)
        XCTAssertEqual(changes.first?.group, "GOOGLE")
        XCTAssertEqual(changes.first?.newSelection, "美国")
        XCTAssertEqual(changes.first?.defaultItem, "日本")
        XCTAssertFalse(try XCTUnwrap(changes.first?.returnsToDefault))
    }

    /// 外部改选回默认项：识别为变化（调用方清除推断记录）。
    func testExternalChangeToDefaultReturnsToDefault() throws {
        let previous = ["GOOGLE": baseline(now: "美国", members: ["美国", "日本"])]
        let current = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        let changes = ManualSelectionChangeDetector.externalChanges(self.makeInput(
            previous: previous,
            current: current))
        XCTAssertEqual(changes.count, 1)
        XCTAssertTrue(try XCTUnwrap(changes.first?.returnsToDefault))
    }

    /// 首次快照不识别。
    func testFirstSnapshotProducesNoChanges() {
        let current = ["GOOGLE": baseline(now: "美国", members: ["美国", "日本"])]
        XCTAssertTrue(ManualSelectionChangeDetector.externalChanges(self.makeInput(previous: nil, current: current))
            .isEmpty)
    }

    /// 成员消失/变化不识别。
    func testMemberChangeProducesNoChanges() {
        let previous = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        let current = ["GOOGLE": baseline(now: "美国", members: ["美国", "新加坡"])]
        XCTAssertTrue(ManualSelectionChangeDetector
            .externalChanges(self.makeInput(previous: previous, current: current)).isEmpty)
    }

    /// 在途登记的组不识别（本地写入不当作外部变化）。
    func testInFlightGroupProducesNoChanges() {
        let previous = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        let current = ["GOOGLE": baseline(now: "美国", members: ["美国", "日本"])]
        let input = self.makeInput(previous: previous, current: current, inFlight: ["GOOGLE"])
        XCTAssertTrue(ManualSelectionChangeDetector.externalChanges(input).isEmpty)
    }

    /// 恢复期（守护恢复/内核操作/升级/引导）不识别。
    func testRecoveryPeriodProducesNoChanges() {
        let previous = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        let current = ["GOOGLE": baseline(now: "美国", members: ["美国", "日本"])]
        let input = self.makeInput(previous: previous, current: current, recovery: true)
        XCTAssertTrue(ManualSelectionChangeDetector.externalChanges(input).isEmpty)
    }

    /// 自动组（url-test/fallback 等）的 now 波动不算外部选择。
    func testNonSelectorGroupProducesNoChanges() {
        let previous = ["Auto": baseline(now: "日本", members: ["美国", "日本"], type: "URLTest")]
        let current = ["Auto": baseline(now: "美国", members: ["美国", "日本"], type: "URLTest")]
        XCTAssertTrue(ManualSelectionChangeDetector
            .externalChanges(self.makeInput(previous: previous, current: current)).isEmpty)
    }

    /// now 未变不识别；新出现的组（基线无）不识别。
    func testUnchangedNowAndNewGroupProduceNoChanges() {
        let previous = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        var current = ["GOOGLE": baseline(now: "日本", members: ["美国", "日本"])]
        current["NewGroup"] = self.baseline(now: "A", members: ["A", "B"])
        XCTAssertTrue(ManualSelectionChangeDetector
            .externalChanges(self.makeInput(previous: previous, current: current)).isEmpty)
    }

    // MARK: - 默认项取值

    /// default-selected 有效时取声明值。
    func testDefaultItemTakesDeclaredValueWhenPresentInMembers() {
        XCTAssertEqual(
            ManualSelectionChangeDetector.defaultItem(for: "G", members: ["美国", "日本"], defaultSelected: ["G": "日本"]),
            "日本")
    }

    /// 声明值不在成员内＝无效，取原成员首项。
    func testDefaultItemFallsBackToFirstMemberWhenDeclaredInvalid() {
        XCTAssertEqual(
            ManualSelectionChangeDetector.defaultItem(for: "G", members: ["美国", "日本"], defaultSelected: ["G": "德国"]),
            "美国")
        XCTAssertEqual(
            ManualSelectionChangeDetector.defaultItem(for: "G", members: ["美国", "日本"], defaultSelected: [:]),
            "美国")
    }

    // MARK: - 自动组显式固定

    /// fixed 值是手选证据：非 select 组读回 fixed 视为固定；select 组不在此列。
    func testFixedAutoGroupPins() {
        let groups = [
            "Fallback": baseline(now: "F2", members: ["F1", "F2"], type: "Fallback", fixed: "F2"),
            "URLTest": baseline(now: "U1", members: ["U1", "U2"], type: "URLTest", fixed: "U2"),
            "Selector": baseline(now: "S1", members: ["S1", "S2"], type: "Selector", fixed: "S1"),
            "NoFixed": baseline(now: "N1", members: ["N1", "N2"], type: "URLTest"),
        ]
        let pins = ManualSelectionChangeDetector.fixedAutoGroupPins(groups)
        XCTAssertEqual(pins["Fallback"], "F2")
        XCTAssertEqual(pins["URLTest"], "U2")
        XCTAssertNil(pins["Selector"])
        XCTAssertNil(pins["NoFixed"])
    }

    func testIsSelector() {
        XCTAssertTrue(ManualSelectionChangeDetector.isSelector("Selector"))
        XCTAssertTrue(ManualSelectionChangeDetector.isSelector("selector"))
        XCTAssertFalse(ManualSelectionChangeDetector.isSelector("URLTest"))
        XCTAssertFalse(ManualSelectionChangeDetector.isSelector(nil))
    }
}
