import XCTest
@testable import ClashBar

/// v1.5 件G D8（CORE_UPGRADE_SPEC r11）：内核异常退出退避自启的纯判定——
/// 虚拟时钟推进退避序列（2／6／15 秒）、600 秒滚动窗口边界（恰满 600 秒样本过期）、
/// 启动前计次、第三次成功不熔断、成功结束本次重试但不清空滚动记录、
/// 只有手动启动／手动重启／主动切换配置才重置。
final class CoreCrashRestartPolicyTests: XCTestCase {
    func testRetryDelaySequenceFollowsTwoSixFifteenSeconds() {
        var policy = CoreCrashRestartPolicy()
        XCTAssertEqual(policy.admitLaunch(now: 0), .launch(delay: 2, attempt: 1))
        policy.recordLaunchFailure()
        XCTAssertEqual(policy.admitLaunch(now: 1), .launch(delay: 6, attempt: 2))
        policy.recordLaunchFailure()
        XCTAssertEqual(policy.admitLaunch(now: 2), .launch(delay: 15, attempt: 3))
    }

    func testCustomRetryDelaysAreHonored() {
        var policy = CoreCrashRestartPolicy(retryDelays: [0.05, 0.1, 0.2])
        XCTAssertEqual(policy.admitLaunch(now: 0), .launch(delay: 0.05, attempt: 1))
        policy.recordLaunchFailure()
        XCTAssertEqual(policy.admitLaunch(now: 1), .launch(delay: 0.1, attempt: 2))
        policy.recordLaunchFailure()
        XCTAssertEqual(policy.admitLaunch(now: 2), .launch(delay: 0.2, attempt: 3))
    }

    func testRefusesAfterThreeConsecutiveFailures() {
        var policy = CoreCrashRestartPolicy()
        for round in 0..<3 {
            _ = policy.admitLaunch(now: TimeInterval(round))
            policy.recordLaunchFailure()
        }
        XCTAssertEqual(
            policy.admitLaunch(now: 100),
            .refused(reason: .consecutiveFailuresExhausted),
            "退避三次（2／6／15）后停止")
    }

    /// 启动前计次：判定通过即记录自启时刻（启动抛错、握手超时也在窗口内）。
    func testPreLaunchCountingRecordsTimestampOnAdmission() {
        var policy = CoreCrashRestartPolicy()
        XCTAssertEqual(policy.admitLaunch(now: 100), .launch(delay: 2, attempt: 1))
        XCTAssertEqual(policy.state.launchTimes, [100], "计次发生在实际启动之前")
    }

    /// 三次自启均成功（每次成功结束本次重试）：滚动记录保留 → 第四次按预算拒绝。
    func testRollingWindowBudgetExhaustedAfterThreeSuccessfulLaunches() {
        var policy = CoreCrashRestartPolicy()
        var now: TimeInterval = 0
        for _ in 0..<3 {
            guard case .launch = policy.admitLaunch(now: now) else {
                return XCTFail("窗口内前三次应放行")
            }
            policy.recordLaunchSuccess()
            now += 50
        }
        XCTAssertEqual(policy.state.launchTimes.count, 3, "成功不清空滚动记录")
        XCTAssertEqual(policy.state.consecutiveFailures, 0, "第三次成功不熔断")
        XCTAssertEqual(
            policy.admitLaunch(now: now),
            .refused(reason: .rollingWindowBudgetExhausted),
            "600 秒窗口内实际发起的自启最多三次")
    }

    func testRollingWindowBoundaryAtExactlySixHundredSeconds() {
        var policy = CoreCrashRestartPolicy()
        policy.state.launchTimes = [100, 101, 102]
        XCTAssertEqual(
            policy.admitLaunch(now: 699),
            .refused(reason: .rollingWindowBudgetExhausted),
            "不足 600 秒的样本仍在窗口内")
        policy.state.launchTimes = [100, 101, 102]
        guard case let .launch(delay, attempt) = policy.admitLaunch(now: 700) else {
            return XCTFail("恰满 600 秒的最旧样本应过期并释放一个预算")
        }
        XCTAssertEqual(delay, 2)
        XCTAssertEqual(attempt, 1)
        XCTAssertEqual(policy.state.launchTimes, [101, 102, 700])
    }

    /// 成功结束本次重试（连续失败清零）但不清空滚动记录。
    func testSuccessClearsConsecutiveFailuresButKeepsRollingRecord() {
        var policy = CoreCrashRestartPolicy()
        _ = policy.admitLaunch(now: 0)
        policy.recordLaunchFailure()
        policy.recordLaunchSuccess()
        XCTAssertEqual(policy.state.consecutiveFailures, 0)
        XCTAssertEqual(policy.state.launchTimes.count, 1)
        // 新一轮故障从 2 秒重新退避。
        XCTAssertEqual(policy.admitLaunch(now: 10), .launch(delay: 2, attempt: 1))
    }

    /// 只有用户手动启动、手动重启或主动切换配置才重置（连续失败与滚动记录一并清空）。
    func testResetClearsConsecutiveFailuresAndRollingRecord() {
        var policy = CoreCrashRestartPolicy()
        _ = policy.admitLaunch(now: 0)
        policy.recordLaunchFailure()
        _ = policy.admitLaunch(now: 1)
        policy.recordLaunchFailure()
        policy.reset()
        XCTAssertEqual(policy.state, CoreCrashRestartPolicy.State())
        XCTAssertEqual(policy.admitLaunch(now: 2), .launch(delay: 2, attempt: 1))
        XCTAssertEqual(policy.state.launchTimes, [2])
    }

    /// 计次后放弃启动（退避等待中意愿被撤销）不回退本次计次——宁可少自启。
    func testAdmittedLaunchCountIsNotRefundedWhenAbandoned() {
        var policy = CoreCrashRestartPolicy()
        _ = policy.admitLaunch(now: 0)
        // 模拟启动从未发生（意愿撤销），计次保留。
        XCTAssertEqual(policy.state.launchTimes.count, 1)
        policy.recordLaunchSuccess()
        XCTAssertEqual(policy.state.consecutiveFailures, 0)
        var now: TimeInterval = 10
        for _ in 0..<2 {
            guard case .launch = policy.admitLaunch(now: now) else {
                return XCTFail("窗口内应继续放行")
            }
            now += 1
        }
        XCTAssertEqual(
            policy.admitLaunch(now: now), .refused(reason: .rollingWindowBudgetExhausted))
    }
}
