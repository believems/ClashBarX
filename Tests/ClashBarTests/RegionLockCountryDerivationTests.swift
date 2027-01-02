import Foundation
import XCTest
@testable import ClashBar

private typealias Fixture = RegionLockLinkGraphFixture

/// 期望国家三态推导契约（设计稿 §3.5）：组名优先、节点名兜底；候选唯一才计入，
/// 占比达门槛（随包数据，缺省 80%）且唯一最高才采纳；保留候选变体、宁漏勿错形态
/// 约束、按 identity 去重、目录缺失与同一遍历计数口径。
@MainActor
final class RegionLockCountryDerivationTests: XCTestCase {
    private func liveTable() throws -> RegionCountryTable {
        try XCTUnwrap(RegionCountryTable.load())
    }

    private func makeCatalog(
        nodes: [String: [RegionNodeCandidate]], members: [RegionMemberRef]) -> RegionCandidateCatalog
    {
        let group = RegionGroupResolution(
            name: "混合地区", type: "select", members: members,
            isDeterminable: true, undeterminableReasons: [])
        return RegionCandidateCatalog(groups: ["混合地区": group], nodes: nodes, issues: [])
    }

    private func node(_ name: String, _ identity: String) -> RegionNodeCandidate {
        RegionNodeCandidate(name: name, identity: identity, provider: nil, payload: [:])
    }

    // MARK: - 组名推导

    func testGroupNameDerivationThreeStates() throws {
        let table = try self.liveTable()
        XCTAssertEqual(table.countrySuggestion(forOption: "美国AI"), .derived(code: "US"))
        XCTAssertEqual(table.countrySuggestion(forOption: "美国/日本"), .ambiguous(codes: ["JP", "US"]))
        XCTAssertEqual(table.countrySuggestion(forOption: "AI-Pool"), .unresolved)
    }

