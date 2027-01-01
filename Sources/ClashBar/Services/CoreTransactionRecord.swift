import CryptoKit
import Darwin
import Foundation

// v1.5 件B B4（CORE_UPGRADE_SPEC r10）：可恢复的事务记录——破坏性动作前写意图、
// 动作后写结果并原子落盘；下次启动在自动启动、目录补位和守护之前按两侧文件对账。

/// 事务阶段（只记录破坏性边界）：switching 之前失败＝未交换；swapped 之后＝已交换。
enum CoreTransactionPhase: String, Codable, Equatable, Sendable, Comparable {
    /// 候选已暂存并校验（Mach-O／摘要）。尚无破坏性动作。
    case staged
    /// 试跑通过、最终产物已固定。尚无破坏性动作。
    case validated
    /// 已写切换意图：即将停核。停核后、交换前。
    case switching
    /// 已交换（破坏性动作已发生，旧核在暂存侧）。新核未验收。
    case swapped
    /// 新核已启动、就绪验收中。
    case verifying
    /// 已提交（全部验收通过，新通道与运行指纹已写入）。
    case committed

    /// 是否已越过交换边界（失败恢复按此分阶段）。
    var hasSwapped: Bool {
        self == .swapped || self == .verifying
    }

    private var order: Int {
        switch self {
        case .staged: 0
        case .validated: 1
        case .switching: 2
        case .swapped: 3
        case .verifying: 4
        case .committed: 5
        }
    }

    static func < (lhs: CoreTransactionPhase, rhs: CoreTransactionPhase) -> Bool {
        lhs.order < rhs.order
    }
}

enum CoreTransactionOutcome: String, Codable, Equatable, Sendable {
    case committed
    case rolledBack
    case aborted
}

/// 文件内容身份：二进制内容 SHA256＋大小（区分资产摘要与二进制摘要，R10）。
struct CoreTransactionDigest: Codable, Equatable, Sendable {
    let contentSHA256: String
    let size: Int64
}

/// 一次本地内核写事务的可恢复记录：不含凭据或订阅内容。
struct CoreTransactionRecord: Codable, Equatable, Sendable {
    let transactionID: String
    let startedAt: Date
    let channel: CoreReleaseChannel
    let version: String
    let wasRunning: Bool
    let isFirstInstall: Bool
    /// 旧核身份（首装为 nil）。
    let oldFile: CoreTransactionDigest?
    let newFile: CoreTransactionDigest
    let stagedPath: String
    let managedPath: String
    var phase: CoreTransactionPhase
    var outcome: CoreTransactionOutcome?
}

/// 事务记录存储：`state/core-upgrade-transaction.json`，原子落盘（.partial + rename）。
struct CoreTransactionRecordStore: @unchecked Sendable {
    let fileURL: URL
    let fileManager: FileManager

    init(stateDirectory: URL, fileManager: FileManager = .default) {
        self.fileURL = stateDirectory.appendingPathComponent(
            "core-upgrade-transaction.json", isDirectory: false)
        self.fileManager = fileManager
    }

    func load() -> CoreTransactionRecord? {
        guard let data = try? Data(contentsOf: self.fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CoreTransactionRecord.self, from: data)
    }

    /// 落盘（M4）：`.partial` 原子写 → fsync 文件 → POSIX rename（原子覆盖）→
    /// fsync 目录。设计稿 B4 把断电列入恢复场景：rename 前后各 fsync 一次，
    /// 崩溃窗口内要么读到旧记录、要么读到新记录，不会读到半截或丢失目录项。
    func save(_ record: CoreTransactionRecord) throws {
        try self.fileManager.createDirectory(
            at: self.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(record)
        let partialURL = URL(fileURLWithPath: self.fileURL.path + ".partial")
        try data.write(to: partialURL, options: .atomic)
        Self.fsyncItem(atPath: partialURL.path)
        // POSIX rename 对已存在目标是原子覆盖；目标首次落位同样原子。
        let renameResult = partialURL.path.withCString { from in
            self.fileURL.path.withCString { to in rename(from, to) }
        }
        guard renameResult == 0 else {
            throw CocoaError(.fileWriteUnknown, userInfo: [
                NSFilePathErrorKey: self.fileURL.path,
                NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(errno)),
            ])
        }
        Self.fsyncItem(atPath: self.fileURL.deletingLastPathComponent().path)
    }

