import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件F：换选判定纯函数——fallback 确实换选就清理；url-test/smart 需旧节点本代
/// 失效证据（本轮最新健康样本 0），纯延迟变化不动；load-balance 按活连接实际成员
/// 与健康判断；select 不在被动监视范围；成员变化/首次采样/开关关闭不产生候选。
final class FailoverCloseDecisionTests: XCTestCase {
    private func baseline(
        now: String?, members: [String], type: String, delayHistory: [Int] = []) -> ManualSelectionGroupBaseline
    {
        ManualSelectionGroupBaseline(now: now, members: members, type: type, fixed: nil, delayHistory: delayHistory)
    }

    /// 一份含组与节点条目的快照基线（节点带健康历史）。
    private func snapshot(
        groups: [(name: String, type: String, now: String?, members: [String])],
        nodes: [(name: String, history: [Int])]) -> [String: ManualSelectionGroupBaseline]
    {
        var current: [String: ManualSelectionGroupBaseline] = [:]
        for group in groups {
            current[group.name] = self.baseline(now: group.now, members: group.members, type: group.type)
        }
        for node in nodes {
            current[node.name] = self.baseline(now: nil, members: [], type: "Shadowsocks", delayHistory: node.history)
        }
        return current
    }

    private let fallbackSnapshot: [String: ManualSelectionGroupBaseline] = [
        "FB": ManualSelectionGroupBaseline(now: "nodeA", members: ["nodeA", "nodeB"], type: "Fallback", fixed: nil),
    ]

    // MARK: - fallback

    /// fallback 确实换选就清理（无需失效证据）。
    func testFallbackSwitchProducesCandidate() {
        let current = self.snapshot(
            groups: [("FB", "Fallback", "nodeB", ["nodeA", "nodeB"])],
            nodes: [])
        let candidates = FailoverCloseDecision.switchCandidates(
            baseline: self.fallbackSnapshot, current: current, closeOrdinaryEnabled: true)
        XCTAssertEqual(candidates, [.groupSwitched(group: "FB", oldSelection: "nodeA", newSelection: "nodeB")])
    }

    /// 未换选（now 不变或缺失一侧）不产生候选。
    func testFallbackWithoutSwitchProducesNothing() {
        let same = self.snapshot(groups: [("FB", "Fallback", "nodeA", ["nodeA", "nodeB"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: self.fallbackSnapshot, current: same, closeOrdinaryEnabled: true).isEmpty)

        let missingNow = self.snapshot(groups: [("FB", "Fallback", nil, ["nodeA", "nodeB"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: self.fallbackSnapshot, current: missingNow, closeOrdinaryEnabled: true).isEmpty)
    }

    // MARK: - url-test / smart

    /// url-test 旧节点本代失效（最新健康样本 0）才清理。
    func testURLTestSwitchWithDeadOldNodeProducesCandidate() {
        let current = self.snapshot(
            groups: [("UT", "URLTest", "nodeB", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [120, 0])])
        let baseline = self.snapshot(
            groups: [("UT", "URLTest", "nodeA", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [120])])
        let candidates = FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: current, closeOrdinaryEnabled: true)
        XCTAssertEqual(candidates, [.groupSwitched(group: "UT", oldSelection: "nodeA", newSelection: "nodeB")])
    }

    /// 纯延迟变化不动：旧节点仍然活着（样本非 0）。
    func testURLTestPureLatencyChangeProducesNothing() {
        let current = self.snapshot(
            groups: [("UT", "URLTest", "nodeB", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [120, 240])])
        let baseline = self.snapshot(
            groups: [("UT", "URLTest", "nodeA", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [120])])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: current, closeOrdinaryEnabled: true).isEmpty)
    }

    /// 旧节点无样本（不在快照或历史为空）不算失效证据。
    func testURLTestWithoutEvidenceProducesNothing() {
        let baseline = self.snapshot(
            groups: [("UT", "URLTest", "nodeA", ["nodeA", "nodeB"])],
            nodes: [])
        let noHistory = self.snapshot(
            groups: [("UT", "URLTest", "nodeB", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [])])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: noHistory, closeOrdinaryEnabled: true).isEmpty)

