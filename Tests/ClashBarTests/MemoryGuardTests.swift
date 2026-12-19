import XCTest
@testable import ClashBar

/// 内存守护状态机全路径（MEMORY_GUARD_SPEC r3 §5 L1）：时钟由测试注入（fake clock），
/// 不靠真实等待。规格参数＝去抖 D=5／冷却 600s／连续上限 M=3（自守护启用起累计）；
/// 冷却结束后连续 D 个样本低于阈值 → 计数清零。
final class MemoryGuardTests: XCTestCase {
    private let threshold: Int64 = 500 * 1_048_576
    private let over: Int64 = 600 * 1_048_576
    private let below: Int64 = 100 * 1_048_576

    // MARK: - 关闭档全静默

    func testDisabledThresholdIngestsSilently() {
        var engine = MemoryGuardEngine(thresholdBytes: 0)
        for tick in 0...20 {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick) * 60), .none)
        }
        XCTAssertFalse(engine.state.tripped)
    }

    func testTrippedEngineStaysSilent() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        var now: TimeInterval = 0
        // 三轮重启 + 冷却后第四轮触发点 → 熔断。
        for _ in 0..<4 {
            for _ in 0..<MemoryGuardEngine.debounceSamples {
                _ = engine.ingest(self.over, now: now)
            }
            now += MemoryGuardEngine.cooldown + 1
        }
        XCTAssertEqual(engine.state.tripped, true)
        for tick in 0...20 {
            XCTAssertEqual(engine.ingest(self.over, now: now + TimeInterval(tick) * 60), .none)
        }
    }

    // MARK: - 去抖

    func testDebounceRequiresConsecutiveOverSamples() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.ingest(self.over, now: 10), .restart)
    }

    func testSingleSpikeDoesNotTrigger() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        XCTAssertEqual(engine.ingest(self.over, now: 0), .none)
        for tick in 1...20 {
            XCTAssertEqual(engine.ingest(self.below, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 0)
    }

    // MARK: - 冷却

    func testCooldownBlocksRetrigger() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        // 前 D-1 个样本累计去抖。
        for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        // 第 D 个样本触发第一次重启，冷却窗从该时刻起算。
        let firstRestartAt: TimeInterval = 10
        XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt), .restart)
        // 冷却窗内持续超阈不触发。
        for tick in 1..<(Int(MemoryGuardEngine.cooldown) - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt + TimeInterval(tick)), .none)
        }
        // 冷却窗内超阈 streak 持续累计，冷却结束后的第一个样本即第二次重启。
        XCTAssertEqual(
            engine.ingest(self.over, now: firstRestartAt + MemoryGuardEngine.cooldown),
            .restart)
        XCTAssertEqual(engine.state.consecutiveRestarts, 2)
    }

    // MARK: - 计数清零

    func testCounterResetsAfterSustainedRecovery() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        // 两次重启（每轮：D-1 个累计样本 + 第 D 个触发；第二轮起点在第一轮冷却之后）。
        var restartAt: [TimeInterval] = []
        for round in 0..<2 {
            let base = TimeInterval(round) * (MemoryGuardEngine.cooldown + 30)
            for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
                _ = engine.ingest(self.over, now: base + TimeInterval(tick))
            }
            let at = base + 10
            XCTAssertEqual(engine.ingest(self.over, now: at), .restart)
            restartAt.append(at)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 2)
        // 冷却结束后连续 D 个样本低于阈值 → 计数清零。
        let afterCooldown = restartAt[1] + MemoryGuardEngine.cooldown + 30
        for tick in 0..<MemoryGuardEngine.debounceSamples {
            XCTAssertEqual(engine.ingest(self.below, now: afterCooldown + TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 0)
        // 再泄漏：从 1 重新计（累计 3 轮不会熔断——历史已清零）。
        var leakBase = afterCooldown + TimeInterval(MemoryGuardEngine.debounceSamples) + 60
        for round in 0..<3 {
            for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
                _ = engine.ingest(self.over, now: leakBase + TimeInterval(tick))
            }
            XCTAssertEqual(engine.ingest(self.over, now: leakBase + 10), .restart)
            leakBase += MemoryGuardEngine.cooldown + 30
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 3)
        XCTAssertFalse(engine.state.tripped)
    }

    func testCooldownSamplesBelowThresholdDoNotAccumulate() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        let firstRestartAt: TimeInterval = 20
        XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt), .restart)
        // 冷却窗内低样本不计入清零窗口（计数不归零）。
        for tick in 1..<(Int(MemoryGuardEngine.cooldown) - 5) {
            XCTAssertEqual(engine.ingest(self.below, now: firstRestartAt + TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 1)
    }

    // MARK: - 熔断

    func testTripsAfterMaxRestartsWithoutRecovery() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        var now: TimeInterval = 0
        var restarts = 0
        var decision: MemoryGuardEngine.Decision = .none
        // 每轮：D-1 个累计样本 + 第 D 个触发判定；时间跳过冷却窗（冷却内不喂样本，streak 从零重计）。
        while !engine.state.tripped, restarts < 10 {
            for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
                _ = engine.ingest(self.over, now: now + TimeInterval(tick))
            }
            decision = engine.ingest(self.over, now: now + 10)
            if decision == .restart {
                restarts += 1
                now += 10 + MemoryGuardEngine.cooldown + 1
            } else {
                break
            }
        }
        XCTAssertEqual(decision, .trip)
        XCTAssertEqual(restarts, MemoryGuardEngine.maxRestarts)
        XCTAssertTrue(engine.state.tripped)
    }

    // MARK: - 边界

    func testThresholdBoundaryDoesNotTriggerAtExactValue() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for tick in 0...20 {
            XCTAssertEqual(engine.ingest(self.threshold, now: TimeInterval(tick)), .none)
        }
    }
}
