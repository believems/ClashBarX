import Darwin
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

final class CoreOrphanCleanupTests: XCTestCase {
    func testCleanupLeavesForeignProcessWithMatchingControllerArgumentRunning() async throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let controller = "127.0.0.1:\(Int.random(in: 49152...65535))"
        let foreignCode = "import time; time.sleep(30)"
        let foreign = Process()
        foreign.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        foreign.arguments = ["-I", "-c", foreignCode, "-ext-ctl", controller]
        foreign.standardOutput = FileHandle.nullDevice
        foreign.standardError = FileHandle.nullDevice
        try foreign.run()
        defer { self.stop(foreign) }
        // 外部进程对 pgrep 可见后再清理：若进程尚未可见，「未被误杀」的断言会空过。
        // /usr/bin/python3 是跳板，exec 后 argv[0] 会换成真实解释器路径，故模式取参数段（跳转前后稳定且唯一）。
        let foreignPattern = CoreOrphanDetection.escapeForExtendedRegex("\(foreignCode) -ext-ctl \(controller)")
        await self.waitForPgrepVisibility(of: foreign, pattern: foreignPattern)

        let outcome = try await CoreOrphanCleaner().cleanBeforeLaunch(
            managedBinaryPath: directories.managedMihomoBinaryURL.path,
            authorizationPrompt: "test",
            protectedPids: [],
            onEvent: { _ in })

