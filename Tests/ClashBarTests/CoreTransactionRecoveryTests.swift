import Foundation
import XCTest
@testable import ClashBar

/// 件B B4：事务记录存取、分阶段失败恢复计划（交换前零次反向交换、交换后最多一次、
/// 状态不明保留现场）与启动对账的幂等。
final class CoreTransactionRecoveryTests: XCTestCase {
    private var stateDirectory: URL!

    override func setUpWithError() throws {
        self.stateDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("core-txn-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: self.stateDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: self.stateDirectory)
    }

    private func record(
        phase: CoreTransactionPhase,
        outcome: CoreTransactionOutcome? = nil,
        firstInstall: Bool = false) -> CoreTransactionRecord
    {
        CoreTransactionRecord(
            transactionID: "txn-1",
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            channel: .stable,
            version: "v1.19.36",
            wasRunning: true,
            isFirstInstall: firstInstall,
            oldFile: firstInstall ? nil : CoreTransactionDigest(contentSHA256: "old-digest", size: 100),
            newFile: CoreTransactionDigest(contentSHA256: "new-digest", size: 120),
            stagedPath: "/tmp/stage",
            managedPath: "/tmp/managed",
            phase: phase,
            outcome: outcome)
    }

    private let oldDigest = CoreTransactionDigest(contentSHA256: "old-digest", size: 100)
    private let newDigest = CoreTransactionDigest(contentSHA256: "new-digest", size: 120)

    // MARK: - Record store

    func testRecordStoreRoundTripsAtomically() throws {
        let store = CoreTransactionRecordStore(stateDirectory: self.stateDirectory)
        XCTAssertNil(store.load())

        try store.save(self.record(phase: .switching))
        XCTAssertEqual(store.load(), self.record(phase: .switching))

        try store.save(self.record(phase: .swapped))
        XCTAssertEqual(store.load()?.phase, .swapped, "重写覆盖旧记录")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.fileURL.path + ".partial"))

