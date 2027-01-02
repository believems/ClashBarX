import Foundation
import XCTest
@testable import ClashBar

private typealias Fixture = RegionLockLinkGraphFixture

/// v1.5 件L L2.3c2（CORE_UPGRADE_SPEC 件L L2.3）：链路图纯逻辑测试——行模型装配
/// （目录顺序与账本拼接、未核验／过期不得显示已核验、地址族三态）、通用组状态、
/// 改锁选项与草稿、账本未知原因、报告文本与行高估算常量（夹具见
/// RegionLockLinkGraphTestSupport；复验 Minor-3 拆分自原单文件测试类，断言原样平移）。
@MainActor
final class RegionLockLinkGraphTests: XCTestCase {
    // MARK: - 行模型装配（纯逻辑）

    func testRowsFollowCatalogOrderAndJoinLedger() {
        let catalog = Fixture.makeCatalog()
        let candidates = Fixture.subtreeTargets(catalog)
        XCTAssertEqual(candidates.map(\.name), ["节点甲", "节点乙"])
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                Fixture.makeRecord(identity: candidates[1].identity, status: .unknown, unknownReason: "timedOut"),
                Fixture.makeRecord(identity: candidates[0].identity),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(rows.map(\.displayName), ["节点甲", "节点乙"], "行序按目录顺序，不按账本顺序")
        XCTAssertEqual(rows.map(\.identity), candidates.map(\.identity))
        XCTAssertEqual(rows[0].status, .qualified)
        XCTAssertEqual(rows[0].measuredCountry, "US")
        XCTAssertEqual(rows[0].expectedCountry, "US", "期望与实测分列")
        XCTAssertEqual(rows[1].status, .unknown)
        XCTAssertEqual(rows[1].unknownReason, "timedOut")
        XCTAssertTrue(rows[0].isVerified)
        XCTAssertFalse(rows[1].isVerified, "未知不是已核验")
    }

    func testUnverifiedAndExpiredRowsNeverShownAsVerified() {
        let catalog = Fixture.makeCatalog()
        let candidates = Fixture.subtreeTargets(catalog)
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                // 节点甲：无记录（未核验）；节点乙：记录已到期。
                Fixture.makeRecord(
                    identity: candidates[1].identity,
                    sampledAt: Date(timeIntervalSince1970: 1_799_990_000),
                    validUntil: Date(timeIntervalSince1970: 1_800_000_000)),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertNil(rows[0].status, "无账本记录＝未核验，不得伪装成任何已核验状态")
        XCTAssertFalse(rows[0].isVerified)
        XCTAssertNil(rows[0].sampledAt)
        XCTAssertEqual(rows[0].addressFamily, .unknown)
        XCTAssertFalse(rows[1].isRecordUsable, "到期记录不可沿用")
        XCTAssertFalse(rows[1].isVerified)
        XCTAssertEqual(rows[1].status, .qualified, "原始状态如实保留，展示侧按过期标注")
    }

    func testAddressFamilyStates() {
        let catalog = Fixture.makeCatalog()
        let candidates = Fixture.subtreeTargets(catalog)
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                Fixture.makeRecord(identity: candidates[0].identity, ipv4Only: true),
                Fixture.makeRecord(identity: candidates[1].identity, status: .unknown),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(rows[0].addressFamily, .ipv4Only, "关闭 IPv6 验证只显示仅 IPv4")
        XCTAssertEqual(rows[1].addressFamily, .unknown, "未知状态不冒充双栈")
        let dualRows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [Fixture.makeRecord(identity: candidates[0].identity)],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(dualRows[0].addressFamily, .dualStack)
    }