        XCTAssertTrue(foreign.isRunning, "相同控制器参数不构成本应用的进程归属证明")
        XCTAssertTrue(outcome.terminatedPids.isEmpty)
    }

    func testCleanupTerminatesManagedOrphanAndPreservesProtectedProcess() async throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let binary = directories.managedMihomoBinaryURL
        try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: binary)
        let orphan = try await self.launch(binary)
        let protected = try await self.launch(binary)
        defer { self.stop(orphan); self.stop(protected) }

        let outcome = try await CoreOrphanCleaner().cleanBeforeLaunch(
            managedBinaryPath: binary.path,
            authorizationPrompt: "test",
            protectedPids: [protected.processIdentifier],
            onEvent: { _ in })

        XCTAssertFalse(orphan.isRunning)
        XCTAssertTrue(protected.isRunning)
        XCTAssertEqual(outcome.terminatedPids, [orphan.processIdentifier])
    }

    func testManagedProcessRequiresExecutableIdentityAndExpectedUser() {
        let path = "/tmp/ClashBarX/core/mihomo"
        let process = CoreProcessInfo(pid: 42, startTime: 123, executablePath: path, uid: getuid())
        XCTAssertTrue(CoreOrphanDetection.isManagedProcess(process, managedBinaryPath: path))
        XCTAssertFalse(CoreOrphanDetection.isManagedProcess(process, managedBinaryPath: "/tmp/Other/core/mihomo"))
        XCTAssertFalse(CoreOrphanDetection.isManagedProcess(
            CoreProcessInfo(pid: 42, startTime: 123, executablePath: nil, uid: getuid()), managedBinaryPath: path))
        XCTAssertFalse(CoreOrphanDetection.isManagedProcess(
            CoreProcessInfo(pid: 42, startTime: 123, executablePath: path, uid: getuid() + 1), managedBinaryPath: path))
        XCTAssertFalse(CoreOrphanDetection.isManagedProcess(
            CoreProcessInfo(pid: 1, startTime: 123, executablePath: path, uid: getuid()), managedBinaryPath: path))
    }

    func testReusedPidAndChangedExecutableDoNotMatchRecordedProcess() {
        let path = "/tmp/ClashBarX/core/mihomo"
        let recorded = CoreProcessInfo(pid: 42, startTime: 123, executablePath: path, uid: getuid())
        XCTAssertTrue(CoreOrphanDetection.matches(recorded, recorded: recorded))
        XCTAssertFalse(CoreOrphanDetection.matches(
            CoreProcessInfo(pid: 42, startTime: 124, executablePath: path, uid: getuid()), recorded: recorded))
        XCTAssertFalse(CoreOrphanDetection.matches(
            CoreProcessInfo(pid: 42, startTime: 123, executablePath: "/bin/sleep", uid: getuid()), recorded: recorded))
        XCTAssertFalse(CoreOrphanDetection.matches(
            CoreProcessInfo(pid: 42, startTime: 123, executablePath: path, uid: 0), recorded: recorded))
    }

    func testStrategyRoutesBySetuidBitAndHelperCapability() {
        XCTAssertEqual(
            CoreOrphanCleanupPlanner.strategy(binaryHasSetuidBit: false, helperSupportsTermination: false),
            .directTerminate)
        XCTAssertEqual(
            CoreOrphanCleanupPlanner.strategy(binaryHasSetuidBit: false, helperSupportsTermination: true),
            .directTerminate)
        XCTAssertEqual(
            CoreOrphanCleanupPlanner.strategy(binaryHasSetuidBit: true, helperSupportsTermination: true),
            .privilegedHelper)
        XCTAssertEqual(
            CoreOrphanCleanupPlanner.strategy(binaryHasSetuidBit: true, helperSupportsTermination: false),
            .administratorAuthorization)
    }

    func testCleanupErrorDescriptionsAreNonEmpty() {
        let declined = CoreOrphanCleanupError.authorizationDeclined
        let failed = CoreOrphanCleanupError.cleanupFailed("boom")
        XCTAssertNotNil(declined.errorDescription)
        XCTAssertFalse(declined.errorDescription?.isEmpty ?? true)
        XCTAssertNotNil(failed.errorDescription)
        XCTAssertFalse(failed.errorDescription?.isEmpty ?? true)
        XCTAssertTrue(failed.errorDescription?.contains("boom") ?? false)
    }

    func testCleanupErrorEqualityFollowsAssociatedValues() {
        XCTAssertEqual(CoreOrphanCleanupError.authorizationDeclined, .authorizationDeclined)
        XCTAssertEqual(CoreOrphanCleanupError.cleanupFailed("a"), .cleanupFailed("a"))
        XCTAssertNotEqual(CoreOrphanCleanupError.cleanupFailed("a"), .cleanupFailed("b"))
        XCTAssertNotEqual(CoreOrphanCleanupError.authorizationDeclined, .cleanupFailed("a"))
    }

    func testIsAuthorizationCancelledMatchesBothCancellationErrors() {
        XCTAssertTrue(CoreOrphanCleaner.isAuthorizationCancelled(CoreOrphanCleanupError.authorizationDeclined))
        XCTAssertTrue(CoreOrphanCleaner.isAuthorizationCancelled(SystemProxyServiceError.helperAuthorizationCancelled))
        XCTAssertFalse(CoreOrphanCleaner.isAuthorizationCancelled(CoreOrphanCleanupError.cleanupFailed("x")))
    }

    func testParsePgrepOutputDeduplicatesFiltersAndSorts() {
        XCTAssertEqual(CoreOrphanDetection.parsePgrepOutput("123\n456\n"), [123, 456])
        XCTAssertEqual(CoreOrphanDetection.parsePgrepOutput(" 7 \n\nabc\n0\n-5\n123\n3\n7\n"), [3, 7, 123])
    }

    func testParsePgrepOutputReturnsEmptyForBlankOutput() {
        XCTAssertEqual(CoreOrphanDetection.parsePgrepOutput(""), [])
        XCTAssertEqual(CoreOrphanDetection.parsePgrepOutput("\n\n"), [])
    }

    func testEscapeForExtendedRegexEscapesMetacharacters() {
        XCTAssertEqual(
            CoreOrphanDetection.escapeForExtendedRegex("/Users/x/.config/clashbar/core/mihomo"),
            "/Users/x/\\.config/clashbar/core/mihomo")
        XCTAssertEqual(CoreOrphanDetection.escapeForExtendedRegex("a.b*c[d]"), "a\\.b\\*c\\[d\\]")
        XCTAssertEqual(CoreOrphanDetection.escapeForExtendedRegex("\\"), "\\\\")
        XCTAssertEqual(
            CoreOrphanDetection.escapeForExtendedRegex("\\.^$[]()|*+?{}"),
            "\\\\\\.\\^\\$\\[\\]\\(\\)\\|\\*\\+\\?\\{\\}")
    }

    func testPgrepPatternAnchorsEscapedPath() {
        XCTAssertEqual(CoreOrphanDetection.pgrepPattern(managedBinaryPath: "/x/mihomo"), "^/x/mihomo( |$)")
        XCTAssertEqual(
            CoreOrphanDetection.pgrepPattern(managedBinaryPath: "/Users/x/.config/clashbar/core/mihomo"),
            "^/Users/x/\\.config/clashbar/core/mihomo( |$)")
    }

    func testOrphanPidsExcludesProtectedSystemPidsAndSorts() {
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [5, 5, 9, 1], excluding: [9]), [5])
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [9], excluding: [9]), [])
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [], excluding: [1, 2]), [])
    }

    private func launch(_ binary: URL) async throws -> Process {
        let process = Process()
        process.executableURL = binary
        process.arguments = ["30"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        // 与被测代码同一模式轮询可见性：命令行对 pgrep 可见前，清理器会漏掉刚启动的「孤儿」。
        await self.waitForPgrepVisibility(
            of: process,
            pattern: CoreOrphanDetection.pgrepPattern(managedBinaryPath: binary.path))
        return process
    }

    private func stop(_ process: Process) {
        if !process.isRunning { return }
        process.terminate()
        self.waitBoundedForExit(of: process, timeout: 10)
        if process.isRunning {
            kill(process.processIdentifier, SIGKILL)
            self.waitBoundedForExit(of: process, timeout: 30)
        }
        if process.isRunning {
            XCTFail("测试进程 \(process.processIdentifier) 收尾失败：SIGTERM 与 SIGKILL 后仍在运行")
        }
    }

    private func waitBoundedForExit(of process: Process, timeout: TimeInterval) {
        let deadline = ContinuousClock.now + .seconds(timeout)
        while process.isRunning, ContinuousClock.now < deadline {
            usleep(30000)
        }
    }

    private func waitForPgrepVisibility(
        of process: Process,
        pattern: String,
        timeout: TimeInterval = 30) async
    {
        let deadline = ContinuousClock.now + .seconds(timeout)
        while ContinuousClock.now < deadline {
            if self.pgrepPids(matching: pattern).contains(process.processIdentifier) {
                return
            }
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
        XCTFail("测试进程 \(process.processIdentifier) 在 \(timeout) 秒内未对 pgrep 可见：\(pattern)")
    }

    /// 与被测代码同构的 pgrep 探针：`/usr/bin/pgrep -f`、退出码 0/1 视为正常，输出复用产品解析。
    private func pgrepPids(matching pattern: String) -> [Int32] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-f", pattern]
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return []
        }
        let deadline = ContinuousClock.now + .seconds(2)
        while process.isRunning, ContinuousClock.now < deadline {
            usleep(20000)
        }
        if process.isRunning {
            process.terminate()
            return []
        }
        guard process.terminationStatus == 0 || process.terminationStatus == 1 else { return [] }
        let output = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return CoreOrphanDetection.parsePgrepOutput(output)
    }
}