        store.clear()
        XCTAssertNil(store.load())
    }

    // MARK: - Failure planner

    /// 交换前失败：零次反向交换。
    func testFailuresBeforeSwapNeverSwapBack() {
        for phase in [CoreTransactionPhase.staged, .validated, .switching] {
            let plan = CoreTransactionFailurePlanner.plan(phase: phase, swapSucceeded: false)
            XCTAssertNotEqual(plan, .swapBackOnce, "交换前失败不得反向交换（\(phase)）")
        }
    }

    /// 交换后失败：最多反向交换一次。
    func testFailureAfterSwapSwapsBackAtMostOnce() {
        for phase in [CoreTransactionPhase.swapped, .verifying] {
            XCTAssertEqual(
                CoreTransactionFailurePlanner.plan(phase: phase, swapSucceeded: true),
                .swapBackOnce, "交换后失败反向一次（\(phase)）")
        }
    }

    /// 交换状态不明／记录与文件不一致：保留现场。
    func testInconclusiveSwapKeepsScene() {
        XCTAssertEqual(CoreTransactionFailurePlanner.plan(phase: .swapped, swapSucceeded: nil), .keepScene)
        XCTAssertEqual(CoreTransactionFailurePlanner.plan(phase: .verifying, swapSucceeded: false), .keepScene)
    }

    // MARK: - Reconciliation

    func testReconcileCommittedTransactionOnlyCleansUp() {
        let decision = CoreTransactionReconciler.decide(
            record: self.record(phase: .committed), managedDigest: self.newDigest)
        XCTAssertEqual(decision, .cleanupStageOnly)

        let aborted = CoreTransactionReconciler.decide(
            record: self.record(phase: .staged, outcome: .aborted), managedDigest: self.oldDigest)
        XCTAssertEqual(aborted, .cleanupStageOnly, "已带 outcome 的记录只收尾（幂等）")
    }

    /// 交换已发生且未提交：按两侧文件对账，优先恢复旧状态。
    func testReconcileUncommittedSwapRestoresOldFile() {
        let decision = CoreTransactionReconciler.decide(
            record: self.record(phase: .verifying), managedDigest: self.newDigest)
        guard case .swapBackOnce = decision else {
            return XCTFail("未提交的交换应反向恢复：\(decision)")
        }

        // 托管位置仍是旧文件（交换实际未生效或被手工换回）：只收尾。
        let stillOld = CoreTransactionReconciler.decide(
            record: self.record(phase: .verifying), managedDigest: self.oldDigest)
        XCTAssertEqual(stillOld, .cleanupStageOnly)
    }

    func testReconcileBeforeSwapKeepsOldFileInPlace() {
        XCTAssertEqual(
            CoreTransactionReconciler.decide(record: self.record(phase: .switching), managedDigest: self.oldDigest),
            .cleanupStageOnly)
        XCTAssertEqual(
            CoreTransactionReconciler.decide(record: self.record(phase: .staged), managedDigest: nil),
            .cleanupStageOnly)
    }

    /// 身份不明：保留现场、不盲目再交换。
    func testReconcileInconclusiveIdentityKeepsScene() {
        let foreign = CoreTransactionDigest(contentSHA256: "foreign", size: 1)
        guard case .keepSceneAndReport = CoreTransactionReconciler.decide(
            record: self.record(phase: .verifying), managedDigest: foreign)
        else {
            return XCTFail("身份不明应保留现场")
        }

        guard case .keepSceneAndReport = CoreTransactionReconciler.decide(
            record: self.record(phase: .switching), managedDigest: foreign)
        else {
            return XCTFail("交换前托管文件已变化也应保留现场")
        }
    }

    /// 首装单独辨认：目标未落位＝只收尾；落位且等于候选＝收尾；其他身份＝保留现场。
    func testReconcileFirstInstallSeparately() {
        XCTAssertEqual(
            CoreTransactionReconciler.decide(
                record: self.record(phase: .staged, firstInstall: true),
                managedDigest: nil),
            .cleanupStageOnly)
        XCTAssertEqual(
            CoreTransactionReconciler.decide(
                record: self.record(phase: .staged, firstInstall: true),
                managedDigest: self.newDigest),
            .cleanupStageOnly)
        guard case .keepSceneAndReport = CoreTransactionReconciler.decide(
            record: self.record(phase: .staged, firstInstall: true), managedDigest: self.oldDigest)
        else {
            return XCTFail("首装期间的未知文件应保留现场")
        }
    }

    /// 对账幂等：未提交的交换对账后写 outcome，再对账只收尾。
    /// C1：`rolledBack` 只在交换回成功后写——未提交的交换在 outcome 为空时对账必然
    /// 返回 swapBackOnce（不删暂存侧旧内核）；写 outcome 之后才落 cleanupStageOnly（幂等）。
    func testReconciliationIsIdempotentAfterOutcomeWritten() throws {
        let store = CoreTransactionRecordStore(stateDirectory: self.stateDirectory)
        try store.save(self.record(phase: .verifying))

        // 交换回尚未发生（outcome 为空）：对账必须反向恢复，绝不能只收尾删暂存。
        let first = try CoreTransactionReconciler.decide(record: XCTUnwrap(store.load()), managedDigest: self.newDigest)
        guard case .swapBackOnce = first else { return XCTFail("未提交的交换应反向恢复") }

        // 交换回成功后写 outcome：再对账只收尾、不再交换。
        var applied = try XCTUnwrap(store.load())
        applied.outcome = .rolledBack
        try store.save(applied)
        XCTAssertEqual(
            try CoreTransactionReconciler.decide(record: XCTUnwrap(store.load()), managedDigest: self.newDigest),
            .cleanupStageOnly)
    }

    /// C1：交换回失败后崩溃（outcome 仍为空、暂存侧仍是唯一旧核副本）——
    /// 下次启动对账重新尝试交换回，而不是只收尾删暂存。
    func testReconciliationRetriesSwapBackAfterFailedRollbackCrash() {
        let decision = CoreTransactionReconciler.decide(
            record: self.record(phase: .verifying), managedDigest: self.newDigest)
        guard case .swapBackOnce = decision else {
            return XCTFail("交换回失败后崩溃，下次对账应重新尝试交换回：\(decision)")
        }

        // 崩溃窗口后记录未被写成 rolledBack（outcome 仍空）：再判仍为 swapBackOnce。
        let decisionAgain = CoreTransactionReconciler.decide(
            record: self.record(phase: .swapped), managedDigest: self.newDigest)
        guard case .swapBackOnce = decisionAgain else {
            return XCTFail("outcome 为空时对账不得只收尾（会删除唯一旧核副本）：\(decisionAgain)")
        }
    }
}