        let noNode = self.snapshot(
            groups: [("UT", "URLTest", "nodeB", ["nodeA", "nodeB"])],
            nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: noNode, closeOrdinaryEnabled: true).isEmpty)
    }

    /// smart 组与 url-test 同规则。
    func testSmartGroupFollowsURLTestRule() {
        let current = self.snapshot(
            groups: [("SM", "Smart", "nodeB", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [100, 0])])
        let baseline = self.snapshot(
            groups: [("SM", "Smart", "nodeA", ["nodeA", "nodeB"])],
            nodes: [("nodeA", [100])])
        XCTAssertEqual(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: current, closeOrdinaryEnabled: true).count, 1)
    }

    // MARK: - 范围与前提

    /// select 组换选不产生候选（其清理走用户/守护写入路径）。
    func testSelectorGroupNotPassivelyMonitored() {
        let baseline = self.snapshot(groups: [("SEL", "Selector", "nodeA", ["nodeA", "nodeB"])], nodes: [])
        let current = self.snapshot(groups: [("SEL", "Selector", "nodeB", ["nodeA", "nodeB"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: current, closeOrdinaryEnabled: true).isEmpty)
    }

    /// 成员变化（订阅更新）不产生候选。
    func testMemberChangeProducesNothing() {
        let baseline = self.snapshot(groups: [("FB", "Fallback", "nodeA", ["nodeA", "nodeB"])], nodes: [])
        let current = self.snapshot(groups: [("FB", "Fallback", "nodeB", ["nodeA", "nodeB", "nodeC"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: baseline, current: current, closeOrdinaryEnabled: true).isEmpty)
    }

    /// 第一次采样（无基线）只建基线，不算切换。
    func testFirstSampleProducesNothing() {
        let current = self.snapshot(groups: [("FB", "Fallback", "nodeB", ["nodeA", "nodeB"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: nil, current: current, closeOrdinaryEnabled: true).isEmpty)
    }

    /// 普通组清理开关关闭：判定恒为空。
    func testDisabledSwitchProducesNothing() {
        let current = self.snapshot(groups: [("FB", "Fallback", "nodeB", ["nodeA", "nodeB"])], nodes: [])
        XCTAssertTrue(FailoverCloseDecision.switchCandidates(
            baseline: self.fallbackSnapshot, current: current, closeOrdinaryEnabled: false).isEmpty)
    }

    // MARK: - load-balance

    private func loadBalanceSnapshot(now: String?) -> [String: ManualSelectionGroupBaseline] {
        self.snapshot(groups: [("LB", "LoadBalance", now, ["nodeA", "nodeB"])], nodes: [])
    }

    /// 无单一 now 且成员未变的 load-balance 组进入待评估清单。
    func testLoadBalanceGroupsToEvaluate() {
        let baseline = self.loadBalanceSnapshot(now: nil)
        let current = self.loadBalanceSnapshot(now: nil)
        XCTAssertEqual(FailoverCloseDecision.loadBalanceGroupsToEvaluate(baseline: baseline, current: current), ["LB"])

        // 有 now（部分内核会报固定节点）：不按 load-balance 评估。
        XCTAssertEqual(FailoverCloseDecision.loadBalanceGroupsToEvaluate(
            baseline: baseline, current: self.loadBalanceSnapshot(now: "nodeA")), [])
        // 成员变化：不评估。
        let changed = self.snapshot(groups: [("LB", "LoadBalance", nil, ["nodeA", "nodeB", "nodeC"])], nodes: [])
        XCTAssertEqual(FailoverCloseDecision.loadBalanceGroupsToEvaluate(baseline: baseline, current: changed), [])
    }

    /// load-balance 判定：活连接实际使用的成员中失效的才算（节点活着或有活连接才算）。
    func testLoadBalanceStaleMembersByLiveConnections() {
        let current = self.snapshot(
            groups: [("LB", "LoadBalance", nil, ["nodeA", "nodeB", "nodeC"])],
            nodes: [("nodeA", [0]), ("nodeB", [80]), ("nodeC", [0])])
        let routes = [
            ConnectionRoutesSnapshot.Route(id: "a", chains: ["nodeA", "LB", "GOOGLE"]),
            ConnectionRoutesSnapshot.Route(id: "b", chains: ["nodeB", "LB", "GOOGLE"]),
        ]
        // nodeA 有活连接且失效；nodeC 失效但无活连接；nodeB 活着。
        let candidate = FailoverCloseDecision.loadBalanceStaleMembersCandidate(
            group: "LB", members: ["nodeA", "nodeB", "nodeC"], routes: routes, current: current)
        XCTAssertEqual(candidate, .loadBalanceStaleMembers(group: "LB", deadMembers: ["nodeA"]))

        // 成员全部健康：无候选。
        let healthy = self.snapshot(
            groups: [("LB", "LoadBalance", nil, ["nodeA", "nodeB"])],
            nodes: [("nodeA", [80]), ("nodeB", [90])])
        XCTAssertNil(FailoverCloseDecision.loadBalanceStaleMembersCandidate(
            group: "LB", members: ["nodeA", "nodeB"], routes: routes, current: healthy))
    }

    /// 旧节点失效证据＝本轮该节点条目最新健康样本 0（响应内原始样本）。
    func testNodeDeadEvidence() {
        let current = self.snapshot(groups: [], nodes: [("dead", [1, 0]), ("alive", [1, 2]), ("nosample", [])])
        XCTAssertTrue(FailoverCloseDecision.isNodeDeadInCurrent("dead", current: current))
        XCTAssertFalse(FailoverCloseDecision.isNodeDeadInCurrent("alive", current: current))
        XCTAssertFalse(FailoverCloseDecision.isNodeDeadInCurrent("nosample", current: current))
        XCTAssertFalse(FailoverCloseDecision.isNodeDeadInCurrent("absent", current: current))
    }
}