    func testGroupAmbiguousNodesConsistent() throws {
        let table = try self.liveTable()
        let names = Array(repeating: "🇯🇵 东京", count: 5)
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "美国/日本", nodeNames: names, table: table),
            .derived(code: "JP"))
    }

    // MARK: - 占比门槛

    func testRatioExactlyAtThreshold() throws {
        let table = try self.liveTable()
        let names = Array(repeating: "🇺🇸 US", count: 4) + ["🇯🇵 东京"]
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: table),
            .derived(code: "US"), "4/5 恰达 80% 且唯一最高")
    }

    func testRatioBelowThreshold() throws {
        let table = try self.liveTable()
        let names = Array(repeating: "🇺🇸 US", count: 11) + Array(repeating: "🇯🇵 东京", count: 3)
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: table),
            .ambiguous(codes: ["US", "JP"]), "11/14 低于门槛，列表首位 US")
    }

    func testThresholdTakenFromData() throws {
        let table = try self.liveTable()
        let strict = RegionCountryTable(regions: table.regions, nodeCountryAdoptionRatio: 0.9)
        let names = Array(repeating: "🇺🇸 US", count: 4) + ["🇯🇵 东京"]
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: strict),
            .ambiguous(codes: ["US", "JP"]), "门槛 0.9 时 4/5 不采纳")
        XCTAssertEqual(table.nodeCountryAdoptionRatio, 0.8, "随包缺省 0.8")
        XCTAssertEqual(table.thresholdPercent, 80)
        // 区间外的值按缺省处理（装载解码层）。
        for invalid in ["1.5", "0", "-0.2"] {
            let json = "{\"schemaVersion\":1,\"nodeCountryAdoptionRatio\":\(invalid),\"regions\":{\"美国\":\"US\"}}"
            let loaded = try XCTUnwrap(RegionCountryTable.loaded(from: Data(json.utf8)))
            XCTAssertEqual(loaded.nodeCountryAdoptionRatio, 0.8, "区间外 \(invalid) 按缺省")
        }
    }

    func testTiedTopIsAmbiguous() throws {
        let table = try self.liveTable()
        let names = Array(repeating: "🇺🇸 US", count: 4) + Array(repeating: "🇯🇵 东京", count: 4)
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: table),
            .ambiguous(codes: ["JP", "US"]), "并列最高按代码升序")
    }

    // MARK: - 计入与否

    func testAllUncountedIsUnresolved() throws {
        let table = try self.liveTable()
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: ["专线", "Plus"], table: table),
            .unresolved)
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: ["美国/日本", "美国/日本"], table: table),
            .unresolved, "全部多国候选不计入")
    }

    func testMultiCountryCandidatesNotCounted() throws {
        let table = try self.liveTable()
        let names = ["🇺🇸 US", "🇺🇸 US", "🇺🇸 US", "美国/日本", "专线", "Plus"]
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: table),
            .derived(code: "US"), "3/3 计入候选唯一指向 US")
        let fewer = ["🇺🇸 US", "🇺🇸 US", "美国/日本", "专线", "Plus"]
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: fewer, table: table),
            .derived(code: "US"), "多国候选既不计分子也不计分母")
    }

    func testSingleIdentifiableCandidate() throws {
        let table = try self.liveTable()
        let names = Array(repeating: "专线", count: 9) + ["🇸🇬 狮城"]
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "专线", nodeNames: names, table: table),
            .derived(code: "SG"), "不可识别不计入分母")
    }

    // MARK: - 宁漏勿错与保留候选

    func testPreferOmissionOverError() throws {
        let table = try self.liveTable()
        // 形态约束作用于词边界 token：全小写独立两位码 token（含与数字分写）不采信。
        for name in ["cn 01", "Plus", "in 01", "Do It", "Check In"] {
            XCTAssertTrue(table.candidateCountries(forName: name).isEmpty, "\(name) 不计入任何国家")
        }
        XCTAssertEqual(table.candidateCountries(forName: "CN 01"), ["CN"])
        XCTAssertEqual(table.candidateCountries(forName: "US01"), ["US"])
        XCTAssertEqual(table.candidateCountries(forName: "🇨🇳 上海"), ["CN"])
        // 整名精确匹配层不受形态约束限制：整名「in」命中随包键 in→IN（与 token 形态区分）。
        XCTAssertEqual(table.candidateCountries(forName: "in"), ["IN"])
    }

    func testCandidatePreservingVariant() throws {
        let table = try self.liveTable()
        XCTAssertEqual(table.candidateCountries(forName: "🇺🇸 美国"), ["US"], "旗帜层")
        XCTAssertEqual(table.candidateCountries(forName: "美国"), ["US"], "整名精确")
        XCTAssertEqual(Set(table.candidateCountries(forName: "美国/日本")), Set(["US", "JP"]))
        XCTAssertEqual(Set(table.candidateCountries(forName: "US 日本")), Set(["US", "JP"]), "两层合并不短路")
        XCTAssertEqual(table.candidateCountries(forName: "印度尼西亚"), ["ID"], "最长匹配吸收")
        XCTAssertEqual(table.candidateCountries(forName: "AI-Pool"), [])
        XCTAssertNil(table.suggestedCountryCode(forOption: "US 日本"), "合并判歧义")
    }

    // MARK: - 目录与去重

    func testNoCandidatesUnresolved() throws {
        let table = try self.liveTable()
        let catalog = Fixture.makeCatalog()
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "空池地区", catalog: catalog, table: table),
            .unresolved)
        XCTAssertEqual(
            RegionLockProbeTargetCollector.subtreeCandidates(option: "空池地区", catalog: catalog).candidateCount, 0)
    }

    func testDedupByIdentity() throws {
        let table = try self.liveTable()
        // 同名不同 identity 各计一次：2 US + 2 JP → 2/4 歧义。
        let distinct = self.makeCatalog(
            nodes: [
                "🇺🇸 US": [self.node("🇺🇸 US", "id1"), self.node("🇺🇸 US", "id2")],
                "🇯🇵 东京": [self.node("🇯🇵 东京", "id3"), self.node("🇯🇵 东京", "id4")],
            ],
            members: [.node(name: "🇺🇸 US", identity: "id1"), .node(name: "🇯🇵 东京", identity: "id3")])
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "混合地区", catalog: distinct, table: table),
            .ambiguous(codes: ["JP", "US"]))
        // 同名同 identity 只计一次：1/1 → derived。
        let same = self.makeCatalog(
            nodes: ["🇺🇸 US": [self.node("🇺🇸 US", "id1"), self.node("🇺🇸 US", "id1")]],
            members: [.node(name: "🇺🇸 US", identity: "id1")])
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "混合地区", catalog: same, table: table),
            .derived(code: "US"))
        XCTAssertEqual(
            RegionLockProbeTargetCollector.subtreeCandidates(option: "混合地区", catalog: same).nodeNames,
            ["🇺🇸 US"], "去重集合只计一次")
    }

    func testCatalogMissing() throws {
        let table = try self.liveTable()
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "AI-Pool", catalog: nil, table: table), .unresolved)
        XCTAssertEqual(
            RegionLockCountryDerivation.suggest(option: "美国AI", catalog: nil, table: table),
            .derived(code: "US"), "组名可推导即返回，不读目录")
    }

    func testSubtreeCountMatchesCandidateCount() {
        let catalog = Fixture.makeCatalog()
        for option in ["美国", "日本", "空池地区"] {
            XCTAssertEqual(
                RegionLockProbeTargetCollector.subtreeCandidates(option: option, catalog: catalog).candidateCount,
                RegionLockProbeTargetCollector.candidateCount(option: option, catalog: catalog),
                "同一遍历计数一致：\(option)")
        }
        // 不可判定夹具：含不可判定组且无候选 → nil。
        let undeterminable = RegionCandidateCatalog(
            groups: ["不可判定": RegionGroupResolution(
                name: "不可判定", type: "select", members: [],
                isDeterminable: false, undeterminableReasons: ["test"])],
            nodes: [:], issues: [])
        XCTAssertNil(RegionLockProbeTargetCollector.subtreeCandidates(option: "不可判定", catalog: undeterminable)
            .candidateCount)
        XCTAssertEqual(
            RegionLockProbeTargetCollector.subtreeCandidates(option: "不可判定", catalog: undeterminable).candidateCount,
            RegionLockProbeTargetCollector.candidateCount(option: "不可判定", catalog: undeterminable))
    }
}
