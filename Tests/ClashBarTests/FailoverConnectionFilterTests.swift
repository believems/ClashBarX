import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件F：受影响连接过滤——按 chains 相邻下级核对（嵌套组经被撤销下级进链同样命中），
/// 排除 Inner、自家探测连接与无关流量。
final class FailoverConnectionFilterTests: XCTestCase {
    private func route(
        id: String,
        chains: [String],
        type: String? = nil,
        sourcePort: Int? = nil,
        host: String? = nil) -> ConnectionRoutesSnapshot.Route
    {
        ConnectionRoutesSnapshot.Route(
            id: id,
            chains: chains,
            type: type,
            metadata: ConnectionMetadata(
                network: "tcp",
                sourceIP: sourcePort != nil ? "127.0.0.1" : nil,
                destinationIP: nil,
                host: host,
                sourcePort: sourcePort,
                type: type,
                destinationPort: 443,
                inboundName: sourcePort != nil ? "DEFAULT-MIXED" : nil))
    }

    private func probeKeys(port: Int) -> TunnelConnectionCorrelationKeys {
        TunnelConnectionCorrelationKeys(evidence: TunnelProbeEvidence(
            sourceAddress: "127.0.0.1",
            sourcePort: port,
            targetHost: "www.gstatic.com",
            targetPort: 443,
            network: "tcp"))
    }

    private let switched = FailoverCleanupCandidate.groupSwitched(
        group: "FB",
        oldSelection: "nodeA",
        newSelection: "nodeB")

    // MARK: - 换选清理

    /// 相邻下级正是被撤销选择才命中：leaf-first chains 下 FB 的下级是 nodeA。
    func testRevokedAdjacentMemberMatches() {
        let routes = [
            self.route(id: "old", chains: ["nodeA", "FB", "GOOGLE"]),
            self.route(id: "new", chains: ["nodeB", "FB", "GOOGLE"]),
            self.route(id: "other-group", chains: ["nodeA", "OTHER", "GOOGLE"]),
            self.route(id: "group-head", chains: ["FB", "GOOGLE"]),
        ]
        let ids = FailoverConnectionFilter.connectionIDs(routes: routes, candidate: self.switched, probeKeys: nil)
        XCTAssertEqual(ids, ["old"])
    }

    /// 被撤销选择本身是嵌套组：经它进链的连接同样命中（下级＝嵌套组名）。
    func testNestedRevokedSelectionMatches() {
        let routes = [
            self.route(id: "nested", chains: ["nodeX", "Sub", "FB", "GOOGLE"]),
            self.route(id: "direct", chains: ["nodeX", "FB", "GOOGLE"]),
        ]
        let nestedSwitched = FailoverCleanupCandidate.groupSwitched(
            group: "FB", oldSelection: "Sub", newSelection: "nodeA")
        XCTAssertEqual(
            FailoverConnectionFilter.connectionIDs(routes: routes, candidate: nestedSwitched, probeKeys: nil),
            ["nested"])
    }

    /// Inner 连接（内核内部流量）不清理。
    func testInnerConnectionsExcluded() {
        let routes = [self.route(id: "inner", chains: ["nodeA", "FB"], type: "Inner")]
        XCTAssertTrue(FailoverConnectionFilter.connectionIDs(
            routes: routes, candidate: self.switched, probeKeys: nil).isEmpty)
    }

    /// 自家隧道探测连接不清理（按源端口与目标唯一关联）。
    func testProbeConnectionsExcluded() {
        let routes = [
            self.route(id: "probe", chains: ["nodeA", "FB"], sourcePort: 55555, host: "www.gstatic.com"),
            self.route(id: "user", chains: ["nodeA", "FB"], sourcePort: 44444, host: "user.example.com"),
        ]
        let ids = FailoverConnectionFilter.connectionIDs(
            routes: routes, candidate: self.switched, probeKeys: self.probeKeys(port: 55555))
        XCTAssertEqual(ids, ["user"])
    }

    // MARK: - load-balance 清理

