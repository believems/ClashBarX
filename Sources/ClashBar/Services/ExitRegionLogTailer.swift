import Foundation

// MARK: - 订阅通道

/// 短时日志订阅的收包通道抽象（真身＝MihomoAPIService 的 WebSocket 任务；测试注入替身）。
@MainActor
protocol ExitRegionLogStreaming: AnyObject {
    func resume()
    func cancel()
    func receive() async throws -> URLSessionWebSocketTask.Message
}

/// mihomo `/logs?level=info` WebSocket 任务的通道包装。
@MainActor
final class ExitRegionWebSocketLogStream: ExitRegionLogStreaming {
    private let task: URLSessionWebSocketTask

    init(task: URLSessionWebSocketTask) {
        self.task = task
    }

    func resume() {
        self.task.resume()
    }

    func cancel() {
        self.task.cancel(with: .goingAway, reason: nil)
    }

    func receive() async throws -> URLSessionWebSocketTask.Message {
        try await self.task.receive()
    }
}

// MARK: - 短时订阅器

/// 件O O1：检测期间的短时内核日志订阅。固定以 info 级别订阅（内核 log-level 只约束
/// stdout，`/logs` 按订阅级独立过滤——warning 订阅收不到匹配行，故不跟随用户日志级别），
/// 独立于日志页的长驻订阅；检测结束调用 `stop()`，或由超时看门狗自动关闭。全程 MainActor
/// 驱动（与 StreamCoordinator 的接收循环同形：await 挂起不占主线程）。
@MainActor
final class ExitRegionLogTailer {
    enum State: Equatable {
        case idle
        case running
        case stopped
    }

    private let makeStream: () throws -> any ExitRegionLogStreaming
    private let timeout: TimeInterval
    private let now: () -> Date
    private let onError: ((Error) -> Void)?

    private var stream: (any ExitRegionLogStreaming)?
    private var receiveTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var collected: [TimestampedKernelRouteLine] = []
    private(set) var state: State = .idle

    init(
        makeStream: @escaping () throws -> any ExitRegionLogStreaming,
        timeout: TimeInterval = 90,
        now: @escaping () -> Date = { Date() },
        onError: ((Error) -> Void)? = nil)
    {
        self.makeStream = makeStream
        self.timeout = timeout
        self.now = now
        self.onError = onError
    }

    var isRunning: Bool {
        self.state == .running
    }

    /// 已收集的匹配行（运行中可读，取快照语义）。
    var lines: [TimestampedKernelRouteLine] {
        self.collected
    }

    /// 开始订阅；通道创建失败记错误并保持 idle（路径识别自然全部归「未知」）。
    func start() {
        guard self.state == .idle else { return }
        do {
            let stream = try self.makeStream()
            self.stream = stream
            stream.resume()
            self.state = .running
            self.startReceiveLoop()
            self.startWatchdog()
        } catch {
            self.onError?(error)
        }
    }

    /// 结束订阅并返回已收集行；幂等（重复调用与超时自动关闭互不重复清理）。
    @discardableResult
    func stop() -> [TimestampedKernelRouteLine] {
        guard self.state != .idle else { return self.collected }
        self.finish()
        return self.collected
    }

    private func finish() {
        self.receiveTask?.cancel()
        self.watchdogTask?.cancel()
        self.receiveTask = nil
        self.watchdogTask = nil
        self.stream?.cancel()
        self.stream = nil
        self.state = .stopped
    }

    private func startReceiveLoop() {
        self.receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }
    }

    private func receiveLoop() async {
        while !Task.isCancelled, let stream = self.stream {
            let message: URLSessionWebSocketTask.Message
            do {
                message = try await stream.receive()
            } catch {
                if !Task.isCancelled {
                    self.finish()
                }
                return
            }
            if Task.isCancelled { return }
            self.absorb(message)
        }
    }

    private func absorb(_ message: URLSessionWebSocketTask.Message) {
        guard let payload = StreamCoordinator.normalizeWebSocketPayload(message),
              let log = decodeLine(from: payload),
              let line = KernelRouteMatchLine.parse(log.payload ?? "") else { return }
        self.collected.append(TimestampedKernelRouteLine(receivedAt: self.now(), line: line))
    }

    private func decodeLine(from payload: Data) -> LogLine? {
        try? JSONDecoder().decode(LogLine.self, from: payload)
    }

    private func startWatchdog() {
        let nanoseconds = UInt64(max(0.001, self.timeout) * 1_000_000_000)
        self.watchdogTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: nanoseconds)
            } catch {
                return
            }
            guard !Task.isCancelled, let self, self.isRunning else { return }
            self.finish()
        }
    }
}
