import Foundation
import XCTest
@testable import ClashBar

/// 件L3：`StreamCoordinator` 记录每个流的启动时间与最后收包时间，
/// `isStreamStale` 判定「连接对象存活但数据停更」（注入时钟驱动）。
@MainActor
final class StreamCoordinatorStalenessTests: XCTestCase {
    private static let trafficURL = URL(string: "ws://127.0.0.1:1/traffic")!

    private let clock = MutableClock()

    private func makeCoordinator() -> StreamCoordinator {
        let coordinator = StreamCoordinator()
        let clock = self.clock
        coordinator.now = { clock.current }
        return coordinator
    }

    /// makeWebSocket 闭包刻意不捕获测试实例，避免后台 receive 循环持有测试对象。
    private func startTrafficStream(on coordinator: StreamCoordinator) {
        coordinator.start(
            key: "traffic",
            makeWebSocket: { URLSession.shared.webSocketTask(with: Self.trafficURL) },
            onPayload: { _ in },
            normalizePayload: { _ in nil })
    }

    func test_start_records_start_time_at_injected_clock() {
        let coordinator = self.makeCoordinator()

        self.startTrafficStream(on: coordinator)

        XCTAssertEqual(coordinator.streamStartedAt["traffic"], self.clock.current)
        XCTAssertNil(coordinator.streamLastPayloadAt["traffic"])
        coordinator.cancel(key: "traffic")
    }

    func test_isStreamStale_is_false_before_minimum_interval_elapses() {
        let coordinator = self.makeCoordinator()
        self.startTrafficStream(on: coordinator)

        self.clock.advance(14)

        XCTAssertFalse(coordinator.isStreamStale(key: "traffic", minimumIdleInterval: 15))
        coordinator.cancel(key: "traffic")
    }

    func test_isStreamStale_is_true_when_no_payload_after_minimum_interval() {
        let coordinator = self.makeCoordinator()
        self.startTrafficStream(on: coordinator)

        self.clock.advance(15)

        XCTAssertTrue(coordinator.isStreamStale(key: "traffic", minimumIdleInterval: 15))
        coordinator.cancel(key: "traffic")
    }

    func test_isStreamStale_is_false_with_recent_payload() {
        let coordinator = self.makeCoordinator()
        self.startTrafficStream(on: coordinator)

        self.clock.advance(20)
        coordinator.streamLastPayloadAt["traffic"] = self.clock.current
        self.clock.advance(14)

        XCTAssertFalse(coordinator.isStreamStale(key: "traffic", minimumIdleInterval: 15))
        coordinator.cancel(key: "traffic")
    }

    func test_isStreamStale_is_true_with_stale_payload() {
        let coordinator = self.makeCoordinator()
        self.startTrafficStream(on: coordinator)

        self.clock.advance(20)
        coordinator.streamLastPayloadAt["traffic"] = self.clock.current
        self.clock.advance(15)

        XCTAssertTrue(coordinator.isStreamStale(key: "traffic", minimumIdleInterval: 15))
        coordinator.cancel(key: "traffic")
    }

    func test_isStreamStale_is_false_for_unknown_key() {
        let coordinator = self.makeCoordinator()

        XCTAssertFalse(coordinator.isStreamStale(key: "nonexistent", minimumIdleInterval: 15))
    }

    func test_cancel_clears_staleness_records() {
        let coordinator = self.makeCoordinator()
        self.startTrafficStream(on: coordinator)
        self.clock.advance(15)
        coordinator.streamLastPayloadAt["traffic"] = self.clock.current

        coordinator.cancel(key: "traffic")

        XCTAssertNil(coordinator.streamStartedAt["traffic"])
        XCTAssertNil(coordinator.streamLastPayloadAt["traffic"])
        XCTAssertFalse(coordinator.isStreamStale(key: "traffic", minimumIdleInterval: 0))
    }
}
