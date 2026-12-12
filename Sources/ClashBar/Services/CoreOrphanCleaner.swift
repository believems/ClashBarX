import Darwin
import Foundation
import ProxyHelperShared
import Security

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

/// 孤儿检测纯函数：pgrep 输出解析、ERE 构造、自管 pid 剔除。
enum CoreOrphanDetection {
    /// pgrep 输出解析：每行一个 pid，忽略空行/非数字/非正数，去重升序。
    static func parsePgrepOutput(_ output: String) -> [Int32] {
        let candidates = output
            .components(separatedBy: .newlines)
            .compactMap { line -> Int32? in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : Int32(trimmed)
            }
            .filter { $0 > 0 }
        return Array(Set(candidates)).sorted()
    }

    /// 字面量转 ERE：\.^$[]()|*+?{} 每个元字符前加反斜杠。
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

    /// 锚定 argv[0] 的 pgrep -f 模式："^" + 转义后路径 + "( |$)"。
    /// 锚定到行首避免 tail -f xxx/mihomo.log 之类子串误命中。
    static func pgrepPattern(managedBinaryPath: String) -> String {
        "^" + self.escapeForExtendedRegex(managedBinaryPath) + "( |$)"
    }

    /// 剔除自管 pid（processManager 自身 + ServiceDirectSession 直连内核）后去重升序。
    static func orphanPids(fromCandidatePids: [Int32], excluding: Set<Int32>) -> [Int32] {
        Array(Set(fromCandidatePids.filter { !excluding.contains($0) })).sorted()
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

/// 启动前清理孤儿 mihomo：App 崩溃后内核残留（setuid root 时普通信号可能无效），
/// 且 mihomo 绑定端口失败会静默降级存活，不清理必然双内核。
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

    private static let helperResponseTimeoutSeconds: TimeInterval = 10

    func cleanBeforeLaunch(
        managedBinaryPath: String,
        authorizationPrompt: String,
        protectedPids: Set<Int32>,
        onEvent: @Sendable (Event) -> Void) async throws -> Outcome
    {
        let pattern = CoreOrphanDetection.pgrepPattern(managedBinaryPath: managedBinaryPath)
        let orphans = try await CoreOrphanDetection.orphanPids(
            fromCandidatePids: CoreOrphanDetection.parsePgrepOutput(self.runPgrep(pattern: pattern)),
            excluding: protectedPids)
        guard !orphans.isEmpty else { return Outcome() }

        onEvent(.detected(pids: orphans))

        let strategy = CoreOrphanCleanupPlanner.strategy(
            binaryHasSetuidBit: self.binaryHasSetuidBit(at: managedBinaryPath),
            helperSupportsTermination: self.helperSupportsTermination())

        switch strategy {
        case .directTerminate:
            await self.directTerminate(pids: orphans)
            if await self.hasResidualOrphans(pattern: pattern, excluding: protectedPids) {
                onEvent(.helperEscalatedToAuthorization(reason: "direct termination left residual core processes"))
                try await self.terminateViaAdministrator(
                    pattern: pattern,
                    authorizationPrompt: authorizationPrompt,
                    onEvent: onEvent)
            }
        case .privilegedHelper:
            var failureMessages: [String] = []
            for pid in orphans {
                do {
                    let result = try await self.invokeHelperTerminateProcess(
                        pid: pid,
                        expectedPath: managedBinaryPath)
                    if !result.success {
                        failureMessages.append(result.message ?? "helper failed to terminate pid \(pid)")
                    }
                } catch {
                    failureMessages.append(error.localizedDescription)
                }
            }
            let hasResidual = await self.hasResidualOrphans(pattern: pattern, excluding: protectedPids)
            if !failureMessages.isEmpty || hasResidual {
                let reason: String = if failureMessages.isEmpty {
                    "residual core processes remain after helper termination"
                } else {
                    failureMessages.joined(separator: "; ")
                }
                onEvent(.helperEscalatedToAuthorization(reason: reason))
                try await self.terminateViaAdministrator(
                    pattern: pattern,
                    authorizationPrompt: authorizationPrompt,
                    onEvent: onEvent)
            }
        case .administratorAuthorization:
            try await self.terminateViaAdministrator(
                pattern: pattern,
                authorizationPrompt: authorizationPrompt,
                onEvent: onEvent)
        }

        if await self.hasResidualOrphans(pattern: pattern, excluding: protectedPids) {
            throw CoreOrphanCleanupError.cleanupFailed("residual core processes remain after cleanup")
        }
        onEvent(.terminated(pids: orphans))
        return Outcome(terminatedPids: orphans)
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

            do {
                try process.run()
            } catch {
                throw CoreOrphanCleanupError.cleanupFailed("failed to run pgrep: \(error.localizedDescription)")
            }
            process.waitUntilExit()
            let stdout = String(
                data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8) ?? ""

            // pgrep 退出码：0=命中，1=无命中，均正常返回；≥2 为 pgrep 自身出错，判失败以免漏检后拉新造成双内核。
            switch process.terminationStatus {
            case 0, 1:
                return stdout
            default:
                let stderr = String(
                    data: stderrPipe.fileHandleForReading.readDataToEndOfFile(),
                    encoding: .utf8) ?? ""
                let reason = [stderr, stdout]
                    .first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    ?? "pgrep exited with status \(process.terminationStatus)"
                throw CoreOrphanCleanupError.cleanupFailed(reason)
            }
        }.value
    }

