import Darwin
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

final class CoreProcessIdentityTests: XCTestCase {
    func testCanIdentifyAndCleanLiveSetuidCoreWithoutAdministratorAuthorization() async throws {
        guard let binary = ProcessInfo.processInfo.environment["CLASHBAR_TEST_MIHOMO"] else {
            throw XCTSkip("Set CLASHBAR_TEST_MIHOMO to verify the live core identity")
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let executable = root.appendingPathComponent("identity-test-core")
        try FileManager.default.createSymbolicLink(at: executable, withDestinationURL: URL(fileURLWithPath: binary))
        let config = root.appendingPathComponent("config.yaml")
        try "mixed-port: 0\nexternal-controller: ''\nmode: direct\nlog-level: silent\n".write(
            to: config, atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = executable
        process.arguments = ["-d", root.path, "-f", config.path, "-ext-ctl", ""]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        defer {
            if process.isRunning {
                process.terminate()
                process.waitUntilExit()
            }
        }

        let identity = try XCTUnwrap(CoreProcessIdentity.snapshot(pid: process.processIdentifier))
        XCTAssertEqual(identity.pid, process.processIdentifier)
        XCTAssertEqual(identity.uid, getuid())
        XCTAssertGreaterThan(identity.startTime, 0)
        XCTAssertEqual(
            identity.executablePath.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path },
            URL(fileURLWithPath: binary).resolvingSymlinksInPath().path)
        let outcome = try await CoreOrphanCleaner().cleanBeforeLaunch(
            managedBinaryPath: executable.path,
            authorizationPrompt: "test",
            protectedPids: [],
            onEvent: { _ in })
        XCTAssertEqual(outcome.terminatedPids, [process.processIdentifier])
        XCTAssertFalse(process.isRunning)
    }
}
