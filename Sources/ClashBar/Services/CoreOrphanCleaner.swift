import Darwin
import Foundation
import ProxyHelperShared

/// 孤儿内核清理路由决策（纯逻辑）：setuid 位 × helper 可用性 → 三分支。
enum CoreOrphanCleanupPlanner {
    enum Strategy: Equatable {
        case directTerminate
        case privilegedHelper
        case administratorAuthorization
    }

    static func strategy(binaryHasSetuidBit: Bool, helperSupportsTermination: Bool) -> Strategy {
        if !binaryHasSetuidBit { return .directTerminate }
        return helperSupportsTermination ? .privilegedHelper : .administratorAuthorization
    }
}

enum CoreOrphanDetection {
    static func parsePgrepOutput(_ output: String) -> [Int32] {
        let candidates = output
            .components(separatedBy: .newlines)
            .compactMap { Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { $0 > 0 }
        return Array(Set(candidates)).sorted()
    }

    static func escapeForExtendedRegex(_ literal: String) -> String {
        let metacharacters: Set<Character> = [
            "\\", ".", "^", "$", "[", "]", "(", ")", "|", "*", "+", "?", "{", "}",
        ]
        var escaped = ""
        for character in literal {
            if metacharacters.contains(character) {
                escaped.append("\\")
            }
            escaped.append(character)
        }
        return escaped
    }

    static func pgrepPattern(managedBinaryPath: String) -> String {
        "^" + self.escapeForExtendedRegex(managedBinaryPath) + "( |$)"
    }

    static func orphanPids(fromCandidatePids: [Int32], excluding: Set<Int32>) -> [Int32] {
        Array(Set(fromCandidatePids.filter { $0 > 1 && !excluding.contains($0) })).sorted()
    }

    static func isManagedProcess(_ process: CoreProcessInfo, managedBinaryPath: String) -> Bool {
        guard process.pid > 1, process.startTime > 0, let path = process.executablePath,
              process.uid == getuid() || process.uid == 0 else { return false }
        return URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
            == URL(fileURLWithPath: managedBinaryPath).resolvingSymlinksInPath().standardizedFileURL.path
    }

    static func matches(_ current: CoreProcessInfo, recorded: CoreProcessInfo) -> Bool {
        current.pid == recorded.pid && current.startTime == recorded.startTime
            && current.uid == recorded.uid
            && CoreProcessIdentity.normalizedPath(current.executablePath)
            == CoreProcessIdentity.normalizedPath(recorded.executablePath)
    }
}

enum CoreOrphanCleanupError: LocalizedError, Equatable {
    case authorizationDeclined
    case cleanupFailed(String)

    var errorDescription: String? {
        switch self {
        case .authorizationDeclined:
            "已取消管理员授权，未清理残留内核进程。 / " +
                "Administrator authorization was cancelled; the residual core process was not cleaned."
        case let .cleanupFailed(reason):
            "清理残留内核进程失败: \(reason) / Failed to clean the residual core process: \(reason)"
        }
    }
}

struct CoreOrphanCleaner: Sendable {
    enum Event: Sendable {
        case detected(pids: [Int32])
        case requestingAuthorization
        case helperEscalatedToAuthorization(reason: String)
        case terminated(pids: [Int32])
        case helperInstallFailed(reason: String)
    }

    struct Outcome: Sendable, Equatable {
        var terminatedPids: [Int32] = []
    }

