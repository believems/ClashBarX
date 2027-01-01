import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L1：手选账本（持久化、配置隔离、来源规则、在途登记）与 default-selected 读取。
@MainActor
final class ManualSelectionStoreTests: XCTestCase {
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

    private func makeStore() -> ManualSelectionStore {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        return ManualSelectionStore(stateDirectory: directories.stateDirectoryURL)
    }

    // MARK: - 持久化与隔离

    func testRecordsPersistAcrossStoreInstances() {
        let first = self.makeStore()
        let configA = self.home.appendingPathComponent("config/a.yaml").path
        _ = first.record(configID: configA, group: "GOOGLE", target: "美国", origin: .user, inferred: false)

        let reloaded = self.makeStore()
        let records = reloaded.records(configID: configA)
        XCTAssertEqual(records["GOOGLE"]?.target, "美国")
        XCTAssertEqual(records["GOOGLE"]?.origin, .user)
    }

    /// 不同目录的同名配置隔离（稳定 ID＝路径）。
    func testSameFileNameInDifferentDirectoriesIsolated() {
        let store = self.makeStore()
        let dirA = self.home.appendingPathComponent("dirA/a.yaml").path
        let dirB = self.home.appendingPathComponent("dirB/a.yaml").path
        _ = store.record(configID: dirA, group: "G", target: "X", origin: .user, inferred: false)

        XCTAssertTrue(store.isManualGroup(configID: dirA, group: "G"))
        XCTAssertFalse(store.isManualGroup(configID: dirB, group: "G"))
    }