    private static func fsyncItem(atPath path: String) {
        let descriptor = open(path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        _ = fsync(descriptor)
        close(descriptor)
    }

    func clear() {
        try? self.fileManager.removeItem(at: self.fileURL)
    }
}

// MARK: - Failure planner

/// 失败恢复计划（B4 分阶段）：交换前失败零次反向交换；交换后失败最多反向一次；
/// 交换状态不明保留现场。
enum CoreTransactionRecoveryPlan: Equatable, Sendable {
    /// 未停核或已停核未交换：不反向交换，恢复暂停的服务即可；托管位置仍是旧文件。
    case restorePreviousState
    /// 已停核、交换未发生或失败：核对托管位置仍是旧文件，直接恢复旧核与原状态。
    case restoreOldCoreInPlace
    /// 已交换且新核未就绪／验收失败：先停新核，两边身份正确才反向交换一次。
    case swapBackOnce
    /// 交换状态不明、回滚失败或身份不符：保留现场、停止自动动作并提示恢复路径。
    case keepScene
}

enum CoreTransactionFailurePlanner {
    /// swapSucceeded：nil＝交换调用结果不明（崩溃／断电窗口）；true＝已交换；false＝确认未交换。
    static func plan(phase: CoreTransactionPhase, swapSucceeded: Bool?) -> CoreTransactionRecoveryPlan {
        // 已提交的事务没有失败恢复可做。
        if phase == .committed { return .restorePreviousState }

        if phase.hasSwapped {
            // 已越过交换边界：交换结果明确为 false 意味着记录与文件状态不一致，保守保留现场。
            guard swapSucceeded == true else { return .keepScene }
            return .swapBackOnce
        }
        // 交换前：switching（已停核）恢复旧核；更早阶段未动文件。
        return phase >= .switching ? .restoreOldCoreInPlace : .restorePreviousState
    }
}

// MARK: - Startup reconciliation

enum CoreTransactionReconcileDecision: Equatable, Sendable {
    /// 记录已提交或托管位置仍是旧文件／首装未落位：只清理私有暂存目录。
    case cleanupStageOnly
    /// 托管位置是新文件且事务未提交：反向交换一次，恢复旧核。
    case swapBackOnce(reason: String)
    /// 两边身份都不能确认：保留现场、停止自动动作并提示恢复路径。
    case keepSceneAndReport(reason: String)
}

enum CoreTransactionReconciler {
    /// 纯判定：按记录阶段、两侧摘要与托管位置实际摘要对账。幂等——已带 outcome 的
    /// 记录只收尾；判定结果应用后由调用方写 outcome／清记录，重复调用落 cleanupStageOnly。
    static func decide(
        record: CoreTransactionRecord,
        managedDigest: CoreTransactionDigest?) -> CoreTransactionReconcileDecision
    {
        if record.outcome != nil || record.phase == .committed {
            return .cleanupStageOnly
        }

        if record.isFirstInstall {
            // 首装未提交：目标不该存在（独占安装只对「目标不存在」负责）；
            // 已存在且等于候选说明安装已落位但未走完收尾，属于可收尾形态。
            if let managedDigest {
                return managedDigest == record.newFile
                    ? .cleanupStageOnly : .keepSceneAndReport(reason: "managed file changed during first install")
            }
            return .cleanupStageOnly
        }

        guard let oldFile = record.oldFile else {
            return .keepSceneAndReport(reason: "transaction record has no baseline digest")
        }

        if record.phase.hasSwapped {
            if let managedDigest, managedDigest == record.newFile {
                // 交换已发生且未提交：优先恢复旧状态（反向交换一次）。
                return .swapBackOnce(reason: "uncommitted swap detected")
            }
            if let managedDigest, managedDigest == oldFile {
                // 托管位置仍是旧文件（交换后被手工换回或交换实际未生效）：只收尾。
                return .cleanupStageOnly
            }
            return .keepSceneAndReport(reason: "managed file identity is inconclusive")
        }

        // 交换未发生：托管位置应是旧核。
        if let managedDigest, managedDigest != oldFile {
            return .keepSceneAndReport(reason: "managed file changed before swap")
        }
        return .cleanupStageOnly
    }
}
