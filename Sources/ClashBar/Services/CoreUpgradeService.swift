import CryptoKit
import Darwin
import Foundation

// v1.5 件B（CORE_UPGRADE_SPEC r10）：本地内核安装与事务升级的原语层——文件身份检查、
// 独占安装（目标不存在才落位）、同卷 renamex_np(RENAME_SWAP) 原子交换与版本比对决策。
// 下载与供应链校验复用件A 的 CoreInstallationService；编排见 AppViewModel+CoreTransaction。

/// 托管内核文件身份：lstat 语义（不跟随符号链接）＋内容摘要。
struct ManagedCoreFileFacts: Equatable, Sendable {
    let url: URL
    let exists: Bool
    let isRegularFile: Bool
    let isSymbolicLink: Bool
    let ownerUID: UInt32?
    let sizeBytes: Int64?
    /// 文件内容 SHA256（十六进制小写）；不存在或不可读时为 nil。
    let contentSHA256: String?

    var digest: CoreTransactionDigest? {
        guard let contentSHA256, let sizeBytes else { return nil }
        return CoreTransactionDigest(contentSHA256: contentSHA256, size: sizeBytes)
    }
}

enum CoreUpgradeFileError: Error, Equatable, LocalizedError {
    case notFound(path: String)
    case symbolicLink(path: String)
    case notRegularFile(path: String)
    case unexpectedOwner(path: String, uid: UInt32)
    case controlDirectoryNotWritable(path: String)
    case targetAlreadyExists(path: String)
    case differentVolume(staged: String, target: String)
    case digestMismatch(path: String, expected: String, actual: String)
    case installFailed(path: String, errno: Int32)
    case swapFailed(path: String, errno: Int32)

    var errorDescription: String? {
        switch self {
        case let .notFound(path):
            "Managed core file is missing: \(path)"
        case let .symbolicLink(path):
            "Managed core path is a symbolic link: \(path)"
        case let .notRegularFile(path):
            "Managed core path is not a regular file: \(path)"
        case let .unexpectedOwner(path, uid):
            "Managed core file is owned by uid \(uid): \(path)"
        case let .controlDirectoryNotWritable(path):
            "The managed core directory is not writable: \(path)"
        case let .targetAlreadyExists(path):
            "A managed core file already exists: \(path)"
        case let .differentVolume(staged, target):
            "Staged file and managed core are on different volumes: \(staged) vs \(target)"
        case let .digestMismatch(path, expected, actual):
            "Managed core digest mismatch at \(path): expected \(expected), got \(actual)"
        case let .installFailed(path, code):
            "Exclusive install failed at \(path): errno \(code)"
        case let .swapFailed(path, code):
            "Atomic swap failed at \(path): errno \(code)"
        }
    }
}

/// 件B 原语服务：纯 struct，无 UI 依赖，可用临时目录单测。
struct CoreUpgradeService: @unchecked Sendable {
    /// Darwin renamex_np 的 RENAME_SWAP 标志（同卷原子交换两个路径的内容）。
    private static let RENAME_SWAP: UInt32 = 0x02

    let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    // MARK: - File identity

    /// 采集文件身份；computeDigest 为 false 时跳过内容摘要（仅比较身份字段的场景）。
    func fileFacts(at url: URL, computeDigest: Bool = true) -> ManagedCoreFileFacts {
        var st = stat()
        let statResult = lstat(url.path, &st)
        guard statResult == 0 else {
            return ManagedCoreFileFacts(
                url: url,
                exists: false,
                isRegularFile: false,
                isSymbolicLink: false,
                ownerUID: nil,
                sizeBytes: nil,
                contentSHA256: nil)
        }

        let mode = st.st_mode
        let isSymbolicLink = (mode & S_IFMT) == S_IFLNK
        // 符号链接身份不确定：不取内容摘要（Data 读取会跟随链接指向的目标）。
        let digest = computeDigest && !isSymbolicLink ? Self.contentSHA256(atPath: url.path) : nil
        return ManagedCoreFileFacts(
            url: url,
            exists: true,
            isRegularFile: (mode & S_IFMT) == S_IFREG,
            isSymbolicLink: isSymbolicLink,
            ownerUID: UInt32(st.st_uid),
            sizeBytes: Int64(st.st_size),
            contentSHA256: digest)
    }