    private func hasResidualOrphans(pattern: String, excluding protectedPids: Set<Int32>) async -> Bool {
        guard let output = try? await self.runPgrep(pattern: pattern) else { return true }
        let candidates = CoreOrphanDetection.parsePgrepOutput(output)
        return !CoreOrphanDetection.orphanPids(fromCandidatePids: candidates, excluding: protectedPids).isEmpty
    }

    private func binaryHasSetuidBit(at path: String) -> Bool {
        let attributes = try? FileManager.default.attributesOfItem(atPath: path)
        guard let permissions = attributes?[.posixPermissions] as? NSNumber else { return false }
        return (permissions.intValue & 0o4000) != 0
    }

    private func helperSupportsTermination() -> Bool {
        guard let installedVersion = ProxyHelperInstaller.installedHelperVersion(),
              installedVersion >= ProxyHelperConstants.helperVersion
        else { return false }
        return FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath)
            && FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
    }

    private func directTerminate(pids: [Int32]) async {
        await Task.detached(priority: .userInitiated) {
            for pid in pids {
                _ = Darwin.kill(pid, SIGTERM)
            }

            var deadline = Date().addingTimeInterval(2.0)
            while Date() < deadline, pids.contains(where: Self.isProcessAlive) {
                usleep(50000)
            }

            let survivors = pids.filter(Self.isProcessAlive)
            guard !survivors.isEmpty else { return }

            for pid in survivors {
                _ = Darwin.kill(pid, SIGKILL)
            }
            deadline = Date().addingTimeInterval(1.0)
            while Date() < deadline, survivors.contains(where: Self.isProcessAlive) {
                usleep(50000)
            }
        }.value
    }

    static func isProcessAlive(_ pid: Int32) -> Bool {
        // EPERM 表示进程仍在但无权限发信号（root 孤儿），按存活处理交上层升级特权路径。
        kill(pid, 0) == 0 || errno == EPERM
    }

    private func terminateViaAdministrator(
        pattern: String,
        authorizationPrompt: String,
        onEvent: @Sendable (Event) -> Void) async throws
    {
        onEvent(.requestingAuthorization)
        let killCommand = Self.adminKillShellCommand(pattern: pattern)
        do {
            if ProxyHelperInstaller.helperSourceAvailable() {
                try await ProxyHelperInstaller.installBundledHelper(
                    prefixCommands: [killCommand],
                    authorizationPrompt: authorizationPrompt)
            } else {
                try await Task.detached(priority: .userInitiated) {
                    try AdministratorShell.run(
                        killCommand,
                        prompt: authorizationPrompt,
                        cancelled: CoreOrphanCleanupError.authorizationDeclined,
                        failed: { CoreOrphanCleanupError.cleanupFailed($0) })
                }.value
            }
        } catch {
            if Self.isAuthorizationCancelled(error) {
                throw CoreOrphanCleanupError.authorizationDeclined
            }
            // 杀命令在授权脚本前缀已执行，安装失败不阻断杀，最终以残留核查为准。
            onEvent(.helperInstallFailed(reason: error.localizedDescription))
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

    static func adminKillShellCommand(pattern: String) -> String {
        let quotedPattern = AdministratorShell.shellQuoted(pattern)
        return """
        clashbar_pids="$(/usr/bin/pgrep -f \(quotedPattern) 2>/dev/null || true)"
        if [ -n "$clashbar_pids" ]; then
            for clashbar_pid in $clashbar_pids; do /bin/kill -TERM "$clashbar_pid" 2>/dev/null || true; done
        fi
        clashbar_wait=0
        while [ "$clashbar_wait" -lt 20 ]; do
            clashbar_left="$(/usr/bin/pgrep -f \(quotedPattern) 2>/dev/null || true)"
            if [ -z "$clashbar_left" ]; then break; fi
            /bin/sleep 0.1
            clashbar_wait=$((clashbar_wait+1))
        done
        clashbar_left="$(/usr/bin/pgrep -f \(quotedPattern) 2>/dev/null || true)"
        if [ -n "$clashbar_left" ]; then
            for clashbar_pid in $clashbar_left; do /bin/kill -KILL "$clashbar_pid" 2>/dev/null || true; done
        fi
        """
    }

    private func invokeHelperTerminateProcess(
        pid: Int32,
        expectedPath: String) async throws -> (success: Bool, message: String?)
    {
        try await withCheckedThrowingContinuation { continuation in
            let connection = self.makeHelperConnection()
            let box = OrphanContinuationBox(continuation)
            let timeoutWorkItem = DispatchWorkItem {
                connection.invalidate()
                box.resume(with: .failure(CoreOrphanCleanupError.cleanupFailed("helper response timed out")))
            }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(
                deadline: .now() + Self.helperResponseTimeoutSeconds,
                execute: timeoutWorkItem)

            guard let helper = connection.remoteObjectProxyWithErrorHandler({ error in
                timeoutWorkItem.cancel()
                connection.invalidate()
                box.resume(with: .failure(CoreOrphanCleanupError.cleanupFailed(error.localizedDescription)))
            }) as? ProxyHelperProtocol else {
                timeoutWorkItem.cancel()
                connection.invalidate()
                box.resume(with: .failure(CoreOrphanCleanupError.cleanupFailed("Unable to create XPC proxy.")))
                return
            }

            helper.terminateProcess(pid: pid, expectedPath: expectedPath) { success, message in
                timeoutWorkItem.cancel()
                defer { connection.invalidate() }
                box.resume(with: .success((success, message)))
            }
        }
    }

    private func makeHelperConnection() -> NSXPCConnection {
        let connection = NSXPCConnection(
            machServiceName: ProxyHelperConstants.machServiceName,
            options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: ProxyHelperProtocol.self)
        if let team = Self.signingTeamIdentifier(at: Bundle.main.bundleURL) {
            connection.setCodeSigningRequirement(
                "anchor apple generic and certificate leaf[subject.OU] = \"\(team)\"")
        }
        connection.activate()
        return connection
    }

    private static func signingTeamIdentifier(at url: URL) -> String? {
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, SecCSFlags(), &staticCode) == errSecSuccess,
              let staticCode
        else { return nil }

        var info: CFDictionary?
        guard SecCodeCopySigningInformation(
            staticCode,
            SecCSFlags(rawValue: kSecCSSigningInformation),
            &info) == errSecSuccess,
            let dict = info as? [String: Any]
        else { return nil }

        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }
}

private final class OrphanContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<(success: Bool, message: String?), Error>?

    init(_ continuation: CheckedContinuation<(success: Bool, message: String?), Error>) {
        self.continuation = continuation
    }

    func resume(with result: Result<(success: Bool, message: String?), Error>) {
        self.lock.lock()
        guard let continuation else {
            self.lock.unlock()
            return
        }
        self.continuation = nil
        self.lock.unlock()

        switch result {
        case let .success(value):
            continuation.resume(returning: value)
        case let .failure(error):
            continuation.resume(throwing: error)
        }
    }
}