    func testSubtreeRowsIncludeNestedGroupCandidates() {
        let yaml = """
        proxies:
          - {name: 节点甲, type: socks5, server: 10.9.0.1, port: 1080}
          - {name: 节点乙, type: socks5, server: 10.9.0.2, port: 1080}
        proxy-groups:
          - name: 锁定组
            type: select
            proxies: [地区]
          - name: 地区
            type: select
            proxies: [子组, 节点乙]
          - name: 子组
            type: select
            proxies: [节点甲]
        rules:
          - MATCH,锁定组
        """
        let catalog = RegionCandidateResolver.resolve(configID: "cfg", yaml: yaml, providers: [:])
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "地区", catalog: catalog, records: [], expectedCountry: "US", now: Date())
        XCTAssertEqual(rows.map(\.displayName), ["节点甲", "节点乙"], "子树候选按目录顺序展开")
    }

    // MARK: - 通用组与改锁选项（纯逻辑）

    func testGeneralGroupRowsCoverStatesAndManualTarget() {
        let note = RegionRestrictionNote(
            lockedGroup: "国外AI",
            lockedOption: "美国",
            lockedCountry: "US",
            rejected: false,
            rejectReason: nil,
            originalOptions: ["美国", "日本", "空池地区"],
            replacements: [],
            generalGroups: [
                .init(
                    group: "收窄组",
                    manualTarget: "节点甲",
                    sameCountryPathAvailable: true,
                    blocked: false,
                    excluded: false,
                    narrowed: true,
                    narrowedBranchName: "收窄组-受限"),
                .init(
                    group: "未同国组",
                    manualTarget: "节点乙",
                    sameCountryPathAvailable: false,
                    blocked: false,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "阻断组",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: true,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "豁免组",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: true,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "保留组",
                    manualTarget: "节点丙",
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
            ],
            conflicts: [
                .init(
                    group: "收窄组",
                    manualTarget: "节点丁",
                    lockedTarget: "美国",
                    reason: "targetRemovedByRestriction"),
            ],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [],
            inlineProviderName: "inline",
            storeSelectedDisabled: true,
            nameMapping: [:])
        let hints = [RegionLockHint(kind: .manualTargetUnavailable, group: "收窄组", detail: "节点丁")]
        let rows = RegionLockLinkGraphAssembler.generalGroupRows(note: note, hints: hints)
        XCTAssertEqual(rows.map(\.group), ["收窄组", "未同国组", "阻断组", "豁免组", "保留组"])
        XCTAssertEqual(rows[0].state, .manualTargetUnavailable, "手选目标被剔除优先呈现")
        XCTAssertEqual(rows[0].manualTarget, "节点甲")
        XCTAssertEqual(rows[1].state, .notSameCountry)
        XCTAssertEqual(rows[2].state, .blocked)
        XCTAssertEqual(rows[3].state, .excluded)
        XCTAssertEqual(rows[4].state, .kept)
        XCTAssertTrue(RegionLockLinkGraphAssembler.generalGroupRows(note: nil, hints: []).isEmpty)
    }

    func testChangeLockOptionsEmptyPoolNotSelectable() {
        let catalog = Fixture.makeCatalog()
        let table = RegionCountryTable(regions: ["美国": "US", "日本": "JP"])
        let options = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["美国", "日本", "空池地区"],
            catalog: catalog,
            lockedOption: "美国",
            countryTable: table)
        XCTAssertEqual(options.map(\.option), ["美国", "日本", "空池地区"])
        XCTAssertEqual(options.map(\.candidateCount), [2, 1, 0] as [Int?])
        XCTAssertEqual(options.map(\.country), ["US", "JP", nil] as [String?])
        XCTAssertTrue(options[0].isCurrent)
        XCTAssertTrue(options[0].isSelectable)
        XCTAssertTrue(options[1].isSelectable)
        XCTAssertFalse(options[2].isSelectable, "空池地区不可新选")
        // 已锁地区变空仍可查看（在列），只是不可作为新目标重复确认。
        let emptyLocked = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["空池地区"],
            catalog: catalog,
            lockedOption: "空池地区",
            countryTable: table)
        XCTAssertEqual(emptyLocked.count, 1, "已锁地区变空仍可查看")
        XCTAssertTrue(emptyLocked[0].isCurrent)
        XCTAssertFalse(emptyLocked[0].isSelectable)
        // 无国家建议的选项不可确认（须手选国家，属系统页能力）。
        let noCountry = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["美国"], catalog: catalog, lockedOption: "", countryTable: nil)
        XCTAssertFalse(noCountry[0].isSelectable)
    }

    /// 协同评审次要修正3：改锁候选数区分「目录不可判定」（nil）与「空池」（0）——
    /// 两者均不可选；label 分别标注对应原因，目录不可判定不冒充空池。
    func testChangeLockOptionLabelDistinguishesUndeterminableFromEmptyPool() {
        let table = RegionCountryTable(regions: ["美国": "US"])
        let keyEcho: (String) -> String = { $0 }
        // 目录不可判定（catalog 为 nil）：候选数为 nil（不是 0），不可选，label 标注无法判定。
        let undeterminable = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["美国"], catalog: nil, lockedOption: "", countryTable: table)
        XCTAssertNil(undeterminable[0].candidateCount, "目录不可判定：候选数为 nil 而非 0")
        XCTAssertFalse(undeterminable[0].isSelectable, "目录不可判定不可新选")
        let undeterminableLabel = RegionLockLinkGraphText.changeOptionLabel(undeterminable[0], t: keyEcho)
        XCTAssertTrue(undeterminableLabel.contains("ui.regionlock.linkgraph.change.undeterminable"))
        XCTAssertFalse(undeterminableLabel.contains("ui.regionlock.linkgraph.change.empty_pool"))
        // 目录在但空池（计数 0）：label 标注空池，不冒充无法判定。
        let emptyPool = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["空池地区"], catalog: Fixture.makeCatalog(), lockedOption: "", countryTable: table)
        XCTAssertEqual(emptyPool[0].candidateCount, 0)
        XCTAssertFalse(emptyPool[0].isSelectable, "空池不可新选")
        let emptyPoolLabel = RegionLockLinkGraphText.changeOptionLabel(emptyPool[0], t: keyEcho)
        XCTAssertTrue(emptyPoolLabel.contains("ui.regionlock.linkgraph.change.empty_pool"))
        XCTAssertFalse(emptyPoolLabel.contains("ui.regionlock.linkgraph.change.undeterminable"))
        // 候选数 >0 但无国家建议（第三分支）：label 标注国家未知，不冒充前两种不可选原因。
        let noCountry = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["日本"], catalog: Fixture.makeCatalog(), lockedOption: "", countryTable: table)
        XCTAssertEqual(noCountry[0].candidateCount, 1)
        XCTAssertFalse(noCountry[0].isSelectable, "无国家建议不可新选")
        let noCountryLabel = RegionLockLinkGraphText.changeOptionLabel(noCountry[0], t: keyEcho)
        XCTAssertTrue(noCountryLabel.contains("ui.regionlock.linkgraph.change.no_country"))
        XCTAssertFalse(noCountryLabel.contains("ui.regionlock.linkgraph.change.undeterminable"))
        XCTAssertFalse(noCountryLabel.contains("ui.regionlock.linkgraph.change.empty_pool"))
    }

    /// 选项级不可判定：提供者本地缓存缺失的地区（目录在）候选数 nil，label 标注
    /// 目录不可判定、不冒充空池——与「目录整体不可得」的 nil 同一口径。
    func testChangeLockOptionsUndeterminableProviderGroupCountsNil() throws {
        let workingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workingDirectory) }
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: remote-miss.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [缓存缺失地区, 空池地区]
          - name: 缓存缺失地区
            type: fallback
            use: [link1]
          - name: 空池地区
            type: select
            proxies: []
        """
        let catalog = RegionCandidateResolver.resolve(
            configID: "cfg-linkgraph-remote-miss",
            yaml: yaml,
            providers: RegionProviderContentLoader.load(yaml: yaml, workingDirectory: workingDirectory))
        let options = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["缓存缺失地区", "空池地区"],
            catalog: catalog,
            lockedOption: "",
            countryTable: RegionCountryTable(regions: ["缓存缺失地区": "US", "空池地区": "JP"]))

        XCTAssertEqual(options.map(\.candidateCount), [nil, 0] as [Int?], "不可判定 nil 与空池 0 分列")
        XCTAssertFalse(options[0].isSelectable, "不可判定不可新选")
        XCTAssertFalse(options[1].isSelectable, "空池不可新选")
        let label = RegionLockLinkGraphText.changeOptionLabel(options[0], t: { $0 })
        XCTAssertTrue(label.contains("ui.regionlock.linkgraph.change.undeterminable"), "label 标注目录不可判定")
        XCTAssertFalse(label.contains("ui.regionlock.linkgraph.change.empty_pool"), "不冒充空池")
    }

    func testChangeLockDraftConfirmability() {
        let draft = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "日本", newCountry: "JP", isSelectable: true)
        XCTAssertTrue(draft.isConfirmable)
        let emptyPool = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "空池地区", newCountry: "", isSelectable: false)
        XCTAssertFalse(emptyPool.isConfirmable, "空池不可确认")
        let sameTarget = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "美国", newCountry: "US", isSelectable: true)
        XCTAssertFalse(sameTarget.isConfirmable, "与当前目标相同无需改锁")
    }

    // MARK: - 未知原因

    func testUnknownReasonRawValueExtraction() {
        let qualified = RegionNodeProbeOutcome(
            nodeName: "节点甲",
            identity: "id-a",
            status: .qualified,
            ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: nil,
            sampledAt: Date(),
            port: nil)
        XCTAssertNil(qualified.unknownReasonRawValue)
        let unknown = RegionNodeProbeOutcome(
            nodeName: "节点乙",
            identity: "id-b",
            status: .unknown,
            ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(.rateLimited)),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .unknown(.timedOut)),
            sampledAt: Date(),
            port: nil)
        XCTAssertEqual(unknown.unknownReasonRawValue, "rateLimited", "取首个未知证据原因")
        let deviated = RegionNodeProbeOutcome(
            nodeName: "节点丙",
            identity: "id-c",
            status: .unqualified,
            ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .differentCountry(country: "JP")),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .unknown(.timedOut)),
            sampledAt: Date(),
            port: nil)
        XCTAssertNil(deviated.unknownReasonRawValue, "非未知状态不落未知原因")
    }

    func testRecordDecodesMissingUnknownReasonAsNil() throws {
        let legacy = """
        {"schemaVersion":1,"identity":"id-a","country":"US","status":"qualified","ipv4Only":false,
         "sampledAt":"2027-01-01T00:00:00Z","validUntil":"2027-01-01T06:00:00Z","portHint":17920,
         "policyFingerprint":"fp"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(RegionAdmissionRecord.self, from: Data(legacy.utf8))
        XCTAssertNil(record.unknownReason, "旧记录缺字段视为 nil")
        let entry = RegionAdmissionEntry(
            identity: "id-a",
            country: "US",
            status: .qualified,
            ipv4Only: false,
            sampledAt: Date(),
            validUntil: nil,
            portHint: nil,
            policyFingerprint: nil)
        XCTAssertNil(entry.unknownReason, "既有构造点缺省 nil 保持兼容")
    }

    func testUnknownReasonDisplayText() throws {
        let table = try Fixture.zhLocalizationTable()
        let t: (String) -> String = { table[$0] ?? $0 }
        XCTAssertEqual(
            RegionLockLinkGraphText.unknownReasonText("timedOut", t: t),
            table["ui.regionlock.linkgraph.unknown_reason.timed_out"])
        XCTAssertNil(RegionLockLinkGraphText.unknownReasonText(nil, t: t))
        XCTAssertEqual(
            RegionLockLinkGraphText.unknownReasonText("notAReason", t: t),
            table["ui.regionlock.linkgraph.unknown_reason.generic"],
            "无法识别的原因回退通用未知文案")
    }

    // MARK: - 报告文本（纯函数）

    func testReportTextMarksUnverifiedNodesHonestly() throws {
        let table = try Fixture.zhLocalizationTable()
        let t = Fixture.fileBackedT(table)
        let row = RegionLockLinkGraphRow(
            identity: "id-x",
            displayName: "节点甲",
            provider: nil,
            status: nil,
            isRecordUsable: false,
            measuredCountry: nil,
            expectedCountry: "US",
            addressFamily: .unknown,
            sampledAt: nil,
            validUntil: nil,
            unknownReason: nil)
        let model = RegionLockLinkGraphModel(
            phase: .pendingVerification,
            lockedGroup: "国外AI",
            lockedOption: "美国",
            expectedCountry: "US",
            measuredCountries: [],
            progress: nil,
            lastVerifiedAt: nil,
            nextRecheckAt: nil,
            blockedReason: nil,
            driftPendingConfirmation: false,
            drifts: [],
            rows: [row],
            generalGroups: [],
            options: [],
            isRemoteTarget: false,
            isProbeInFlight: false)
        let text = RegionLockLinkGraphReportBuilder.text(
            model: model, machineName: "测试机", timestamp: "2027-01-02 10:00:00", t: t)
        XCTAssertTrue(text.contains("测试机"))
        XCTAssertTrue(text.contains("2027-01-02 10:00:00"))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.unverified", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.report.not_verified", [])))
        XCTAssertFalse(
            text.contains(t("ui.regionlock.linkgraph.status.qualified", [])),
            "未核验节点不得在报告中显示成合格")
    }

    // MARK: - 节点区行高估算（复验 Important-2）

    /// 行高估算须覆盖最坏情况行（纵向 padding 8＋标题 HStack 24（重测按钮 minHeight
    /// 主导）＋行距 2＋en 明细 3 行×行高 14），否则小行数会被裁切。
    func testNodeRowHeightEstimateCoversWorstCaseRow() {
        let worstCase: CGFloat = 8 + 24 + 2 + 3 * 14
        XCTAssertGreaterThanOrEqual(
            RegionLockLinkGraphView.rowHeightEstimate,
            worstCase,
            "行高估算不足会在小行数时裁切行内容")
    }
}