    /// 身份确定的受控常规文件：存在、非常规符号链接、属主为当前用户或 root（TUN 授权形态）。
    /// expectedSHA256 非空时核对实际内容摘要。
    static func validateControllableFile(_ facts: ManagedCoreFileFacts, expectedSHA256: String?) throws {
        guard facts.exists else { throw CoreUpgradeFileError.notFound(path: facts.url.path) }
        guard !facts.isSymbolicLink else { throw CoreUpgradeFileError.symbolicLink(path: facts.url.path) }
        guard facts.isRegularFile else { throw CoreUpgradeFileError.notRegularFile(path: facts.url.path) }
        if let uid = facts.ownerUID {
            let currentUID = getuid()
            guard uid == currentUID || uid == 0 else {
                throw CoreUpgradeFileError.unexpectedOwner(path: facts.url.path, uid: uid)
            }
        }
        if let expected = expectedSHA256 {
            guard facts.contentSHA256 == expected else {
                throw CoreUpgradeFileError.digestMismatch(
                    path: facts.url.path, expected: expected, actual: facts.contentSHA256 ?? "")
            }
        }
    }

    // MARK: - Exclusive install

    /// 独占安装：目标不存在才落位（link 原子建立，EEXIST 即并发放入），绝不覆盖或交换。
    /// 落位后移除暂存侧路径（内容由目标 inode 持有），返回目标位置的最终身份。
    func installExclusively(from stagedBinary: URL, to target: URL) throws -> ManagedCoreFileFacts {
        let stagedFacts = self.fileFacts(at: stagedBinary)
        try Self.validateControllableFile(stagedFacts, expectedSHA256: nil)
        guard Self.isSameVolume(stagedBinary, target) else {
            throw CoreUpgradeFileError.differentVolume(staged: stagedBinary.path, target: target.path)
        }
        let controlDirectory = target.deletingLastPathComponent()
        guard self.fileManager.isWritableFile(atPath: controlDirectory.path) else {
            throw CoreUpgradeFileError.controlDirectoryNotWritable(path: controlDirectory.path)
        }

        let linkResult = stagedBinary.path.withCString { source in
            target.path.withCString { destination in link(source, destination) }
        }
        guard linkResult == 0 else {
            if errno == EEXIST {
                throw CoreUpgradeFileError.targetAlreadyExists(path: target.path)
            }
            throw CoreUpgradeFileError.installFailed(path: target.path, errno: errno)
        }

        let installed = self.fileFacts(at: target)
        try? self.fileManager.removeItem(at: stagedBinary)
        return installed
    }

    // MARK: - Atomic swap

    /// 同卷原子交换（RENAME_SWAP）：成功后旧文件在暂存侧路径、新文件在目标路径。
    /// 两侧均须为受控常规文件；目标不存在时报错（不得借交换创建目标）。
    func swapFiles(at stagedBinary: URL, with target: URL) throws {
        let stagedFacts = self.fileFacts(at: stagedBinary)
        let targetFacts = self.fileFacts(at: target)
        try Self.validateControllableFile(stagedFacts, expectedSHA256: nil)
        try Self.validateControllableFile(targetFacts, expectedSHA256: nil)
        guard Self.isSameVolume(stagedBinary, target) else {
            throw CoreUpgradeFileError.differentVolume(staged: stagedBinary.path, target: target.path)
        }
        let controlDirectory = target.deletingLastPathComponent()
        guard self.fileManager.isWritableFile(atPath: controlDirectory.path) else {
            throw CoreUpgradeFileError.controlDirectoryNotWritable(path: controlDirectory.path)
        }

        let swapResult = stagedBinary.path.withCString { from in
            target.path.withCString { to in renamex_np(from, to, Self.RENAME_SWAP) }
        }
        guard swapResult == 0 else {
            throw CoreUpgradeFileError.swapFailed(path: target.path, errno: errno)
        }
    }

    // MARK: - Stage directory