    /// load-balance：挂在失效成员上的连接命中，其余不动。
    func testLoadBalanceDeadMemberConnections() {
        let candidate = FailoverCleanupCandidate.loadBalanceStaleMembers(group: "LB", deadMembers: ["nodeA", "nodeC"])
        let routes = [
            self.route(id: "dead-a", chains: ["nodeA", "LB", "GOOGLE"]),
            self.route(id: "alive", chains: ["nodeB", "LB", "GOOGLE"]),
            self.route(id: "dead-c", chains: ["nodeC", "LB"]),
            self.route(id: "elsewhere", chains: ["nodeA", "OTHER", "GOOGLE"]),
        ]
        let ids = FailoverConnectionFilter.connectionIDs(routes: routes, candidate: candidate, probeKeys: nil)
        XCTAssertEqual(ids, ["dead-a", "dead-c"])
    }

    /// 探测连接在 load-balance 清理中同样排除。
    func testProbeExcludedInLoadBalanceCleanup() {
        let candidate = FailoverCleanupCandidate.loadBalanceStaleMembers(group: "LB", deadMembers: ["nodeA"])
        let routes = [
            self.route(id: "probe", chains: ["nodeA", "LB"], sourcePort: 55555, host: "www.gstatic.com"),
            self.route(id: "user", chains: ["nodeA", "LB"], sourcePort: 40000, host: "user.example.com"),
        ]
        let ids = FailoverConnectionFilter.connectionIDs(
            routes: routes, candidate: candidate, probeKeys: self.probeKeys(port: 55555))
        XCTAssertEqual(ids, ["user"])
    }

    // MARK: - 单元

    /// 评审 I5：地址键缺失（取不到可靠源地址）时按端口/目标核对（地址不参与）。
    func testProbeMatchWithoutAddressKey() {
        let keys = TunnelConnectionCorrelationKeys(evidence: TunnelProbeEvidence(
            sourceAddress: nil,
            sourcePort: 55555,
            targetHost: "www.gstatic.com",
            targetPort: 443,
            network: "tcp"))
        let probe = self.route(id: "p", chains: ["nodeA", "LB"], sourcePort: 55555, host: "www.gstatic.com")
        XCTAssertTrue(FailoverConnectionFilter.isProbeConnection(probe, keys: keys))
        let wrongPort = self.route(id: "q", chains: ["nodeA", "LB"], sourcePort: 55556, host: "www.gstatic.com")
        XCTAssertFalse(FailoverConnectionFilter.isProbeConnection(wrongPort, keys: keys))
    }

    func testIsOnRevokedPath() {
        let route = self.route(id: "r", chains: ["nodeA", "FB", "GOOGLE"])
        XCTAssertTrue(FailoverConnectionFilter.isOnRevokedPath(route, group: "FB", revokedSelection: "nodeA"))
        XCTAssertFalse(FailoverConnectionFilter.isOnRevokedPath(route, group: "FB", revokedSelection: "nodeB"))
        XCTAssertFalse(FailoverConnectionFilter.isOnRevokedPath(route, group: "GOOGLE", revokedSelection: "nodeA"))
        let missing = self.route(id: "m", chains: ["GOOGLE"])
        XCTAssertFalse(FailoverConnectionFilter.isOnRevokedPath(missing, group: "FB", revokedSelection: "nodeA"))
    }

    func testIsProbeConnection() {
        let keys = self.probeKeys(port: 55555)
        let matching = self.route(id: "p", chains: [], sourcePort: 55555, host: "www.gstatic.com")
        XCTAssertTrue(FailoverConnectionFilter.isProbeConnection(matching, keys: keys))
        let wrongPort = self.route(id: "p1", chains: [], sourcePort: 55556, host: "www.gstatic.com")
        XCTAssertFalse(FailoverConnectionFilter.isProbeConnection(wrongPort, keys: keys))
        let wrongHost = self.route(id: "p2", chains: [], sourcePort: 55555, host: "other.example.com")
        XCTAssertFalse(FailoverConnectionFilter.isProbeConnection(wrongHost, keys: keys))
        let noMetadata = ConnectionRoutesSnapshot.Route(id: "p3", chains: [])
        XCTAssertFalse(FailoverConnectionFilter.isProbeConnection(noMetadata, keys: keys))
    }
}
