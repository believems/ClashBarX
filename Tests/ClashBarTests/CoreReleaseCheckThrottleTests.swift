import Foundation
import XCTest
@testable import ClashBar

/// 件C：内核发布检查的通道节流、在途合并与旧响应丢弃。
final class CoreReleaseCheckThrottleTests: XCTestCase {
    private let stableKey = CoreReleaseCheckKey(channel: .stable, architecture: .arm64)
    private let alphaKey = CoreReleaseCheckKey(channel: .alpha, architecture: .arm64)
    private let amd64Key = CoreReleaseCheckKey(channel: .stable, architecture: .amd64)

    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    func testCheckIsThrottledPerChannelAndArchitecture() {
        var throttle = CoreReleaseCheckThrottle(interval: 6 * 60 * 60)

        XCTAssertTrue(throttle.admitCheck(key: self.stableKey, now: self.now))
        // 同键 6 小时内不再查（成败均计入冷却）。
        XCTAssertFalse(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(60)))
        _ = throttle.finishCheck(key: self.stableKey)
        XCTAssertFalse(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(6 * 60 * 60 - 1)))
        XCTAssertTrue(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(6 * 60 * 60)))

        // 不同通道、不同架构分别节流。
        _ = throttle.finishCheck(key: self.stableKey)
        XCTAssertTrue(throttle.admitCheck(key: self.alphaKey, now: self.now))
        _ = throttle.finishCheck(key: self.alphaKey)
        XCTAssertTrue(throttle.admitCheck(key: self.amd64Key, now: self.now))
    }

    func testInFlightCheckIsMerged() {
        var throttle = CoreReleaseCheckThrottle()
        // 冷却已过（远期上次检查）。
        throttle = CoreReleaseCheckThrottle(interval: -1)

        XCTAssertTrue(throttle.admitCheck(key: self.stableKey, now: self.now))
        XCTAssertFalse(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(1)), "在途查询合并")
        XCTAssertFalse(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(1)))

        _ = throttle.finishCheck(key: self.stableKey)
        // 结束后可再次进入（interval 为负模拟冷却已过）。
        XCTAssertTrue(throttle.admitCheck(key: self.stableKey, now: self.now.addingTimeInterval(2)))
    }

    /// 旧响应不得覆盖新通道：迟到响应按代次丢弃。
    func testStaleResponseGenerationIsDiscarded() {
        var throttle = CoreReleaseCheckThrottle(interval: -1)

        XCTAssertTrue(throttle.admitCheck(key: self.stableKey, now: self.now))
        let stableGeneration = throttle.checkGeneration
        _ = throttle.finishCheck(key: self.stableKey)

        // 新通道查询开始，代次递增。
        XCTAssertTrue(throttle.admitCheck(key: self.alphaKey, now: self.now))
        _ = throttle.finishCheck(key: self.alphaKey)

        XCTAssertFalse(throttle.isCurrent(generation: stableGeneration), "旧代次响应应丢弃")
        XCTAssertTrue(throttle.isCurrent(generation: throttle.checkGeneration))
    }
}