    /// 托管目录同卷下独占新建的私有暂存目录：绝不复用托管根或已有备份目录。
    func makePrivateStageDirectory(beside controlRoot: URL) throws -> URL {
        var rootSt = stat()
        guard stat(controlRoot.path, &rootSt) == 0 else {
            throw CoreUpgradeFileError.notFound(path: controlRoot.path)
        }
        let parent = controlRoot.deletingLastPathComponent()
        guard self.fileManager.isWritableFile(atPath: parent.path) else {
            throw CoreUpgradeFileError.controlDirectoryNotWritable(path: parent.path)
        }
        let directory = parent.appendingPathComponent(
            "core-upgrade-stage-\(UUID().uuidString)", isDirectory: true)
        try self.fileManager.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    /// 只删除自建的暂存目录：目录名须为 `core-upgrade-stage-<UUID>` 完整形态，
    /// 同前缀的其他目录（托管内容、备份目录）不动。
    func removeStageDirectory(_ directory: URL) {
        let name = directory.lastPathComponent
        let prefix = "core-upgrade-stage-"
        guard name.hasPrefix(prefix) else { return }
        let suffix = name.dropFirst(prefix.count)
        guard suffix.count == 36, suffix.split(separator: "-").count == 5 else { return }
        try? self.fileManager.removeItem(at: directory)
    }

    /// 同卷判定：优先比较文件自身，其次比较各自父目录（目标尚不存在时）。
    static func isSameVolume(_ lhs: URL, _ rhs: URL) -> Bool {
        guard let left = deviceID(of: lhs), let right = deviceID(of: rhs) else { return false }
        return left == right
    }

    static func contentSHA256(atPath path: String) -> String? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func deviceID(of url: URL) -> UInt64? {
        var st = stat()
        if stat(url.path, &st) == 0 { return UInt64(st.st_dev) }
        var parentSt = stat()
        if stat(url.deletingLastPathComponent().path, &parentSt) == 0 {
            return UInt64(parentSt.st_dev)
        }
        return nil
    }
}

// MARK: - Version decision

enum CoreUpgradeTrigger: Equatable, Sendable {
    /// 用户显式点击（升级 / 切通道 / 换回官方构建）：同版本不同来源不能被版本串拦截。
    case userInitiated
    /// 打开面板的节流检查：只提示，不执行替换。
    case backgroundCheck
}

enum CoreUpgradeDecision: Equatable, Sendable {
    /// 已是最新（可向用户显示）。
    case alreadyCurrent
    /// 需要更新。
    case needsUpdate
    /// 无法比较：不显示「已是最新」，用户显式触发时允许继续（下载后按内容摘要判定）。
    case incomparable
}

extension CoreUpgradeService {
    /// 暂存前的版本判定。后台检查用版本层面比较（节流只提示，不静默替换自备内核）；
    /// 用户显式触发不做版本串拦截（换通道、换回官方构建、同版本换来源），
    /// 只有不可比且无从判定时按 incomparable 处理，由后续内容比对收口。
    static func decideUpgrade(
        candidate: CoreReleaseCandidate,
        runningVersion: String?,
        trigger: CoreUpgradeTrigger) -> CoreUpgradeDecision
    {
        guard let runningVersion, !runningVersion.isEmpty,
              let alreadyCurrent = CoreInstallationService.isAlreadyCurrent(
                  candidate: candidate,
                  runningVersion: runningVersion)
        else { return .incomparable }

        switch trigger {
        case .backgroundCheck:
            return alreadyCurrent ? .alreadyCurrent : .needsUpdate
        case .userInitiated:
            // 显式触发交由暂存后的二进制内容比对裁决（同内容=已是最新，不同来源=继续）。
            return alreadyCurrent ? .incomparable : .needsUpdate
        }
    }

    /// 暂存后的内容裁决：候选二进制与当前托管二进制内容一致则已是最新，
    /// 不一致（同版本不同来源、第三方自报相同版本）不得被版本串拦截。
    static func decideAfterStaging(
        stagedBinarySHA256: String?,
        currentManagedBinarySHA256: String?) -> CoreUpgradeDecision
    {
        switch (stagedBinarySHA256, currentManagedBinarySHA256) {
        case let (staged?, current?):
            staged == current ? .alreadyCurrent : .needsUpdate
        default:
            .incomparable
        }
    }
}
