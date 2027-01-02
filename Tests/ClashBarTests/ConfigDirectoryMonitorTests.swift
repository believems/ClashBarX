import Darwin
import Foundation
import XCTest
@testable import ClashBar

/// 配置目录监视（源：ConfigDirectoryMonitor）：选中文件被编辑器原地写入，或被原子保存
/// （写临时文件再 rename，目标路径换到新 inode）之后，对该文件的后续写入都必须继续上报。
final class ConfigDirectoryMonitorTests: XCTestCase {
    private var directoryURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        self.directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-monitor-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: self.directoryURL, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directoryURL {
            try? FileManager.default.removeItem(at: directoryURL)
        }
        try super.tearDownWithError()
    }

    func testInPlaceEditIsReported() async throws {
        let fileURL = try self.makeConfigFile()
        let recorder = ChangeRecorder()
        let monitor = try self.makeMonitor(watching: fileURL, recorder: recorder)
        defer { monitor.cancel() }

        try self.append("edit\n", to: fileURL)
        try await self.waitForChangeCount(recorder, above: 0)
    }

    func testEditAfterAtomicReplaceIsReportedWithoutCallerRearm() async throws {
        let fileURL = try self.makeConfigFile()
        let recorder = ChangeRecorder()
        let monitor = try self.makeMonitor(watching: fileURL, recorder: recorder)
        defer { monitor.cancel() }

        try self.replaceAtomically(fileURL, content: "replaced\n")
        try await self.waitForChangeCount(recorder, above: 0)
        let baseline = try await self.waitForQuiet(recorder)

        try self.append("edit-after-replace\n", to: fileURL)
        try await self.waitForChangeCount(recorder, above: baseline)
    }

    func testUpdateSelectedFileSwitchesWatchedFile() async throws {
        let firstURL = try self.makeConfigFile()
        let secondURL = self.directoryURL.appendingPathComponent("second.yaml")
        try Data("second\n".utf8).write(to: secondURL)
        let recorder = ChangeRecorder()
        let monitor = try self.makeMonitor(watching: firstURL, recorder: recorder)
        defer { monitor.cancel() }

        monitor.updateSelectedFile(secondURL)
        try await Task.sleep(for: .milliseconds(200))
        let baseline = try await self.waitForQuiet(recorder)

        try self.append("edit\n", to: secondURL)
        try await self.waitForChangeCount(recorder, above: baseline)
    }

    // MARK: - Helpers

    private func makeMonitor(watching fileURL: URL, recorder: ChangeRecorder) throws -> ConfigDirectoryMonitor {
        let directoryURL = try XCTUnwrap(self.directoryURL)
        return try XCTUnwrap(ConfigDirectoryMonitor(directoryURL: directoryURL, selectedFileURL: fileURL) {
            recorder.record()
        })
    }

    private func makeConfigFile() throws -> URL {
        let fileURL = try XCTUnwrap(self.directoryURL).appendingPathComponent("config.yaml")
        try Data("initial\n".utf8).write(to: fileURL)
        return fileURL
    }

    private func append(_ text: String, to fileURL: URL) throws {
        let handle = try FileHandle(forWritingTo: fileURL)
        defer { handle.closeFile() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
    }

    /// 编辑器的原子保存：写临时文件再 rename 覆盖，目标路径换到新 inode。
    private func replaceAtomically(_ fileURL: URL, content: String) throws {
        let temporaryURL = try XCTUnwrap(self.directoryURL).appendingPathComponent(".config.yaml.tmp")
        try Data(content.utf8).write(to: temporaryURL)
        guard rename(temporaryURL.path, fileURL.path) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
    }

    private func waitForChangeCount(_ recorder: ChangeRecorder, above baseline: Int) async throws {
        // 上限 30 秒：高负载下避免假失败
        for _ in 0..<3000 {
            if recorder.count > baseline {
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out waiting for config directory change")
    }

    /// 等事件静默后返回基线计数：一次保存会连发多个事件，必须等它们到齐才能取基线。
    private func waitForQuiet(_ recorder: ChangeRecorder) async throws -> Int {
        var last = recorder.count
        var quietPolls = 0
        // 上限 30 秒：高负载下避免假失败；静默判定窗口 30×10ms 不变
        for _ in 0..<3000 {
            try await Task.sleep(for: .milliseconds(10))
            let current = recorder.count
            if current == last {
                quietPolls += 1
                if quietPolls >= 30 {
                    return current
                }
            } else {
                quietPolls = 0
                last = current
            }
        }
        XCTFail("Timed out waiting for config directory events to settle")
        return recorder.count
    }
}

private final class ChangeRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var changes = 0

    var count: Int {
        self.lock.withLock { self.changes }
    }

    func record() {
        self.lock.withLock { self.changes += 1 }
    }
}
