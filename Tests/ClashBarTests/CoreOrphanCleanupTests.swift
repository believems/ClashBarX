import Foundation
import XCTest
@testable import ClashBar

final class CoreOrphanCleanupTests: XCTestCase {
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

    func testOrphanPidsExcludesProtectedAndSorts() {
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [5, 5, 9, 1], excluding: [9]), [1, 5])
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [9], excluding: [9]), [])
        XCTAssertEqual(CoreOrphanDetection.orphanPids(fromCandidatePids: [], excluding: [1, 2]), [])
    }

    func testAdminKillShellCommandQuotesPatternAndStagesTermination() {
        let pattern = CoreOrphanDetection.pgrepPattern(managedBinaryPath: "/x/mihomo")
        let script = CoreOrphanCleaner.adminKillShellCommand(pattern: pattern)

        XCTAssertTrue(script.contains("pgrep -f '\(pattern)'"))
        XCTAssertTrue(script.contains("/bin/kill -TERM"))
        XCTAssertTrue(script.contains("/bin/kill -KILL"))
        XCTAssertEqual(script.components(separatedBy: "pgrep").count - 1, 3)

        for line in script.components(separatedBy: .newlines)
            where line.contains("pgrep") || line.contains("/bin/kill")
        {
            XCTAssertTrue(line.contains("|| true"), "line lacks fault tolerance: \(line)")
        }

        XCTAssertTrue(script.contains("if [ -n \"$clashbar_pids\" ]"))
        XCTAssertTrue(script.contains("if [ -n \"$clashbar_left\" ]"))
    }
}