    /// 损坏的状态文件：按空账本处理并告警一次，不崩溃。
    func testCorruptStateFileLoadsEmptyAndDiagnosesOnce() {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("manual-selections.json")
        try? "{not-json".data(using: .utf8)?.write(to: fileURL)

        var diagnostics: [String] = []
        let store = ManualSelectionStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($0) }
        XCTAssertTrue(store.records(configID: "/tmp/a.yaml").isEmpty)
        // 诊断在首次访问时输出。
        _ = store.record(configID: "/tmp/a.yaml", group: "G", target: "T", origin: .user, inferred: false)
        _ = store.record(configID: "/tmp/a.yaml", group: "H", target: "U", origin: .user, inferred: false)
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertEqual(store.records(configID: "/tmp/a.yaml")["G"]?.target, "T")
    }

    /// 磁盘写入失败：内存保护保留，只告警一次。
    func testWriteFailureKeepsMemoryProtection() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("manual-selections.json")
        // 用同名目录占住 json 路径，使写入必然失败。
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)

        var diagnostics: [String] = []
        let store = ManualSelectionStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($0) }
        _ = store.record(configID: "/tmp/a.yaml", group: "G", target: "X", origin: .user, inferred: false)
        _ = store.record(configID: "/tmp/a.yaml", group: "H", target: "Y", origin: .user, inferred: false)
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertEqual(store.records(configID: "/tmp/a.yaml")["G"]?.target, "X")
    }

    /// 评审 S1：写入失败的诊断在持久化成功后复位——同一持续性故障只报一次，
    /// 新故障（再次失败）会再次诊断；降级状态可查询并回调翻转。
    func testDiagnosticResetsAfterSuccessfulPersist() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("manual-selections.json")

        var diagnostics: [String] = []
        var healthChanges: [Bool] = []
        let store = ManualSelectionStore(stateDirectory: directories.stateDirectoryURL)
        store.onDiagnostic = { diagnostics.append($0) }
        store.onPersistenceHealthChanged = { healthChanges.append($0) }

        // 第一次失败：诊断一次、降级置位。
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)
        _ = store.record(configID: "/tmp/a.yaml", group: "G", target: "X", origin: .user, inferred: false)
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertTrue(store.isPersistenceDegraded, "写入失败后内存保护仍在、状态可查询")
        XCTAssertEqual(healthChanges, [true])

        // 故障持续：不再重复诊断。
        _ = store.record(configID: "/tmp/a.yaml", group: "H", target: "Y", origin: .user, inferred: false)
        XCTAssertEqual(diagnostics.count, 1)

        // 故障恢复（让出 json 路径）：降级复位、诊断标志复位。
        try FileManager.default.removeItem(at: fileURL)
        _ = store.record(configID: "/tmp/a.yaml", group: "I", target: "Z", origin: .user, inferred: false)
        XCTAssertFalse(store.isPersistenceDegraded)
        XCTAssertEqual(healthChanges, [true, false])

        // 新故障：再次诊断（不是永远静默）。
        try FileManager.default.removeItem(at: fileURL)
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)
        _ = store.record(configID: "/tmp/a.yaml", group: "J", target: "W", origin: .user, inferred: false)
        XCTAssertEqual(diagnostics.count, 2, "持久化恢复后的新故障应再次诊断")
        XCTAssertTrue(store.isPersistenceDegraded)
        XCTAssertEqual(healthChanges, [true, false, true])
    }

    /// 评审 I4：账本损坏（文件不可解码）与写入降级分开可查——损坏置
    /// isLedgerCorrupted 而不置 isPersistenceDegraded（旧手选未加载，写入降级
    /// 横幅的「当前会话保护仍在」对损坏是错误陈述）；首次成功写入后复位。
    func testLedgerCorruptedIsDistinctFromWriteDegradation() throws {
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try? directories.bootstrapDirectories()
        let fileURL = directories.stateDirectoryURL.appendingPathComponent("manual-selections.json")
        try Data("not-a-json".utf8).write(to: fileURL, options: .atomic)

        var corruptedChanges: [Bool] = []
        let store = ManualSelectionStore(stateDirectory: directories.stateDirectoryURL)
        store.onLedgerCorruptedChanged = { corruptedChanges.append($0) }

        XCTAssertTrue(store.isLedgerCorrupted, "损坏账本置损坏态")
        XCTAssertFalse(store.isPersistenceDegraded, "损坏不冒充写入降级")
        XCTAssertTrue(store.records(configID: "/tmp/a.yaml").isEmpty, "旧手选未加载")

        // 首次成功写入：损坏态复位（文件重写后可读）。
        _ = store.record(configID: "/tmp/a.yaml", group: "G", target: "T", origin: .user, inferred: false)
        XCTAssertFalse(store.isLedgerCorrupted, "首次成功写入后损坏态复位")
        XCTAssertEqual(corruptedChanges, [false])
        XCTAssertEqual(store.records(configID: "/tmp/a.yaml")["G"]?.target, "T", "新写入的记录可读")
    }

    // MARK: - 来源规则

    /// auto 不把既有 user 改写（守护不得抹掉手选）。
    func testAutoRecordDoesNotOverwriteUser() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "G", target: "A", origin: .user, inferred: false)

        _ = store.record(configID: config, group: "G", target: "B", origin: .auto, inferred: false)
        XCTAssertEqual(store.records(configID: config)["G"]?.target, "A")
        XCTAssertEqual(store.records(configID: config)["G"]?.origin, .user)
    }

    /// 外部识别（推断 user）与明确保持冲突：保留保护与原目标。
    func testInferredUserDoesNotOverwriteExplicitUser() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "G", target: "A", origin: .user, inferred: false)

        _ = store.record(configID: config, group: "G", target: "B", origin: .user, inferred: true)
        XCTAssertEqual(store.records(configID: config)["G"]?.target, "A")
        XCTAssertFalse(store.records(configID: config)["G"]?.inferred ?? true)
    }

    /// 外部识别可以覆盖 auto 记录（外部面板变化是新的手选证据）。
    func testInferredUserOverwritesAutoRecord() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "G", target: "A", origin: .auto, inferred: false)

        _ = store.record(configID: config, group: "G", target: "B", origin: .user, inferred: true)
        XCTAssertEqual(store.records(configID: config)["G"]?.target, "B")
        XCTAssertEqual(store.records(configID: config)["G"]?.origin, .user)
        XCTAssertEqual(store.records(configID: config)["G"]?.inferred, true)
    }

    /// 显式 user 改选：覆盖旧 user 并递增修订。
    func testExplicitUserReplacesOldUserAndBumpsRevision() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "G", target: "A", origin: .user, inferred: false)
        let revisionA = store.records(configID: config)["G"]?.revision

        _ = store.record(configID: config, group: "G", target: "B", origin: .user, inferred: false)
        let next = store.records(configID: config)["G"]
        XCTAssertEqual(next?.target, "B")
        XCTAssertEqual(next?.revision, (revisionA ?? 0) + 1)
    }

    /// 外部回默认项只清推断记录，显式 user 保留。
    func testClearInferredOnlyRemovesInferredRecords() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "Inferred", target: "A", origin: .user, inferred: true)
        _ = store.record(configID: config, group: "Explicit", target: "A", origin: .user, inferred: false)

        store.clearInferredRecord(configID: config, group: "Inferred")
        store.clearInferredRecord(configID: config, group: "Explicit")
        XCTAssertNil(store.records(configID: config)["Inferred"])
        XCTAssertNotNil(store.records(configID: config)["Explicit"])
    }

    func testRemoveRecordReleasesKeep() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        _ = store.record(configID: config, group: "G", target: "A", origin: .user, inferred: false)
        store.removeRecord(configID: config, group: "G")
        XCTAssertNil(store.records(configID: config)["G"])
    }

    // MARK: - 在途登记

    func testRegisterInFlightRejectsSecondDifferentRequest() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        let first = ManualSelectionInFlight(
            group: "G", target: "B", origin: .user, requestID: UUID(), previousTarget: "A",
            sessionGeneration: 1, startedAt: Date())
        XCTAssertTrue(store.registerInFlight(configID: config, entry: first))

        let second = ManualSelectionInFlight(
            group: "G", target: "C", origin: .auto, requestID: UUID(), previousTarget: "A",
            sessionGeneration: 1, startedAt: Date())
        XCTAssertFalse(store.registerInFlight(configID: config, entry: second))
    }

    func testClearInFlightOnlyClearsOwnRequest() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        let requestID = UUID()
        let entry = ManualSelectionInFlight(
            group: "G", target: "B", origin: .user, requestID: requestID, previousTarget: "A",
            sessionGeneration: 1, startedAt: Date())
        _ = store.registerInFlight(configID: config, entry: entry)

        // 其他请求的收束不清除。
        store.clearInFlight(configID: config, group: "G", requestID: UUID())
        XCTAssertTrue(store.isInFlight(configID: config, group: "G", sessionGeneration: 1))

        store.clearInFlight(configID: config, group: "G", requestID: requestID)
        XCTAssertFalse(store.isInFlight(configID: config, group: "G", sessionGeneration: 1))
    }

    /// 会话代次切换后，过期在途登记不作数。
    func testStaleInFlightIgnoredAfterGenerationChange() {
        let store = self.makeStore()
        let config = "/tmp/a.yaml"
        let entry = ManualSelectionInFlight(
            group: "G", target: "B", origin: .user, requestID: UUID(), previousTarget: "A",
            sessionGeneration: 1, startedAt: Date())
        _ = store.registerInFlight(configID: config, entry: entry)

        XCTAssertTrue(store.isInFlight(configID: config, group: "G", sessionGeneration: 1))
        XCTAssertFalse(store.isInFlight(configID: config, group: "G", sessionGeneration: 2))
        XCTAssertFalse(store.inFlightGroups(configID: config, sessionGeneration: 2).contains("G"))

        store.dropStaleInFlight(sessionGeneration: 2)
        XCTAssertFalse(store.isInFlight(configID: config, group: "G", sessionGeneration: 1))
    }

    // MARK: - default-selected YAML 读取

    func testDefaultSelectedMapFromPlainYAML() {
        let yaml = """
        proxies: []
        proxy-groups:
          - name: GOOGLE
            type: select
            proxies: [美国, 日本]
            default-selected: 日本
          - name: 其他
            type: select
            proxies: [A, B]
        """
        let map = ProxyGroupYAMLDefaults.defaultSelectedMap(yaml: yaml)
        XCTAssertEqual(map["GOOGLE"], "日本")
        XCTAssertNil(map["其他"])
    }

    /// lsr 重锚点产物（锚点＋合并键）：语义解析必须能读出。
    func testDefaultSelectedMapFromAnchoredYAML() {
        let yaml = """
        x-group-base: &group-base
          type: select
          default-selected: 美国
        proxy-groups:
          - <<: *group-base
            name: GOOGLE
            proxies: [美国, 日本]
          - <<: *group-base
            name: Second
            proxies: [A, B]
            default-selected: B
        """
        let map = ProxyGroupYAMLDefaults.defaultSelectedMap(yaml: yaml)
        XCTAssertEqual(map["GOOGLE"], "美国")
        XCTAssertEqual(map["Second"], "B")
    }

    func testDefaultSelectedMapUnparseableYAMLIsEmpty() {
        XCTAssertTrue(ProxyGroupYAMLDefaults.defaultSelectedMap(yaml: "!!!not: [yaml").isEmpty)
        XCTAssertTrue(ProxyGroupYAMLDefaults.defaultSelectedMap(yaml: "proxies: []").isEmpty)
    }
}
