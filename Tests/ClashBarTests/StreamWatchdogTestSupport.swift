import Foundation
import Network
@testable import ClashBar

// 件L3（上游 Sitoi/ClashBar PR #134 适配）测试替身：路径监视源、注入时钟与内核控制替身。

/// 路径监视源替身：记录 start/cancel 次数，`simulate` 手动派发一次状态。
/// 仅在测试线程访问（与生产 `NetworkReachabilityMonitor` 的主线程调用约定一致），不加锁。
final class FakePathMonitor: PathMonitoring {
    var onUpdate: (@Sendable (NetworkReachabilityStatus) -> Void)?
    private(set) var startCallCount = 0
    private(set) var cancelCallCount = 0

    func start(on queue: DispatchQueue) {
        self.startCallCount += 1
    }

    func cancel() {
        self.cancelCallCount += 1
    }

    func simulate(_ status: NetworkReachabilityStatus) {
        self.onUpdate?(status)
    }
}

/// 监视器工厂替身：按创建顺序记录每个 `FakePathMonitor`，测试侧据此断言「重建」。
/// 仅在测试线程访问。
final class PathMonitorFactory {
    private(set) var created: [FakePathMonitor] = []

    func make() -> FakePathMonitor {
        let fake = FakePathMonitor()
        self.created.append(fake)
        return fake
    }
}

/// @Sendable 状态回调跨线程收集用的加锁盒子（测试替身）。
final class RecordedStatuses: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [NetworkReachabilityStatus] = []

    func record(_ status: NetworkReachabilityStatus) {
        self.lock.withLock { self.items.append(status) }
    }

    var values: [NetworkReachabilityStatus] {
        self.lock.withLock { self.items }
    }
}

/// 可推进的注入时钟：喂给 `StreamCoordinator.now` 驱动 staleness 判定。
@MainActor
final class MutableClock {
    private(set) var current: Date

    init(startingAt: Date = Date(timeIntervalSince1970: 1_000_000)) {
        self.current = startingAt
    }

    func advance(_ interval: TimeInterval) {
        self.current = self.current.addingTimeInterval(interval)
    }
}

/// 内核控制替身：`isRunning` 可手动切换，其余协议成员为无行为实现。
final class WatchdogTestCore: MihomoControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var running = false

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus {
        self.lock.withLock { self.running ? .running(pid: 4321) : .stopped }
    }

    var isRunning: Bool { self.lock.withLock { self.running } }

    func forceRunning() {
        self.lock.withLock { self.running = true }
    }

    func forceStopped() {
        self.lock.withLock { self.running = false }
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(configPath: String, workingDirectory: URL?, controller: String) async throws
        -> CoreLifecycleStatus
    {
        self.forceRunning()
        return self.status
    }

    func stop() {
        self.forceStopped()
    }

    func stopAsync() async {
        self.forceStopped()
    }

    func stopImmediately() {
        self.forceStopped()
    }

    func restartAsync(configPath: String, workingDirectory: URL?, controller: String) async throws
        -> CoreLifecycleStatus
    {
        try await self.startAsync(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}
