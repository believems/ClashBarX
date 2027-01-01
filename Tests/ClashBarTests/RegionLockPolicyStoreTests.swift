import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L2.1：地区锁定策略记录（配置项表的存储层）与准入账本读取侧契约。
/// 策略按本地配置稳定 ID 分域、整份原子写入；损坏文件按「未启用」处理并可诊断。
@MainActor
final class RegionLockPolicyStoreTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func setUp() {
        super.setUp()
        MainActor.assumeIsolated {
            RegionLockPolicyStore.resetDamageDiagnostics()
        }
        self.home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        super.tearDown()
    }

    private func makeDirectories() throws -> WorkingDirectoryManager {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try directories.bootstrapDirectories()
        return directories
    }

    private func makeStore() throws -> RegionLockPolicyStore {
        try RegionLockPolicyStore(stateDirectory: self.makeDirectories().stateDirectoryURL)
    }

    // MARK: - 默认值（配置项表，D13～D20 确认值）

    func testDefaultsMatchConfigTable() {
        let record = RegionLockPolicyRecord.defaults()

        XCTAssertFalse(record.enabled, "锁定开关默认关")
        XCTAssertEqual(record.probeIntervalHours, 6, "实测频率默认 6 小时（D13）")
        XCTAssertTrue(record.probeIPv6, "校验 IPv6 默认开（D13）")
        XCTAssertEqual(record.driftAction, .notifyAndRecheck, "偏离处置默认提示＋重测准入（D14）")
        XCTAssertTrue(record.sticky, "粘性出口默认开（D15）")
        XCTAssertTrue(record.strict, "严格模式默认开（D17）")
        XCTAssertTrue(record.alignGeneralExit, "通用出口同国默认开（D20）")
        XCTAssertFalse(record.generalBlockWhenEmpty, "通用组空池阻断默认关")
        XCTAssertNil(record.accountRegion, "账号所属地区默认未填写")
        XCTAssertFalse(record.firstCheckDone, "首次核对提示默认未显示")
        XCTAssertTrue(record.generalExcludedGroups.isEmpty, "逐组例外默认空")
        XCTAssertEqual(record.schemaVersion, RegionLockPolicyRecord.currentSchemaVersion)
    }

    // MARK: - 读写与分域

    func testPolicyPersistsAcrossStoreInstances() throws {
        let first = try self.makeStore()
        var record = RegionLockPolicyRecord.defaults()
        record.enabled = true
        record.group = "国外AI"
        record.option = "美国AI"
        record.country = "US"
        record.accountRegion = "US"
        XCTAssertTrue(first.replacePolicy(configID: "/tmp/a.yaml", record))

        let reloaded = try self.makeStore()
        let read = reloaded.policy(configID: "/tmp/a.yaml")
        XCTAssertEqual(read, record, "整份记录持久化后可读回")
    }

    /// 不同配置（稳定 ID）分域隔离；与 ManualSelectionStore 的分域口径一致（规范化路径）。
    func testConfigDomainIsolation() throws {
        let store = try self.makeStore()
        var record = RegionLockPolicyRecord.defaults()
        record.enabled = true
        record.group = "G"
        record.option = "O"
        record.country = "US"
        XCTAssertTrue(store.replacePolicy(configID: "/tmp/dirA/a.yaml", record))

        XCTAssertNil(store.policy(configID: "/tmp/dirB/a.yaml"), "其他配置无记录")
        XCTAssertEqual(store.policy(configID: "/tmp/dirA/a.yaml")?.group, "G")
    }

    /// 整份记录原子替换：后一次替换覆盖前一次的全部字段，不残留旧值。
    func testReplacePolicySwapsWholeRecord() throws {
        let store = try self.makeStore()
        var first = RegionLockPolicyRecord.defaults()
        first.enabled = true
        first.group = "国外AI"
        first.option = "美国AI"
        first.country = "US"
        first.probeIntervalHours = 0
        _ = store.replacePolicy(configID: "/tmp/a.yaml", first)

        var second = RegionLockPolicyRecord.defaults()
        second.enabled = false
        second.group = "G2"
        second.option = "O2"
        second.country = "JP"
        XCTAssertTrue(store.replacePolicy(configID: "/tmp/a.yaml", second))

        let read = store.policy(configID: "/tmp/a.yaml")
        XCTAssertEqual(read, second, "替换后整份记录为第二次内容")
        XCTAssertEqual(read?.probeIntervalHours, 6, "旧记录的逐字段值不残留")
    }

    func testRemovePolicy() throws {
        let store = try self.makeStore()
        var record = RegionLockPolicyRecord.defaults()
        record.enabled = true
        _ = store.replacePolicy(configID: "/tmp/a.yaml", record)

        XCTAssertTrue(store.removePolicy(configID: "/tmp/a.yaml"))
        XCTAssertNil(store.policy(configID: "/tmp/a.yaml"))
        XCTAssertFalse(store.removePolicy(configID: "/tmp/a.yaml"), "重复删除幂等返回 false")
    }

    // MARK: - 损坏与写入失败

    /// 损坏文件按「未启用」处理（policy 查询为 nil），可诊断；不得把损坏当成已锁定。
    func testCorruptStateFileTreatedAsNotEnabledAndDiagnosed() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-lock-policy.json")
        try "{not-json".data(using: .utf8)?.write(to: fileURL)

        var diagnostics: [String] = []
        let store = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($0) }

        XCTAssertNil(store.policy(configID: "/tmp/a.yaml"), "损坏按未启用处理")
        XCTAssertTrue(store.isStateDamaged, "损坏可诊断查询")
        store.onDiagnostic = { diagnostics.append($0) }
        _ = store.policy(configID: "/tmp/a.yaml")
        XCTAssertEqual(diagnostics.count, 1, "同一持续性故障只诊断一次")
    }

    /// 写入失败：内存保持上一份有效记录，返回 false（原子替换失败不半生效）。
    func testWriteFailureKeepsPreviousState() throws {
        let directories = try self.makeDirectories()
        let manager = FailingAfterFirstWriteFileManager()
        let store = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL, fileManager: manager)

        var enabled = RegionLockPolicyRecord.defaults()
        enabled.enabled = true
        enabled.group = "G"
        enabled.option = "O"
        enabled.country = "US"
        XCTAssertTrue(store.replacePolicy(configID: "/tmp/a.yaml", enabled), "首次写入成功")

        var disabled = RegionLockPolicyRecord.defaults()
        disabled.enabled = false
        disabled.group = "G2"
        XCTAssertFalse(store.replacePolicy(configID: "/tmp/a.yaml", disabled), "第二次写入失败")

        let kept = store.policy(configID: "/tmp/a.yaml")
        XCTAssertEqual(kept, enabled, "写入失败时内存保持上一份有效记录")
    }

    // MARK: - 准入账本读取侧（state/region-admission.json，写入侧由件L2.2 承接）

    private func writeAdmissionFile(
        _ directories: WorkingDirectoryManager, entries: [RegionAdmissionEntry]) throws
    {
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let state = RegionAdmissionLedger.StateFile(
            schemaVersion: RegionAdmissionLedger.currentSchemaVersion, records: entries)
        try encoder.encode(state).write(to: fileURL, options: .atomic)
    }

    func testAdmissionLedgerFiltersQualifiedIdentities() throws {
        let directories = try self.makeDirectories()
        let configID = "/tmp/a.yaml"
        let verified = RegionAdmissionEntry(
            scope: configID, identity: "mark-us-1", country: "US", evidence: "verified",
            validUntil: Date().addingTimeInterval(3600))
        let expired = RegionAdmissionEntry(
            scope: configID, identity: "mark-us-2", country: "US", evidence: "verified",
            validUntil: Date().addingTimeInterval(-60))
        let unknown = RegionAdmissionEntry(
            scope: configID, identity: "mark-us-3", country: "US", evidence: "unknown",
            validUntil: Date().addingTimeInterval(3600))
        let otherCountry = RegionAdmissionEntry(
            scope: configID, identity: "mark-jp-1", country: "JP", evidence: "verified",
            validUntil: Date().addingTimeInterval(3600))
        let otherScope = RegionAdmissionEntry(
            scope: "/tmp/b.yaml", identity: "mark-us-4", country: "US", evidence: "verified",
            validUntil: Date().addingTimeInterval(3600))
        try self.writeAdmissionFile(directories, entries: [
            verified, expired, unknown, otherCountry, otherScope,
        ])

        let result = RegionAdmissionLedger.load(
            stateDirectory: directories.stateDirectoryURL, configID: configID, expectedCountry: "US",
            policyFingerprint: nil)
        guard case let .loaded(view) = result else {
            return XCTFail("应加载出准入视图，实际 \(result)")
        }
        XCTAssertEqual(view.qualifiedIdentities, ["mark-us-1"], "仅本配置、已核验、未过期且国家相符的记录合格")
        XCTAssertTrue(view.hasEvidence, "存在本配置的任何证据记录")
    }

    func testAdmissionLedgerNoRecords() throws {
        let directories = try self.makeDirectories()
        let result = RegionAdmissionLedger.load(
            stateDirectory: directories.stateDirectoryURL, configID: "/tmp/a.yaml", expectedCountry: "US",
            policyFingerprint: nil)
        guard case .noRecords = result else {
            return XCTFail("无账本文件应为 noRecords（首次启用／冷启动），实际 \(result)")
        }
    }

    func testAdmissionLedgerDamagedTreatedAsNoRecords() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        try "[1,2".data(using: .utf8)?.write(to: fileURL)

        let result = RegionAdmissionLedger.load(
            stateDirectory: directories.stateDirectoryURL, configID: "/tmp/a.yaml", expectedCountry: "US",
            policyFingerprint: nil)
        guard case let .damaged(reason) = result else {
            return XCTFail("损坏账本应报告 damaged，实际 \(result)")
        }
        XCTAssertFalse(reason.isEmpty)
    }

    // MARK: - I5：准入账本按策略指纹过滤

    private func fingerprintEntry(
        _ identity: String, fingerprint: String?, scope: String = "/tmp/a.yaml") -> RegionAdmissionEntry
    {
        RegionAdmissionEntry(
            scope: scope, identity: identity, country: "US", evidence: "verified",
            policyFingerprint: fingerprint, validUntil: Date().addingTimeInterval(3600))
    }

    func testAdmissionLedgerFiltersByPolicyFingerprint() throws {
        let directories = try self.makeDirectories()
        let configID = "/tmp/a.yaml"
        let policy = RegionLockPolicyRecord.defaults()
        let fingerprint = policy.judgmentFingerprint
        XCTAssertFalse(fingerprint.isEmpty, "判定口径指纹非空")
        XCTAssertEqual(
            RegionLockPolicyRecord.defaults().judgmentFingerprint, fingerprint,
            "同策略内容指纹稳定")
        var changed = policy
        changed.probeIPv6 = !policy.probeIPv6
        XCTAssertNotEqual(changed.judgmentFingerprint, fingerprint, "判定口径字段变化指纹变化")

        try self.writeAdmissionFile(directories, entries: [
            self.fingerprintEntry("mark-1", fingerprint: fingerprint),
            self.fingerprintEntry("mark-2", fingerprint: "deadbeef"),
            self.fingerprintEntry("mark-3", fingerprint: nil),
        ])

        let filtered = RegionAdmissionLedger.load(
            stateDirectory: directories.stateDirectoryURL, configID: configID, expectedCountry: "US",
            policyFingerprint: fingerprint)
        guard case let .loaded(view) = filtered else {
            return XCTFail("应加载出准入视图，实际 \(filtered)")
        }
        XCTAssertEqual(view.qualifiedIdentities, ["mark-1"], "仅指纹相符的记录合格；不符或缺字段按需重新验证")
        XCTAssertTrue(view.hasEvidence)

        let unfiltered = RegionAdmissionLedger.load(
            stateDirectory: directories.stateDirectoryURL, configID: configID, expectedCountry: "US",
            policyFingerprint: nil)
        guard case let .loaded(unfilteredView) = unfiltered else {
            return XCTFail("nil 指纹不过滤（向后兼容），实际 \(unfiltered)")
        }
        XCTAssertEqual(unfilteredView.qualifiedIdentities, ["mark-1", "mark-2", "mark-3"])
    }

    // MARK: - M3：损坏诊断跨实例只发一次

    func testDamageDiagnosticEmittedOnceAcrossInstances() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-lock-policy.json")
        try "{bad".data(using: .utf8)?.write(to: fileURL)

        var diagnostics: [String] = []
        for _ in 0..<3 {
            let store = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL)
            store.onDiagnostic = { diagnostics.append($0) }
            XCTAssertNil(store.policy(configID: "/tmp/a.yaml"))
        }
        XCTAssertEqual(diagnostics.count, 1, "同进程内跨实例只诊断一次")

        RegionLockPolicyStore.resetDamageDiagnostics()
        let store = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($0) }
        _ = store.policy(configID: "/tmp/a.yaml")
        XCTAssertEqual(diagnostics.count, 2, "复位后新故障可再次诊断")
    }
}

/// 首次调用成功、其后失败的 FileManager 替身（驱动 persist 失败路径）。
private final class FailingAfterFirstWriteFileManager: FileManager {
    private var calls = 0

    override func createDirectory(
        at url: URL, withIntermediateDirectories createIntermediates: Bool, attributes: [FileAttributeKey: Any]?)
        throws
    {
        self.calls += 1
        if self.calls > 1 {
            throw CocoaError(.fileWriteNoPermission)
        }
        try super.createDirectory(
            at: url, withIntermediateDirectories: createIntermediates, attributes: attributes)
    }
}
