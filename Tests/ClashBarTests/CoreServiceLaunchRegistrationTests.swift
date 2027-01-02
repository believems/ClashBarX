import Darwin
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// 上游对照缺陷修复：启动登记竞态与 stopImmediately 排空。
/// - 启动即退出的进程，退出回调与 run() 返回的先后不可控，但退出必须恰好上报
///   一次、状态不得停在 running（登记晚于回调触发时退出曾被整个丢弃）。
/// - stopImmediately 先排空生命周期队列，排队中的启动不得在停止后残留运行进程。
final class CoreServiceLaunchRegistrationTests: XCTestCase {
    private final class TerminationRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var reports: [ManagedCoreTerminationReport] = []

        var count: Int { self.lock.withLock { self.reports.count } }
        var all: [ManagedCoreTerminationReport] { self.lock.withLock { self.reports } }

        func append(_ report: ManagedCoreTerminationReport) {
            self.lock.withLock { self.reports.append(report) }
        }
    }

    /// 跨线程传递启动结果（队列线程写、测试线程读）。
    private final class StatusBox: @unchecked Sendable {
        private let lock = NSLock()
        private var status: CoreLifecycleStatus?

        func store(_ status: CoreLifecycleStatus?) {
            self.lock.withLock { self.status = status }
        }

        func load() -> CoreLifecycleStatus? {
            self.lock.withLock { self.status }
        }
    }

    private struct LaunchFixture {
        let manager: MihomoProcessManager
        let configPath: String
        let controller: String
        let home: URL
    }

    private func makeFixture(script: String, lifecycleQueue: DispatchQueue? = nil) throws -> LaunchFixture {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let binary = directories.managedMihomoBinaryURL
        try Data(script.utf8).write(to: binary)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
        let config = directories.configDirectoryURL.appendingPathComponent("launch.yaml")
        try Data("mode: rule\n".utf8).write(to: config)
        return try LaunchFixture(
            manager: MihomoProcessManager(
                workingDirectoryManager: directories,
                lifecycleQueue: lifecycleQueue),
            configPath: config.path,
            controller: "127.0.0.1:\(self.availablePort())",
            home: home)
    }

    func testImmediateExitProducesSingleTerminationReportAndDoesNotStayRunning() throws {
        let fixture = try self.makeFixture(script: "#!/bin/sh\nexit 42\n")
        defer { fixture.manager.stopImmediately(); try? FileManager.default.removeItem(at: fixture.home) }
        let recorder = TerminationRecorder()
        fixture.manager.onTermination = { recorder.append($0) }

        var thrown: Error?
        do {
            _ = try fixture.manager.start(
                configPath: fixture.configPath,
                workingDirectory: nil,
                controller: fixture.controller)
        } catch {
            thrown = error
        }

        // 退出可能早于或晚于 run() 返回，两种交错都合法，但通知必须恰好走一条
        // 通道：回调早于发布核对 → start() 抛 MihomoProcessLaunchError 且不触发
        // 退出上报（启动抛错是唯一通知方，件G D8）；已发布 running 后死亡 →
        // 恰好一次正常退出上报。两条通道并存＝用户会看到两个提示。
        // 上限 30 秒：高负载下避免假失败
        let deadline = ContinuousClock.now + .seconds(30)
        while fixture.manager.status != .stopped
            || (thrown == nil && recorder.count == 0)
        {
            if ContinuousClock.now >= deadline { break }
            usleep(50000)
        }

        if let thrown {
            XCTAssertTrue(
                thrown is MihomoProcessLaunchError,
                "启动即退出按启动失败抛给调用方，实际: \(thrown)")
            XCTAssertEqual(recorder.count, 0, "启动抛错是唯一通知方：不得再触发退出上报（双通知）")
        } else {
            XCTAssertEqual(recorder.count, 1, "已发布 running 后的退出必须恰好上报一次")
            XCTAssertEqual(recorder.all.first?.exitCode, 42)
            XCTAssertGreaterThan(recorder.all.first?.pid ?? 0, 0)
        }
        XCTAssertEqual(fixture.manager.status, .stopped, "启动即退出后状态不得停在 running/starting")
        XCTAssertFalse(fixture.manager.isRunning)
    }

    func testNormalStartPublishesRunningStatusWithPid() throws {
        let fixture = try self.makeFixture(script: "#!/bin/sh\n/bin/sleep 5\n")
        defer { fixture.manager.stopImmediately(); try? FileManager.default.removeItem(at: fixture.home) }

        let status = try fixture.manager.start(
            configPath: fixture.configPath,
            workingDirectory: nil,
            controller: fixture.controller)

        guard case let .running(pid) = status else {
            return XCTFail("正常启动必须发布 running 状态，实际: \(status)")
        }
        XCTAssertGreaterThan(pid, 0)
        XCTAssertEqual(fixture.manager.status, .running(pid: pid))
        XCTAssertTrue(fixture.manager.isRunning)
        XCTAssertEqual(fixture.manager.currentLaunchGeneration, 1)

        fixture.manager.stop()
        XCTAssertEqual(fixture.manager.status, .stopped)
        XCTAssertFalse(fixture.manager.isRunning)
        XCTAssertFalse(CoreProcessIdentity.isRunning(pid: pid))
    }

    func testRunFailureRollsBackPreRegistration() throws {
        let fixture = try self.makeFixture(script: "#!/bin/sh\n/bin/sleep 5\n")
        defer { fixture.manager.stopImmediately(); try? FileManager.default.removeItem(at: fixture.home) }
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)")

        XCTAssertThrowsError(
            try fixture.manager.start(
                configPath: fixture.configPath,
                workingDirectory: missingDirectory,
                controller: fixture.controller))

        if case .failed = fixture.manager.status {} else {
            XCTFail("run() 抛错后状态必须是 failed，实际: \(fixture.manager.status)")
        }
        XCTAssertFalse(fixture.manager.isRunning)
        XCTAssertEqual(fixture.manager.currentLaunchGeneration, 0, "run() 抛错后预递增的代次必须回滚")

        // 回滚干净后可再次正常启动（登记未被残留污染）。
        let second = try fixture.manager.start(
            configPath: fixture.configPath,
            workingDirectory: nil,
            controller: fixture.controller)
        guard case let .running(pid) = second else {
            return XCTFail("回滚后的再次启动必须成功，实际: \(second)")
        }
        XCTAssertEqual(fixture.manager.currentLaunchGeneration, 1)
        fixture.manager.stop()
        XCTAssertFalse(CoreProcessIdentity.isRunning(pid: pid))
    }

    func testStopImmediatelyDrainsQueuedStartWithoutLeavingResidualProcess() throws {
        // 注入独立队列：启动块直接由测试线程入队（与 startAsync 的
        // runBlockingOperation 排的是同一队列工作单位）。入队次序由测试线程
        // 串行控制——先入队启动、再调 stopImmediately，其 sync 排空必然排在
        // 启动之后，不依赖任何时序余量。
        let queue = DispatchQueue(label: "test.clashbar.mihomo-process.operations")
        let fixture = try self.makeFixture(script: "#!/bin/sh\n/bin/sleep 30\n", lifecycleQueue: queue)
        defer { fixture.manager.stopImmediately(); try? FileManager.default.removeItem(at: fixture.home) }
        let statusBox = StatusBox()

        queue.async {
            statusBox.store(
                try? fixture.manager.start(
                    configPath: fixture.configPath,
                    workingDirectory: nil,
                    controller: fixture.controller))
        }

        fixture.manager.stopImmediately()
        let startedStatus = statusBox.load()

        XCTAssertFalse(fixture.manager.isRunning, "排队的启动不得在 stopImmediately 之后残留运行进程")
        XCTAssertEqual(fixture.manager.status, .stopped)
        if case let .running(pid)? = startedStatus {
            XCTAssertFalse(CoreProcessIdentity.isRunning(pid: pid), "排队启动拉起的进程必须被停止")
        } else {
            XCTFail("排队的启动应先执行完（返回 running）再被停止，实际: \(String(describing: startedStatus))")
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
        var namedAddress = sockaddr_in()
        let named = withUnsafeMutablePointer(to: &namedAddress) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &length)
            }
        }
        guard named == 0 else { throw POSIXError(.EIO) }
        return UInt16(bigEndian: namedAddress.sin_port)
    }
}
