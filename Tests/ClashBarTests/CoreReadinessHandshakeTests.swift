import Foundation
import XCTest
@testable import ClashBar

final class CoreReadinessHandshakeTests: XCTestCase {
    func testDefaultTimingConstants() {
        XCTAssertEqual(CoreReadinessHandshake.defaultInterval, 0.5)
        XCTAssertEqual(CoreReadinessHandshake.defaultTimeout, 10)
    }

    func testProbeSuccessReturnsReadyRegardlessOfElapsed() {
        XCTAssertEqual(self.nextStep(probeSucceeded: true, elapsed: 0), .ready)
        XCTAssertEqual(self.nextStep(probeSucceeded: true, elapsed: 10), .ready)
    }

    func testProbeFailureBeforeTimeoutRetriesAtDefaultInterval() {
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 0), .retry(after: 0.5))
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 9.9), .retry(after: 0.5))
    }

    func testProbeFailureAtOrAfterTimeoutTimesOut() {
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 10), .timedOut)
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 11), .timedOut)
    }

    func testCancelledInterruptsEveryOtherOutcome() {
        XCTAssertEqual(self.nextStep(probeSucceeded: true, elapsed: 0, cancelled: true), .interrupted)
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 0, cancelled: true), .interrupted)
        XCTAssertEqual(self.nextStep(probeSucceeded: true, elapsed: 100, cancelled: true), .interrupted)
        XCTAssertEqual(self.nextStep(probeSucceeded: false, elapsed: 100, cancelled: true), .interrupted)
    }

    private func nextStep(
        probeSucceeded: Bool,
        elapsed: TimeInterval,
        cancelled: Bool = false) -> CoreReadinessHandshake.Step
    {
        CoreReadinessHandshake.nextStep(probeSucceeded: probeSucceeded, elapsed: elapsed, cancelled: cancelled)
    }
}
