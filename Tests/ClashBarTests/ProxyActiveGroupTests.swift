import XCTest
@testable import ClashBar

final class ProxyActiveGroupTests: XCTestCase {
    private func group(_ name: String, now: String? = nil, hidden: Bool? = nil) -> ProxyGroup {
        ProxyGroup(name: name, now: now, all: ["节点A", "节点B"], hidden: hidden)
    }

    func testDrillsThroughNestedGroupsToLeafParent() {
        let groups = [
            group("选择", now: "香港"),
            group("香港", now: "香港 aw2"),
        ]

        XCTAssertEqual(
            ProxyActiveGroupResolver.activeGroupChain(entry: "选择", groups: groups),
            ["选择", "香港"])
    }

    func testTopGroupSelectingNodeDirectly() {
        let groups = [
            group("选择", now: "香港 aw2"),
        ]

        XCTAssertEqual(
            ProxyActiveGroupResolver.activeGroupChain(entry: "选择", groups: groups),
            ["选择"])
    }

    func testHiddenLeafGroupKeepsVisibleAncestorInChain() {
        let groups = [
            group("代理连接", now: "最低延迟"),
            group("最低延迟", now: "节点A", hidden: true),
        ]

        let chain = ProxyActiveGroupResolver.activeGroupChain(entry: "代理连接", groups: groups)
        XCTAssertEqual(chain, ["代理连接", "最低延迟"])

        let visibleNames = Set(groups.filter { $0.hidden != true }.map(\.name))
        XCTAssertEqual(chain.last(where: { visibleNames.contains($0) }), "代理连接")
    }

    func testEntryNotAGroupYieldsNoChain() {
        let groups = [
            group("选择", now: "香港 aw2"),
        ]

        XCTAssertTrue(ProxyActiveGroupResolver.activeGroupChain(entry: "DIRECT", groups: groups).isEmpty)
        XCTAssertTrue(ProxyActiveGroupResolver.activeGroupChain(entry: nil, groups: groups).isEmpty)
        XCTAssertTrue(ProxyActiveGroupResolver.activeGroupChain(entry: "", groups: groups).isEmpty)
    }

    func testGroupWithoutSelectionTerminatesAtItself() {
        let groups = [
            group("选择"),
        ]

        XCTAssertEqual(
            ProxyActiveGroupResolver.activeGroupChain(entry: "选择", groups: groups),
            ["选择"])
    }

    func testChainThroughLoadBalanceGroupWithoutNow() {
        let groups = [
            group("代理连接", now: "下载轮询"),
            group("下载轮询"),
        ]

        XCTAssertEqual(
            ProxyActiveGroupResolver.activeGroupChain(entry: "代理连接", groups: groups),
            ["代理连接", "下载轮询"])
    }

    func testCircularReferencesTerminate() {
        let groups = [
            group("甲", now: "乙"),
            group("乙", now: "甲"),
        ]

        XCTAssertTrue(ProxyActiveGroupResolver.activeGroupChain(entry: "甲", groups: groups).isEmpty)
    }

    func testActiveGroupEntryInGlobalMode() {
        XCTAssertEqual(ProxyActiveGroupResolver.activeGroupEntry(mode: .global, ruleItems: []), "GLOBAL")
    }

    func testActiveGroupEntryPicksLastMatchRule() {
        let rules = [
            RuleItem(type: "DOMAIN-SUFFIX", payload: "a.com", proxy: "直接"),
            RuleItem(type: "Match", payload: nil, proxy: "代理连接"),
        ]

        XCTAssertEqual(ProxyActiveGroupResolver.activeGroupEntry(mode: .rule, ruleItems: rules), "代理连接")
    }

    func testActiveGroupEntryToleratesCaseAndPadding() {
        let rules = [RuleItem(type: " final ", payload: nil, proxy: "兜底")]

        XCTAssertEqual(ProxyActiveGroupResolver.activeGroupEntry(mode: .rule, ruleItems: rules), "兜底")
    }

    func testActiveGroupEntryWithoutMatchOrFinal() {
        let rules = [RuleItem(type: "DOMAIN", payload: "a.com", proxy: "直接")]

        XCTAssertNil(ProxyActiveGroupResolver.activeGroupEntry(mode: .rule, ruleItems: rules))
        XCTAssertNil(ProxyActiveGroupResolver.activeGroupEntry(mode: .rule, ruleItems: []))
    }

    func testEmptyGroupListYieldsNoChain() {
        XCTAssertTrue(ProxyActiveGroupResolver.activeGroupChain(entry: "选择", groups: []).isEmpty)
    }
}
