import Darwin
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

final class MihomoValidationTests: XCTestCase {
    func testProcessManagerRestartsConfirmedControllerWithDistinctIdentities() async throws {
        guard let binary = ProcessInfo.processInfo.environment["CLASHBAR_TEST_MIHOMO"] else {
            throw XCTSkip("Set CLASHBAR_TEST_MIHOMO to run the isolated process lifecycle test")
        }
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        try FileManager.default.copyItem(at: URL(fileURLWithPath: binary), to: directories.managedMihomoBinaryURL)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: directories.managedMihomoBinaryURL.path)
        let controller = try "127.0.0.1:\(self.availablePort())"
        let secret = UUID().uuidString
        let config = directories.configDirectoryURL.appendingPathComponent("restart.yaml")
        try """
        mixed-port: 0
        mode: direct
        secret: \(secret)
        rules: ['MATCH,DIRECT']
        """.write(to: config, atomically: true, encoding: .utf8)
        let manager = MihomoProcessManager(workingDirectoryManager: directories)
        let core: any MihomoControlling = manager
        defer { manager.stopImmediately() }
        var previous: CoreProcessInfo?

        for _ in 0..<4 {
            let status = try await core.start(
                configPath: config.path, workingDirectory: directories.configDirectoryURL, controller: controller)
            guard case let .running(pid) = status else { return XCTFail("内核必须进入真实运行状态") }
            let identity = try XCTUnwrap(CoreProcessIdentity.snapshot(pid: pid))
            if let previous {
                XCTAssertFalse(CoreOrphanDetection.matches(identity, recorded: previous))
                XCTAssertFalse(CoreProcessIdentity.isRunning(pid: previous.pid))
            }
            let client = MihomoAPIService(controller: controller, secret: secret)
            let deadline = Date().addingTimeInterval(30)
            var version: VersionInfo?
            repeat {
                version = try? await client.request(.version)
                if version != nil { break }
                try await Task.sleep(for: .milliseconds(50))
            } while Date() < deadline
            XCTAssertNotNil(version, "必须由本轮实际运行内核完成就绪握手")
            XCTAssertTrue(core.isRunning)
            XCTAssertEqual(core.status, .running(pid: pid))
            try await core.validateConfigAsync(
                configPath: config.path,
                workingDirectory: directories.configDirectoryURL)
            XCTAssertEqual(core.status, .running(pid: pid), "mihomo -t 校验进程不能被当作换核结果")
            await core.stop()
            XCTAssertFalse(core.isRunning)
            XCTAssertFalse(CoreProcessIdentity.isRunning(pid: pid))
            previous = identity
        }
    }

    private func availablePort() throws -> UInt16 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        defer { close(fd) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { throw POSIXError(.EIO) }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        guard named == 0 else { throw POSIXError(.EIO) }
        return UInt16(bigEndian: address.sin_port)
    }

    func testMihomoRestoresSelectedGroupsAfterRestart() async throws {
        guard let binary = ProcessInfo.processInfo.environment["CLASHBAR_TEST_MIHOMO"] else {
            throw XCTSkip("Set CLASHBAR_TEST_MIHOMO to run the isolated Mihomo test")
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(
                fd,
                $0,
                socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bound == 0 else { close(fd); throw POSIXError(.EIO) }
        var addressLength = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &addressLength) }
        }
        close(fd)
        guard named == 0 else { throw POSIXError(.EIO) }
        let controller = "127.0.0.1:\(UInt16(bigEndian: address.sin_port))"
        let config = root.appendingPathComponent("config.yaml")
        let source = """
        mixed-port: 0
        mode: rule
        profile:
          store-selected: true
        proxy-groups:
          - {name: Main, type: select, proxies: [Nested, DIRECT, REJECT]}
          - {name: Nested, type: select, proxies: [DIRECT, REJECT]}
          - {name: Other, type: select, proxies: [DIRECT, REJECT]}
        rules: ['MATCH,DIRECT']
        """
        try Data(source.utf8).write(to: config)
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let logURL = root.appendingPathComponent("mihomo.log")
        _ = FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let log = try FileHandle(forWritingTo: logURL)
        defer { try? log.close() }
        func launch() throws -> Process {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: binary)
            process.arguments = ["-d", root.path, "-f", config.path, "-ext-ctl", controller]
            process.standardOutput = log
            process.standardError = log
            try process.run()
            return process
        }
        func request(_ group: String, target: String? = nil) async throws -> String? {
            var request = try URLRequest(url: XCTUnwrap(URL(string: "http://\(controller)/proxies/\(group)")))
            if let target {
                request.httpMethod = "PUT"
                request.httpBody = try JSONEncoder().encode(["name": target])
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            let (data, response) = try await session.data(for: request)
            guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
                throw POSIXError(.EIO)
            }
            guard target == nil else { return nil }
            return try (JSONSerialization.jsonObject(with: data) as? [String: Any])?["now"] as? String
        }
        func waitUntilReady() async throws {
            // 上限 30 秒：高负载下避免假失败
            for _ in 0..<600 {
                if await (try? request("Main")) != nil { return }
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            let details = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
            throw NSError(domain: "MihomoTest", code: 1, userInfo: [NSLocalizedDescriptionKey: details])
        }
        let first = try launch()
        defer { if first.isRunning { first.terminate(); first.waitUntilExit() } }
        try await waitUntilReady()
        _ = try await request("Main", target: "DIRECT")
        _ = try await request("Main", target: "Nested")
        _ = try await request("Nested", target: "REJECT")
        _ = try await request("Other", target: "REJECT")
        first.terminate()
        first.waitUntilExit()
        let second = try launch()
        defer { if second.isRunning { second.terminate(); second.waitUntilExit() } }
        try await waitUntilReady()
        let main = try await request("Main")
        let nested = try await request("Nested")
        let other = try await request("Other")
        XCTAssertEqual(main, "Nested")
        XCTAssertEqual(nested, "REJECT")
        XCTAssertEqual(other, "REJECT")
        second.terminate()
        second.waitUntilExit()
        let updatedSource = source.replacingOccurrences(
            of: "name: Nested, type: select, proxies: [DIRECT, REJECT]",
            with: "name: Nested, type: select, proxies: [DIRECT]")
        try Data(updatedSource.utf8).write(to: config)
        let third = try launch()
        defer { if third.isRunning { third.terminate(); third.waitUntilExit() } }
        try await waitUntilReady()
        let remainingMain = try await request("Main")
        let missingNested = try await request("Nested")
        let remainingOther = try await request("Other")
        XCTAssertEqual(remainingMain, "Nested")
        XCTAssertEqual(missingNested, "DIRECT")
        XCTAssertEqual(remainingOther, "REJECT")
    }

    @MainActor
    func testSlowValidationDoesNotBlockMainActor() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = WorkingDirectoryManager(homeDirectory: root)
        try directory.bootstrapDirectories()
        let binary = directory.managedMihomoBinaryURL
        try Data("#!/bin/sh\n/bin/sleep 1\nexit 0\n".utf8).write(to: binary)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
        let config = directory.configDirectoryURL.appendingPathComponent("test.yaml")
        try Data("mode: rule\n".utf8).write(to: config)
        let core: any MihomoControlling = MihomoProcessManager(workingDirectoryManager: directory)
        var finished = false
        let validation = Task { @MainActor in
            try await core.validateConfigAsync(configPath: config.path, workingDirectory: nil)
            finished = true
        }

        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertFalse(finished, "The main actor must remain responsive while validation is running")
        try await validation.value
        XCTAssertTrue(finished)
    }

    func testGeneratedConfigurationPassesMihomoValidation() throws {
        guard let binary = ProcessInfo.processInfo.environment["CLASHBAR_TEST_MIHOMO"] else {
            throw XCTSkip("Set CLASHBAR_TEST_MIHOMO to run the isolated Mihomo validation")
        }
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let original = directories.configDirectoryURL.appendingPathComponent("config.yaml")
        try Data("mode: rule\nproxies: []\nrules:\n  - MATCH,DIRECT\n".utf8).write(to: original)
        let content = RuleOverrideContent(prependRules: ["DOMAIN,example.com,DIRECT"])
        let service = RuleOverrideService(workingDirectoryManager: directories)
        let generated = try service.writeRuntimeConfig(originalConfigPath: original.path, content: content)
        let product = try String(contentsOf: generated, encoding: .utf8)
        XCTAssertTrue(product.contains("DOMAIN,example.com,DIRECT"), "生成产物必须包含覆写规则")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = [
            "-d", MihomoProcessManager.resolveWorkingDirectoryURL(configPath: original.path).path,
            "-f", generated.path,
            "-t",
        ]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, String(decoding: data, as: UTF8.self))
    }
}
