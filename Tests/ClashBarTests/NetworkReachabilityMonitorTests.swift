import Foundation
import Network
import XCTest
@testable import ClashBar

/// 件L3（上游 Sitoi/ClashBar PR #134 适配）：`NetworkReachabilityMonitor.restartIfNeeded`
/// 带原 handler 重建监视器——睡眠后 NWPathMonitor 不再派发事件、可达状态停在陈旧值时，
/// 经唤醒路径重建拿新鲜状态。
final class NetworkReachabilityMonitorTests: XCTestCase {
    private var factory: PathMonitorFactory!

    override func setUp() {
        super.setUp()
        self.factory = PathMonitorFactory()
    }

    override func tearDown() {
        self.factory = nil
        super.tearDown()
    }

    private func makeMonitor() -> NetworkReachabilityMonitor {
        guard let factory = self.factory else {
            fatalError("factory 未在 setUp 中初始化")
        }
        return NetworkReachabilityMonitor(monitorFactory: { factory.make() })
    }

    func test_start_registers_handler_and_starts_monitor() {
        let monitor = self.makeMonitor()
        let statuses = RecordedStatuses()

        monitor.start { statuses.record($0) }

        XCTAssertEqual(self.factory.created.count, 1)
        let fake = self.factory.created[0]
        XCTAssertEqual(fake.startCallCount, 1)
        XCTAssertEqual(fake.cancelCallCount, 0)

        fake.simulate(.online)
        XCTAssertEqual(statuses.values, [.online])
    }

    func test_restartIfNeeded_rebuilds_monitor_and_reregisters_original_handler() {
        let monitor = self.makeMonitor()
        let statuses = RecordedStatuses()
        monitor.start { statuses.record($0) }
        let first = self.factory.created[0]

        monitor.restartIfNeeded()

        XCTAssertEqual(self.factory.created.count, 2, "restart 应创建新监视器")
        XCTAssertEqual(first.cancelCallCount, 1, "旧监视器应被取消")
        let second = self.factory.created[1]
        XCTAssertEqual(second.startCallCount, 1)

        second.simulate(.offline)
        XCTAssertEqual(statuses.values, [.offline], "原 handler 应被重新注册到新监视器")
    }

    func test_restartIfNeeded_without_prior_start_does_nothing() {
        let monitor = self.makeMonitor()

        monitor.restartIfNeeded()

        XCTAssertEqual(self.factory.created.count, 0)
    }

    func test_restartIfNeeded_after_stop_does_nothing() {
        let monitor = self.makeMonitor()
        monitor.start { _ in }
        monitor.stop()

        monitor.restartIfNeeded()

        XCTAssertEqual(self.factory.created.count, 1)
    }

    func test_stop_cancels_monitor() {
        let monitor = self.makeMonitor()
        monitor.start { _ in }
        let fake = self.factory.created[0]

        monitor.stop()

        XCTAssertEqual(fake.cancelCallCount, 1)
    }
}