    func cleanBeforeLaunch(
        managedBinaryPath: String,
        authorizationPrompt: String,
        protectedPids: Set<Int32>,
        onEvent: @Sendable (Event) -> Void) async throws -> Outcome
    {
        let pattern = CoreOrphanDetection.pgrepPattern(managedBinaryPath: managedBinaryPath)
        let candidates = try await CoreOrphanDetection.orphanPids(
            fromCandidatePids: CoreOrphanDetection.parsePgrepOutput(self.runPgrep(pattern: pattern)),
            excluding: protectedPids)
        var orphans: [CoreProcessInfo] = []
        for pid in candidates {
            guard let process = CoreProcessIdentity.snapshot(pid: pid) else {
                if CoreProcessIdentity.isRunning(pid: pid) {
                    throw CoreOrphanCleanupError.cleanupFailed("Cannot verify process identity for pid \(pid)")
                }
                continue
            }
            if CoreOrphanDetection.isManagedProcess(process, managedBinaryPath: managedBinaryPath) {
                orphans.append(process)
            }
        }
        guard !orphans.isEmpty else { return Outcome() }

        let pids = orphans.map(\.pid)
        onEvent(.detected(pids: pids))
        let strategy = CoreOrphanCleanupPlanner.strategy(
            binaryHasSetuidBit: self.binaryHasSetuidBit(at: managedBinaryPath),
            helperSupportsTermination: self.helperSupportsTermination())

        if strategy != .administratorAuthorization {
            let failures = await self.terminate(orphans)
            if try self.remainingProcesses(orphans).isEmpty {
                onEvent(.terminated(pids: pids))
                return Outcome(terminatedPids: pids)
            }
            onEvent(.helperEscalatedToAuthorization(reason: failures.joined(separator: "; ")))
        }

        onEvent(.requestingAuthorization)
        do {
            // 授权只安装 Helper；终止仍走带启动时间和可执行路径校验的 XPC，绝不按正则批量杀。
            // 件N（评审 I1）：与系统代理开关同一条事务化安装入口，提交确认两路同权。
            let installer = ConfirmedHelperInstaller(
                probe: { await Self.probeNewHelperAcknowledges() },
                authorizationPrompt: authorizationPrompt)
            let outcome = try await installer.install()
            guard case .confirmed = outcome else {
                throw CoreOrphanCleanupError.cleanupFailed(Self.installNotConfirmedReason(outcome))
            }
        } catch {
            if Self.isAuthorizationCancelled(error) {
                throw CoreOrphanCleanupError.authorizationDeclined
            }
            onEvent(.helperInstallFailed(reason: error.localizedDescription))
            throw error
        }

        let remaining = try self.remainingProcesses(orphans)
        let failures = await self.terminate(remaining)
        guard try self.remainingProcesses(orphans).isEmpty else {
            throw CoreOrphanCleanupError.cleanupFailed(failures.joined(separator: "; "))
        }
        onEvent(.terminated(pids: pids))
        return Outcome(terminatedPids: pids)
    }

    private func runPgrep(pattern: String) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
            process.arguments = ["-f", pattern]
            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe
            try process.run()
            process.waitUntilExit()
            let stdout = String(data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            switch process.terminationStatus {
            case 0, 1:
                return stdout
            default:
                let stderr = String(
                    data: stderrPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                throw CoreOrphanCleanupError.cleanupFailed("pgrep failed: \(stderr)")
            }
        }.value
    }

    private func remainingProcesses(_ processes: [CoreProcessInfo]) throws -> [CoreProcessInfo] {
        try processes.filter { recorded in
            guard let current = CoreProcessIdentity.snapshot(pid: recorded.pid) else {
                if CoreProcessIdentity.isRunning(pid: recorded.pid) {
                    throw CoreOrphanCleanupError.cleanupFailed("Cannot verify process identity for pid \(recorded.pid)")
                }
                return false
            }
            return CoreOrphanDetection.matches(current, recorded: recorded)
        }
    }

    private func terminate(_ processes: [CoreProcessInfo]) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            let terminator = SystemCoreProcessTerminator()
            var failures: [String] = []
            for process in processes {
                do {
                    try terminator.terminate(process, gracePeriod: 2)
                } catch {
                    failures.append(error.localizedDescription)
                }
            }
            return failures
        }.value
    }

    private func binaryHasSetuidBit(at path: String) -> Bool {
        let attributes = try? FileManager.default.attributesOfItem(atPath: path)
        guard let permissions = attributes?[.posixPermissions] as? NSNumber else { return false }
        return permissions.intValue & 0o4000 != 0
    }

    private func helperSupportsTermination() -> Bool {
        guard let installedVersion = ProxyHelperInstaller.installedHelperVersion(),
              installedVersion >= ProxyHelperConstants.helperVersion else { return false }
        return FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath)
            && FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
    }

    /// 件N（评审 I1）：孤儿清理路径对新 Helper 的应答核对——XPC ping，带超时上限。
    /// 信号量等待在独立线程执行，不占协作线程。
    private static func probeNewHelperAcknowledges() async -> Bool {
        await Task.detached(priority: .userInitiated) {
            ProxyHelperProcessClient().ping(timeout: 5)
        }.value
    }

    private static func installNotConfirmedReason(_ outcome: HelperInstallOutcome) -> String {
        switch outcome {
        case .confirmed:
            "Helper install was not confirmed."
        case let .rolledBack(reason):
            "Helper install was rolled back: \(reason)"
        case let .rollbackFailed(reason, backupDirectory) where backupDirectory.isEmpty:
            // 无备份（首装）时不存在备份目录，不报路径。
            "Helper install rollback did not complete (no backup was taken; new files may remain): \(reason)"
        case let .rollbackFailed(reason, backupDirectory):
            "Helper install rollback did not complete (backup at \(backupDirectory)): \(reason)"
        }
    }

    static func isAuthorizationCancelled(_ error: Error) -> Bool {
        if let cleanupError = error as? CoreOrphanCleanupError {
            return cleanupError == .authorizationDeclined
        }
        if let proxyError = error as? SystemProxyServiceError,
           case .helperAuthorizationCancelled = proxyError
        {
            return true
        }
        return false
    }
}
