import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L2.2 第 6 条：准入账本——作用域隔离、字段不含原始 IP 与凭据、
/// 到期／身份不符／时钟倒退作废、有效期上限（复核周期为上限，仅手动沿用 D13 上限）、
/// 端口提示、损坏与写入失败降级（参照 ManualSelectionStore 口径）。
@MainActor
final class RegionAdmissionStoreTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func setUp() {
        super.setUp()
        self.home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        super.tearDown()
    }

    private func makeStore() -> RegionAdmissionStore {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        return RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
    }

    private func makeEntry(
        identity: String = "identity-A",
        country: String? = "US",
        status: RegionAdmissionStatus = .qualified,
        ipv4Only: Bool = false,
        sampledAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
        validUntil: Date? = Date(timeIntervalSince1970: 1_800_021_600),
        portHint: Int? = 17920,
        policyFingerprint: String? = "a1b2c3d4e5f6") -> RegionAdmissionEntry
    {
        RegionAdmissionEntry(
            identity: identity,
            country: country,
            status: status,
            ipv4Only: ipv4Only,
            sampledAt: sampledAt,
            validUntil: validUntil,
            portHint: portHint,
            policyFingerprint: policyFingerprint)
    }

    // MARK: - 持久化与隔离

    func testRecordsPersistAcrossStoreInstances() {
        let first = self.makeStore()
        first.record(configID: "/tmp/config.yaml", group: "国外AI", entry: self.makeEntry())
        let reloaded = self.makeStore()
        let record = reloaded.effectiveRecord(
            configID: "/tmp/config.yaml",
            group: "国外AI",
            identity: "identity-A",
            now: Date(timeIntervalSince1970: 1_800_010_000))
        XCTAssertEqual(record?.status, .qualified)
        XCTAssertEqual(record?.country, "US")
        XCTAssertEqual(record?.portHint, 17920)
    }

    /// 作用域隔离：配置稳定 ID 与锁定组共同构成作用域。
    func testScopeIsolationByConfigAndGroup() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G1", entry: self.makeEntry(identity: "id-1"))
        store.record(configID: "/tmp/b.yaml", group: "G1", entry: self.makeEntry(identity: "id-2"))
        store.record(configID: "/tmp/a.yaml", group: "G2", entry: self.makeEntry(identity: "id-3"))
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        XCTAssertNotNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G1", identity: "id-1", now: now))
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/b.yaml", group: "G1", identity: "id-1", now: now))
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G2", identity: "id-1", now: now))
    }

    /// 账本文件不含原始 IP、探测凭据与跳转 URL（字段层面即无此三者）。
    func testSerializedJSONContainsNoIPOrCredentialsOrRedirectURLs() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try directories.bootstrapDirectories()
        let store = RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
        store.record(
            configID: "/tmp/a.yaml",
            group: "国外AI",
            entry: RegionAdmissionEntry(
                identity: "sha256-node-fingerprint",
                country: "US",
                status: .qualified,
                ipv4Only: false,
                sampledAt: Date(timeIntervalSince1970: 1_800_000_000),
                validUntil: Date(timeIntervalSince1970: 1_800_021_600),
                portHint: 17921,
                policyFingerprint: "feedface"))
        let text = try String(contentsOf: store.fileURL, encoding: .utf8)
        XCTAssertTrue(text.contains("sha256-node-fingerprint"))
        XCTAssertTrue(text.contains("17921"))
        XCTAssertTrue(text.contains("qualified"))
        XCTAssertFalse(text.contains("8.8.8.8"))
        XCTAssertFalse(text.contains("password"))
        XCTAssertFalse(text.contains("username"))
        XCTAssertFalse(text.contains("proxyAuthorization"))
        XCTAssertFalse(text.contains("http"))
    }

    // MARK: - 作废规则

    /// 到期不得沿用陈旧合格结论。
    func testExpiryInvalidatesQualifiedRecord() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry())
        // now > validUntil → 须重新验证。
        XCTAssertNil(store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "identity-A",
            now: Date(timeIntervalSince1970: 1_800_021_601)))
        // 有效期内可用。
        XCTAssertNotNil(store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "identity-A",
            now: Date(timeIntervalSince1970: 1_800_021_600)))
    }

    /// 系统时钟倒退（采样时间晚于当前）→ 作废。
    func testClockRollbackInvalidatesRecord() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry())
        XCTAssertNil(store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "identity-A",
            now: Date(timeIntervalSince1970: 1_799_999_000)))
    }

    /// 有效期无法判定（缺失或区间不自洽）→ 作废。
    func testUndeterminableValidityInvalidatesRecord() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(validUntil: nil))
        XCTAssertNil(store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "identity-A",
            now: Date(timeIntervalSince1970: 1_800_010_000)))
        // 区间不自洽（validUntil 早于 sampledAt）。
        store.record(
            configID: "/tmp/a.yaml",
            group: "G",
            entry: self.makeEntry(
                identity: "identity-B",
                validUntil: Date(timeIntervalSince1970: 1_799_999_000)))
        XCTAssertNil(store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "identity-B",
            now: Date(timeIntervalSince1970: 1_800_010_000)))
    }

    /// 内容身份不符（换 identity）→ 查不到旧记录，须重新验证。
    func testIdentityMismatchRequiresReverification() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(identity: "old-identity"))
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "new-identity", now: now))
        // 旧 identity 仍在自己的键下（不会被同名节点沿用）。
        XCTAssertNotNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "old-identity", now: now))
    }

    /// 手工与自动结果同一套判据：同一入口写入、同一作废规则。
    func testManualAndAutomaticRecordsShareValidation() {
        let store = self.makeStore()
        store.record(
            configID: "/tmp/a.yaml",
            group: "G",
            entry: self.makeEntry(identity: "manual", status: .unqualified))
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(identity: "auto", status: .qualified))
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        XCTAssertEqual(
            store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "manual", now: now)?.status,
            .unqualified)
        XCTAssertEqual(
            store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "auto", now: now)?.status,
            .qualified)
        // 同一套过期规则。
        let later = Date(timeIntervalSince1970: 1_800_022_000)
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "manual", now: later))
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "auto", now: later))
    }

    // MARK: - 有效期上限（纯函数）

    func testEffectiveValidUntilUsesRecheckIntervalAsCap() {
        let sampled = Date(timeIntervalSince1970: 1_800_000_000)
        // 周期 6 小时（D13 默认）→ 6 小时。
        XCTAssertEqual(
            RegionAdmissionStore.effectiveValidUntil(sampledAt: sampled, recheckIntervalHours: 6),
            sampled + 6 * 3600)
        // 周期 12 → 12（配置的复核周期即上限）。
        XCTAssertEqual(
            RegionAdmissionStore.effectiveValidUntil(sampledAt: sampled, recheckIntervalHours: 12),
            sampled + 12 * 3600)
        // 仅手动（0）→ 沿用 D13 的有效期上限（6 小时）。
        XCTAssertEqual(
            RegionAdmissionStore.effectiveValidUntil(sampledAt: sampled, recheckIntervalHours: 0),
            sampled + 6 * 3600)
        // 手动上限可注入。
        XCTAssertEqual(
            RegionAdmissionStore.effectiveValidUntil(
                sampledAt: sampled,
                recheckIntervalHours: 0,
                manualOnlyCapHours: 24),
            sampled + 24 * 3600)
    }

    // MARK: - 端口提示

    func testPortHintsRoundTripAndInvalidation() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(identity: "id-1", portHint: 17925))
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(identity: "id-2", portHint: 17931))
        XCTAssertEqual(store.portHints(configID: "/tmp/a.yaml", group: "G")["id-1"], 17925)
        XCTAssertEqual(store.portHints(configID: "/tmp/a.yaml", group: "G")["id-2"], 17931)
        // 无端口提示的记录不产生提示项。
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry(identity: "id-3", portHint: nil))
        XCTAssertNil(store.portHints(configID: "/tmp/a.yaml", group: "G")["id-3"])
    }

    // MARK: - 作用域作废与损坏降级

    /// 策略变更：作废整个作用域（不沿用任何陈旧结论）。
    func testInvalidateScopeRemovesAllRecords() {
        let store = self.makeStore()
        store.record(configID: "/tmp/a.yaml", group: "G1", entry: self.makeEntry(identity: "id-1"))
        store.record(configID: "/tmp/a.yaml", group: "G2", entry: self.makeEntry(identity: "id-2"))
        store.invalidateScope(configID: "/tmp/a.yaml", group: "G1")
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        XCTAssertNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G1", identity: "id-1", now: now))
        XCTAssertNotNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G2", identity: "id-2", now: now))
    }

    /// 损坏的状态文件：按空账本处理并告警一次，不崩溃。
    func testCorruptStateFileLoadsEmptyAndDiagnosesOnce() {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        try? "{not-json".data(using: .utf8)?.write(to: fileURL)

        var diagnostics: [String] = []
        let store = RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($1) }
        XCTAssertTrue(store.records(configID: "/tmp/a.yaml", group: "G").isEmpty)
        // 诊断在首次访问时输出。
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry())
        store.record(configID: "/tmp/a.yaml", group: "H", entry: self.makeEntry(identity: "id-x"))
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertEqual(store.records(configID: "/tmp/a.yaml", group: "G").count, 1)
    }

    /// 策略指纹（件L2.1 契约）：写入携带、读回一致；旧记录缺字段＝nil。
    func testPolicyFingerprintRoundTrip() {
        let first = self.makeStore()
        first.record(
            configID: "/tmp/a.yaml",
            group: "G",
            entry: self.makeEntry(identity: "id-fp", policyFingerprint: "feedface"))
        let record = first.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "id-fp",
            now: Date(timeIntervalSince1970: 1_800_010_000))
        XCTAssertEqual(record?.policyFingerprint, "feedface")
        // 未提供（nil）也可写入（调用方缺指纹时如实落 nil，读取侧按需重新验证）。
        first.record(
            configID: "/tmp/a.yaml", group: "G",
            entry: self.makeEntry(identity: "id-nil", policyFingerprint: nil))
        XCTAssertNil(first.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "id-nil",
            now: Date(timeIntervalSince1970: 1_800_010_000))?.policyFingerprint)
    }

    /// 旧版本账本文件（无 policyFingerprint 字段）可解码，字段为 nil。
    func testLegacyRecordWithoutPolicyFingerprintDecodesAsNil() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        let legacy = """
        {"schemaVersion":1,"configs":{"/tmp/a.yaml":{"G":{"legacy-id":{"schemaVersion":1,
        "identity":"legacy-id","country":"US","status":"qualified","ipv4Only":false,
        "sampledAt":"2027-01-01T00:00:00Z","validUntil":"2027-01-01T06:00:00Z","portHint":17920}}}}}
        """
        try legacy.data(using: .utf8)?.write(to: fileURL)
        let store = RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
        let record = try store.effectiveRecord(
            configID: "/tmp/a.yaml",
            group: "G",
            identity: "legacy-id",
            now: XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-01T03:00:00Z")))
        XCTAssertEqual(record?.status, .qualified)
        XCTAssertNil(record?.policyFingerprint)
    }

    /// 磁盘写入失败：内存保护保留，只告警一次。
    func testWriteFailureKeepsMemoryProtection() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        // 用同名目录占住 json 路径，使写入必然失败。
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)

        var diagnostics: [String] = []
        let store = RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($1) }
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.makeEntry())
        store.record(configID: "/tmp/a.yaml", group: "H", entry: self.makeEntry(identity: "id-y"))
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertTrue(store.isPersistenceDegraded)
        // 内存保护仍生效。
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        XCTAssertNotNil(store.effectiveRecord(configID: "/tmp/a.yaml", group: "G", identity: "identity-A", now: now))
    }
}
