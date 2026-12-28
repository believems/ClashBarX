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
        let foreign = Process()
        foreign.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        foreign.arguments = ["-I", "-c", "import time; time.sleep(30)", "-ext-ctl", controller]
        foreign.standardOutput = FileHandle.nullDevice
        foreign.standardError = FileHandle.nullDevice
        try foreign.run()
        defer { self.stop(foreign) }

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
        let orphan = try self.launch(binary)
        let protected = try self.launch(binary)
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

    private func launch(_ binary: URL) throws -> Process {
        let process = Process()
        process.executableURL = binary
        process.arguments = ["30"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    private func stop(_ process: Process) {
        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
        }
    }
}
