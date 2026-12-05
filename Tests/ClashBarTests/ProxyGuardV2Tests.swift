import XCTest
@testable import ClashBar

final class ProxyGuardV2Tests: XCTestCase {
    // MARK: - KernelDialErrorDetector

    func testDialErrorDetectorAcceptsTCPProxyDialFailure() {
        let message = "[TCP] dial 代理连接 (match Match) 198.18.0.0:51485 --> example.com:443 "
            + "error: dial tcp 203.0.113.7:443: connect timeout"
        XCTAssertTrue(ProxyGuardKernelDialErrorDetector.isError(level: "warning", message: message))
    }

    func testDialErrorDetectorIgnoresUDPFailures() {
        let message = "[UDP] dial 代理连接 (match SubRules/(RULE-SET,proxy-lite)) "
            + "198.18.0.0:58057(limactl) --> ntp.ubuntu.com:123 error: proxy does not support UDP"
        XCTAssertFalse(ProxyGuardKernelDialErrorDetector.isError(level: "warning", message: message))
    }

    func testDialErrorDetectorIgnoresDirectDialFailures() {
        let localized = "[TCP] dial 直接连接 (match RuleSet/direct_ip) 198.18.0.0:57623(x) "
            + "--> 223.5.5.5:443 error: dial tcp 223.5.5.5:443: operation was canceled"
        XCTAssertFalse(ProxyGuardKernelDialErrorDetector.isError(level: "warning", message: localized))
        let plain = "[TCP] dial DIRECT 198.18.0.0:57623 --> 223.5.5.5:443 error: dial tcp 223.5.5.5:443: i/o timeout"
        XCTAssertFalse(ProxyGuardKernelDialErrorDetector.isError(level: "warning", message: plain))
    }

    func testDialErrorDetectorIgnoresInfoLevelTraffic() {
        let message = "[TCP] 198.18.0.0:12345 --> example.com:443 match Match using 代理连接[香港aw2]"
        XCTAssertFalse(ProxyGuardKernelDialErrorDetector.isError(level: "info", message: message))
    }

    // MARK: - DialErrorWindow

    func testDialErrorWindowDropsEntriesOutsideWindow() {
        let now = Date()
        let old = now.addingTimeInterval(-61)
        let recent = now.addingTimeInterval(-30)
        let trimmed = ProxyGuardDialErrorWindow.trimmed([old, recent], now: now, window: 60)
        XCTAssertEqual(trimmed, [recent])
    }

    func testDialErrorWindowThreshold() {
        let stamps = Array(repeating: Date(), count: 8)
        XCTAssertTrue(ProxyGuardDialErrorWindow.reachedThreshold(stamps, threshold: 8))
        XCTAssertFalse(ProxyGuardDialErrorWindow.reachedThreshold(Array(stamps.dropLast()), threshold: 8))
    }

    // MARK: - Scheduler

    func testSchedulerReturnsUserIntervalWhenHealthy() {
        let delay = ProxyGuardScheduler.nextDelay(
            consecutiveFailures: 0, recoveryRetryPending: false, configuredIntervalSeconds: 300)
        XCTAssertEqual(delay, 300)
    }

    func testSchedulerUsesQuickConfirmDelaysAfterFailures() {
        XCTAssertEqual(
            ProxyGuardScheduler.nextDelay(
                consecutiveFailures: 1, recoveryRetryPending: false, configuredIntervalSeconds: 300),
            10)
        XCTAssertEqual(
            ProxyGuardScheduler.nextDelay(
                consecutiveFailures: 2, recoveryRetryPending: false, configuredIntervalSeconds: 300),
            20)
    }

    func testSchedulerQuickDelayNeverExceedsShortUserInterval() {
        XCTAssertEqual(
            ProxyGuardScheduler.nextDelay(
                consecutiveFailures: 2, recoveryRetryPending: false, configuredIntervalSeconds: 30),
            20)
    }

    func testSchedulerPrioritizesRecoveryRetry() {
        let delay = ProxyGuardScheduler.nextDelay(
            consecutiveFailures: 0, recoveryRetryPending: true, configuredIntervalSeconds: 300)
        XCTAssertEqual(delay, 60)
    }

    // MARK: - RecoveryPlanner

    @MainActor
    func testPlannerNodeOptionUsabilityComesFromGroupResults() async {
        let delays = ["node-a": 120, "node-b": 0]
        let probe: (String) async -> Int? = { _ in 999 }
        let usable = await ProxyGuardRecoveryPlanner.isOptionUsable(
            option: "node-a",
            nodeDelays: delays,
            probeOption: probe)
        XCTAssertTrue(usable)
        let dead = await ProxyGuardRecoveryPlanner.isOptionUsable(
            option: "node-b",
            nodeDelays: delays,
            probeOption: probe)
        XCTAssertFalse(dead)
    }

    @MainActor
    func testPlannerSubGroupOptionUsabilityUsesProbe() async {
        let probe: (String) async -> Int? = { name in name == "子组A" ? 80 : nil }
        let usable = await ProxyGuardRecoveryPlanner.isOptionUsable(option: "子组A", nodeDelays: [:], probeOption: probe)
        XCTAssertTrue(usable)
        let unusable = await ProxyGuardRecoveryPlanner.isOptionUsable(
            option: "子组B",
            nodeDelays: [:],
            probeOption: probe)
        XCTAssertFalse(unusable)
    }

    @MainActor
    func testPlannerPicksFastestNodeCandidate() async {
        let options = ["node-slow", "node-fast", "node-dead"]
        let delays = ["node-slow": 300, "node-fast": 90, "node-dead": 0]
        let probe: (String) async -> Int? = { _ in nil }
        let best = await ProxyGuardRecoveryPlanner.bestUsableOption(
            options: options,
            excluding: "当前",
            nodeDelays: delays,
            maxSubGroupProbes: 6,
            probeOption: probe)
        XCTAssertEqual(best?.name, "node-fast")
        XCTAssertEqual(best?.delayMilliseconds, 90)
    }

    @MainActor
    func testPlannerExcludesCurrentOptionFromCandidates() async {
        let options = ["current", "node-a"]
        let delays = ["current": 50, "node-a": 200]
        let probe: (String) async -> Int? = { _ in nil }
        let best = await ProxyGuardRecoveryPlanner.bestUsableOption(
            options: options,
            excluding: "current",
            nodeDelays: delays,
            maxSubGroupProbes: 6,
            probeOption: probe)
        XCTAssertEqual(best?.name, "node-a")
    }

    @MainActor
    func testPlannerProbesSubGroupsUpToLimit() async {
        let options = ["g1", "g2", "g3", "g4"]
        var probed: [String] = []
        let probe: (String) async -> Int? = { name in
            probed.append(name)
            return 100
        }
        _ = await ProxyGuardRecoveryPlanner.bestUsableOption(
            options: options,
            excluding: "current",
            nodeDelays: [:],
            maxSubGroupProbes: 2,
            probeOption: probe)
        XCTAssertEqual(probed, ["g1", "g2"])
    }

    @MainActor
    func testPlannerReturnsNilWhenNothingUsable() async {
        let delays = ["node-a": 0, "node-b": 0]
        let probe: (String) async -> Int? = { _ in nil }
        let best = await ProxyGuardRecoveryPlanner.bestUsableOption(
            options: ["node-a", "node-b", "子组"],
            excluding: "当前",
            nodeDelays: delays,
            maxSubGroupProbes: 6,
            probeOption: probe)
        XCTAssertNil(best)
    }
}
