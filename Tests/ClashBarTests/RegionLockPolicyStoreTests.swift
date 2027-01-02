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
        XCTAssertFalse(record.alignGeneralExit, "通用出口同国默认关（BOSS 2027-01-02：默认只影响 AI 分组）")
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

    // MARK: - 准入账本读取侧（统一走 L2.2 真实账本 RegionAdmissionStore）

    private func makeAdmissionStore() throws -> RegionAdmissionStore {
        try RegionAdmissionStore(stateDirectory: self.makeDirectories().stateDirectoryURL)
    }

    private func admissionEntry(
        _ identity: String,
        country: String? = "US",
        status: RegionAdmissionStatus = .qualified,
        fingerprint: String? = nil,
        validUntil: Date = Date().addingTimeInterval(3600)) -> RegionAdmissionEntry
    {
        RegionAdmissionEntry(
            identity: identity, country: country, status: status, ipv4Only: false,
            sampledAt: Date(), validUntil: validUntil, portHint: nil,
            policyFingerprint: fingerprint)
    }

    func testAdmissionLedgerFiltersQualifiedIdentities() throws {
        let store = try self.makeAdmissionStore()
        let configID = "/tmp/a.yaml"
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry("mark-us-1"))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-us-2", validUntil: Date().addingTimeInterval(-60)))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-us-3", status: .unknown))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-jp-1", country: "JP"))
        store.record(configID: "/tmp/b.yaml", group: "国外AI", entry: self.admissionEntry("mark-us-4"))
        store.record(configID: configID, group: "别的组", entry: self.admissionEntry("mark-us-5"))

        let result = store.admissionView(
            configID: configID, group: "国外AI", expectedCountry: "US", policyFingerprint: nil)
        guard case let .loaded(view) = result else {
            return XCTFail("应加载出准入视图，实际 \(result)")
        }
        XCTAssertEqual(view.qualifiedIdentities, ["mark-us-1"], "仅本配置、锁定组、状态合格、未过期且国家相符的记录合格")
        XCTAssertTrue(view.hasEvidence, "存在本作用域的任何证据记录")
    }

    func testAdmissionLedgerNoRecords() throws {
        let store = try self.makeAdmissionStore()
        let result = store.admissionView(
            configID: "/tmp/a.yaml", group: "国外AI", expectedCountry: "US", policyFingerprint: nil)
        guard case .noRecords = result else {
            return XCTFail("无账本记录应为 noRecords（首次启用／冷启动），实际 \(result)")
        }
    }

    func testAdmissionLedgerDamagedTreatedAsNoRecords() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        try "[1,2".data(using: .utf8)?.write(to: fileURL)

        let store = RegionAdmissionStore(stateDirectory: directories.stateDirectoryURL)
        let result = store.admissionView(
            configID: "/tmp/a.yaml", group: "国外AI", expectedCountry: "US", policyFingerprint: nil)
        guard case let .damaged(reason) = result else {
            return XCTFail("损坏账本应报告 damaged，实际 \(result)")
        }
        XCTAssertFalse(reason.isEmpty)
    }

    // MARK: - I5：准入账本按策略指纹过滤

    func testAdmissionLedgerFiltersByPolicyFingerprint() throws {
        let store = try self.makeAdmissionStore()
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

        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-1", fingerprint: fingerprint))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-2", fingerprint: "deadbeef"))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry(
            "mark-3", fingerprint: nil))

        let filtered = store.admissionView(
            configID: configID, group: "国外AI", expectedCountry: "US", policyFingerprint: fingerprint)
        guard case let .loaded(view) = filtered else {
            return XCTFail("应加载出准入视图，实际 \(filtered)")
        }
        XCTAssertEqual(view.qualifiedIdentities, ["mark-1"], "仅指纹相符的记录合格；不符或缺字段按需重新验证")
        XCTAssertTrue(view.hasEvidence)

        let unfiltered = store.admissionView(
            configID: configID, group: "国外AI", expectedCountry: "US", policyFingerprint: nil)
        guard case let .loaded(unfilteredView) = unfiltered else {
            return XCTFail("nil 指纹不过滤（向后兼容），实际 \(unfiltered)")
        }
        XCTAssertEqual(unfilteredView.qualifiedIdentities, ["mark-1", "mark-2", "mark-3"])
    }

    // MARK: - I-1：国家码大小写口径

    func testPolicyCountryCaseNormalizedWithStableFingerprint() throws {
        var lowercase = RegionLockPolicyRecord.defaults()
        lowercase.enabled = true
        lowercase.group = "国外AI"
        lowercase.option = "美国AI"
        lowercase.country = "us"
        var uppercase = lowercase
        uppercase.country = "US"
        XCTAssertEqual(
            lowercase.judgmentFingerprint, uppercase.judgmentFingerprint,
            "同国家不同大小写的指纹一致（指纹按归一化口径计算）")

        // 写入入口归一化：replacePolicy 落盘后读回为大写。
        let store = try self.makeStore()
        XCTAssertTrue(store.replacePolicy(configID: "/tmp/a.yaml", lowercase))
        XCTAssertEqual(store.policy(configID: "/tmp/a.yaml")?.country, "US", "写入入口归一化国家码")

        // 解码归一化：磁盘上的旧小写形态读回为大写。
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-lock-policy.json")
        try """
        {"schemaVersion":1,"configs":{"/tmp/a.yaml":{"schemaVersion":1,"enabled":true,"country":"us"}}}
        """.data(using: .utf8)?.write(to: fileURL)
        let legacy = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL)
        XCTAssertEqual(legacy.policy(configID: "/tmp/a.yaml")?.country, "US", "解码边界归一化旧数据")
    }

    func testLegacyUppercaseCountryDecodesUnchanged() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-lock-policy.json")
        try """
        {"schemaVersion":1,"configs":{"/tmp/a.yaml":{"schemaVersion":1,"enabled":true,"country":"US"}}}
        """.data(using: .utf8)?.write(to: fileURL)
        let legacy = RegionLockPolicyStore(stateDirectory: directories.stateDirectoryURL)
        let policy = try XCTUnwrap(legacy.policy(configID: "/tmp/a.yaml"))
        XCTAssertEqual(policy.country, "US", "已存大写码解码保持原值")
        var fresh = RegionLockPolicyRecord.defaults()
        fresh.enabled = true
        fresh.country = "US"
        XCTAssertEqual(policy, fresh, "解码记录与同值新记录等价")
        XCTAssertEqual(
            policy.judgmentFingerprint, fresh.judgmentFingerprint, "比对口径（判定指纹）不变")
    }

    func testAdmissionCountryComparisonIsCaseInsensitive() throws {
        let store = try self.makeAdmissionStore()
        let configID = "/tmp/a.yaml"
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry("mark-lower", country: "us"))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry("mark-jp", country: "jp"))
        store.record(configID: configID, group: "国外AI", entry: self.admissionEntry("mark-nil", country: nil))

        let result = store.admissionView(
            configID: configID, group: "国外AI", expectedCountry: "US", policyFingerprint: nil)
        guard case let .loaded(view) = result else {
            return XCTFail("应加载出准入视图，实际 \(result)")
        }
        XCTAssertEqual(view.qualifiedIdentities, ["mark-lower"], "旧数据小写国家码对大写期望判合格；异国与缺失仍不符")
    }

    // MARK: - M-1：写入失败诊断独立于加载损伤

    func testAdmissionPersistFailureDiagnosedOncePerOutage() throws {
        let directories = try self.makeDirectories()
        let fileManager = ToggleFailureFileManager()
        let store = RegionAdmissionStore(
            stateDirectory: directories.stateDirectoryURL, fileManager: fileManager)
        var events: [RegionAdmissionDiagnosticKind] = []
        store.onDiagnostic = { kind, _ in events.append(kind) }

        fileManager.failWrites = true
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.admissionEntry("mark-1"))
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.admissionEntry("mark-2"))
        XCTAssertEqual(events, [.persistFailed], "同一持续性写入故障只报一次")
        XCTAssertTrue(store.isPersistenceDegraded)

        var healthRestored = false
        store.onPersistenceHealthChanged = { degraded in healthRestored = !degraded }
        fileManager.failWrites = false
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.admissionEntry("mark-3"))
        XCTAssertTrue(healthRestored, "恢复经 onPersistenceHealthChanged 通知")
        XCTAssertFalse(store.isPersistenceDegraded)

        fileManager.failWrites = true
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.admissionEntry("mark-4"))
        XCTAssertEqual(events, [.persistFailed, .persistFailed], "恢复后的新写入故障可再报")
    }

    func testAdmissionLoadDamageAndPersistFailureDiagnoseSeparately() throws {
        let directories = try self.makeDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("region-admission.json")
        try "[bad".data(using: .utf8)?.write(to: fileURL)
        let fileManager = ToggleFailureFileManager()
        fileManager.failWrites = true
        let store = RegionAdmissionStore(
            stateDirectory: directories.stateDirectoryURL, fileManager: fileManager)
        var events: [RegionAdmissionDiagnosticKind] = []
        store.onDiagnostic = { kind, _ in events.append(kind) }

        _ = store.records(configID: "/tmp/a.yaml", group: "G")
        store.record(configID: "/tmp/a.yaml", group: "G", entry: self.admissionEntry("mark-1"))
        XCTAssertEqual(events, [.loadDamaged, .persistFailed], "加载损伤不挤占写入失败的告警名额")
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

/// 可切换失败态的 FileManager 替身（驱动账本写入失败 → 恢复 → 再失败路径）。
private final class ToggleFailureFileManager: FileManager {
    var failWrites = false

    override func createDirectory(
        at url: URL, withIntermediateDirectories createIntermediates: Bool, attributes: [FileAttributeKey: Any]?)
        throws
    {
        if self.failWrites { throw CocoaError(.fileWriteNoPermission) }
        try super.createDirectory(
            at: url, withIntermediateDirectories: createIntermediates, attributes: attributes)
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
