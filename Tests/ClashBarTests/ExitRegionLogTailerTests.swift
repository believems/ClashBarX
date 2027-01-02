import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O O1：短时内核日志订阅（固定 info 级、检测结束即关闭）的生命周期、取消与清理。
@MainActor
final class ExitRegionLogTailerTests: XCTestCase {
    private func makeMessage(_ payload: String) -> URLSessionWebSocketTask.Message {
        .string("{\"type\":\"info\",\"payload\":\(Self.encoded(payload))}")
    }

    private static func encoded(_ payload: String) -> String {
        let data = try! JSONEncoder().encode(payload)
        return String(data: data, encoding: .utf8)!
    }

    private func waitFor(
        _ condition: @MainActor () -> Bool,
        timeout: TimeInterval = 30) async
    {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    /// 订阅开始后收到的匹配行被收集并盖接收时间戳；无关行（非匹配格式）静默忽略。
    func testCollectsMatchLinesWhileRunning() async {
        let stream = ScriptedLogStream(messages: [
            self.makeMessage("[TCP] 127.0.0.1:51000 --> a.test:443 match Match using DIRECT"),
            .string("heartbeat"),
            self.makeMessage("[TCP] 127.0.0.1:51001 --> b.test:443 match Match using REJECT"),
        ])
        var now = Date(timeIntervalSince1970: 500)
        let tailer = ExitRegionLogTailer(
            makeStream: { stream },
            timeout: 60,
            now: { now })

        tailer.start()
        XCTAssertTrue(tailer.isRunning)
        now = now.addingTimeInterval(0.1)
        await self.waitFor { tailer.lines.count == 2 }

        XCTAssertEqual(tailer.lines[0].line.targetHost, "a.test")
        XCTAssertEqual(tailer.lines[0].receivedAt, now)
        XCTAssertEqual(tailer.lines[1].line.exit, "REJECT")
        XCTAssertTrue(stream.didResume)

        let stopped = tailer.stop()
        XCTAssertEqual(stopped.count, 2)
        XCTAssertFalse(tailer.isRunning)
        XCTAssertTrue(stream.didCancel)
    }

    /// stop 幂等：重复停止不重复取消、行集合不重复返回。
    func testStopIsIdempotent() {
        let stream = ScriptedLogStream(messages: [])
        let tailer = ExitRegionLogTailer(makeStream: { stream }, timeout: 60)
        tailer.start()
        _ = tailer.stop()
        XCTAssertTrue(stream.didCancel)
        let cancelCount = stream.cancelCount
        _ = tailer.stop()
        XCTAssertEqual(stream.cancelCount, cancelCount)
        XCTAssertEqual(tailer.lines.count, 0)
    }

    /// 超时看门狗自动关闭：到期仍在运行即停订阅（资源不悬挂）。
    func testWatchdogStopsTailerAfterTimeout() async {
        let stream = ScriptedLogStream(messages: [])
        let tailer = ExitRegionLogTailer(makeStream: { stream }, timeout: 0.05)
        tailer.start()
        try? await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertFalse(tailer.isRunning)
        XCTAssertTrue(stream.didCancel)
        XCTAssertEqual(tailer.stop().count, 0)
    }

    /// 通道 start 抛错（控制器不可用）：不进入运行态、错误上抛给 onError、可安全 stop。
    func testStartErrorSurfacesAndStaysIdle() {
        struct StubError: Error {}
        var reported: [Error] = []
        let tailer = ExitRegionLogTailer(
            makeStream: { throw StubError() },
            timeout: 60,
            onError: { reported.append($0) })
        tailer.start()
        XCTAssertFalse(tailer.isRunning)
        XCTAssertEqual(reported.count, 1)
        XCTAssertTrue(reported[0] is StubError)
        XCTAssertEqual(tailer.stop().count, 0)
    }

    /// receive 出错（内核断开）：接收循环收尾、通道取消、状态转停止。
    func testReceiveErrorEndsLoop() async {
        let stream = ScriptedLogStream(messages: [], errorAfterDrained: URLError(.networkConnectionLost))
        let tailer = ExitRegionLogTailer(makeStream: { stream }, timeout: 60)
        tailer.start()
        await self.waitFor { !tailer.isRunning }
        XCTAssertFalse(tailer.isRunning)
        XCTAssertTrue(stream.didCancel)
    }
}

/// 受控消息序列替身：逐条返回预置消息，耗尽后按配置收尾（错误或挂起等取消）。
@MainActor
private final class ScriptedLogStream: ExitRegionLogStreaming {
    private var pending: [URLSessionWebSocketTask.Message]
    private let errorAfterDrained: Error?
    private(set) var didResume = false
    private(set) var didCancel = false
    private(set) var cancelCount = 0

    init(messages: [URLSessionWebSocketTask.Message], errorAfterDrained: Error? = nil) {
        self.pending = messages
        self.errorAfterDrained = errorAfterDrained
    }

    func resume() {
        self.didResume = true
    }

    func cancel() {
        self.didCancel = true
        self.cancelCount += 1
    }

    func receive() async throws -> URLSessionWebSocketTask.Message {
        if !self.pending.isEmpty {
            return self.pending.removeFirst()
        }
        if let error = self.errorAfterDrained {
            throw error
        }
        while !Task.isCancelled {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        throw CancellationError()
    }
}
