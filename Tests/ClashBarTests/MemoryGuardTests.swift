import XCTest
@testable import ClashBar

/// 内存守护状态机全路径（MEMORY_GUARD_SPEC r3 §5 L1）：时钟由测试注入（fake clock），
/// 不靠真实等待。规格参数＝去抖 D=5／冷却 600s／连续上限 M=3；
/// v1.5 件H 接入验收：GC 尝试与实际重启分开计数——去抖通过先 `.collectGarbage`
/// （不消耗重启次数、不进冷却）；`.restart` 只是需求信号，实际计次与熔断在
/// consumeActualRestart（被拦截未重启不回调即不消耗、不熔断）。
/// 冷却结束后连续 D 个样本低于阈值 → 计数清零。
final class MemoryGuardTests: XCTestCase {
    private let threshold: Int64 = 500 * 1_048_576
    private let over: Int64 = 600 * 1_048_576
    private let below: Int64 = 100 * 1_048_576

    /// 喂样本直至得到非 none 决策（返回决策与所用时刻）。
    private func driveToDecision(_ engine: inout MemoryGuardEngine, now: TimeInterval) -> MemoryGuardEngine.Decision {
        for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
            _ = engine.ingest(self.over, now: now + TimeInterval(tick))
        }
        return engine.ingest(self.over, now: now + 10)
    }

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
        // 三轮实际重启（每轮：去抖通过 → GC 尝试 → 持续超限 → 实际重启计次）后第四轮熔断。
        for _ in 0..<4 {
            _ = self.driveToDecision(&engine, now: now)
            _ = engine.consumeActualRestart(now: now + 10)
            now += MemoryGuardEngine.cooldown + 30
        }
        XCTAssertEqual(engine.state.tripped, true)
        for tick in 0...20 {
            XCTAssertEqual(engine.ingest(self.over, now: now + TimeInterval(tick) * 60), .none)
        }
        XCTAssertEqual(engine.consumeActualRestart(now: now), false, "熔断后不再允许实际重启")
    }

    // MARK: - 去抖

    func testDebounceRequiresConsecutiveOverSamples() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for tick in 0..<(MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        // 件H：去抖通过先触发一次 GC（不消耗重启次数）。
        XCTAssertEqual(engine.ingest(self.over, now: 10), .collectGarbage)
        // GC 后等新样本：持续超限由新一轮去抖通过后给出实际重启需求。
        for tick in 11..<(11 + MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.ingest(self.over, now: 20), .restart)
    }

    func testSingleSpikeDoesNotTrigger() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        XCTAssertEqual(engine.ingest(self.over, now: 0), .none)
        for tick in 1...20 {
            XCTAssertEqual(engine.ingest(self.below, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 0)
    }

    // MARK: - 冷却（随实际重启计次起算）

    func testCooldownBlocksRetrigger() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        // 第一次超限事件：去抖通过 → GC 尝试 → 仍超限 → 实际重启（冷却自此起算）。
        let firstRestartAt: TimeInterval = 10
        XCTAssertEqual(self.driveToDecision(&engine, now: 0), .collectGarbage)
        for tick in 11..<(11 + MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt), .restart)
        XCTAssertEqual(engine.consumeActualRestart(now: firstRestartAt), true)
        // 冷却窗内持续超阈不触发（streak 持续累计）。
        for tick in 1..<(Int(MemoryGuardEngine.cooldown) - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt + TimeInterval(tick)), .none)
        }
        // 冷却窗内超阈 streak 持续累计，冷却结束后的第一个样本即第二次重启需求。
        XCTAssertEqual(
            engine.ingest(self.over, now: firstRestartAt + MemoryGuardEngine.cooldown), .restart)
        XCTAssertEqual(engine.state.consecutiveRestarts, 1, "需求不计数；计数只随实际重启")
        XCTAssertEqual(engine.consumeActualRestart(now: firstRestartAt + MemoryGuardEngine.cooldown), true)
        XCTAssertEqual(engine.state.consecutiveRestarts, 2)
    }

    // MARK: - 件H：GC 尝试与实际重启分开计数

    func testCollectGarbageDoesNotConsumeRestartCountOrCooldown() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        var now: TimeInterval = 0
        // 反复「超限去抖 → GC 触发 → 回落」的循环不消耗重启次数、不进冷却、不熔断。
        for _ in 0..<10 {
            XCTAssertEqual(self.driveToDecision(&engine, now: now), .collectGarbage)
            XCTAssertEqual(engine.state.consecutiveRestarts, 0)
            XCTAssertEqual(engine.state.cooldownUntil, 0)
            _ = engine.ingest(self.below, now: now + 11)
            now += 100
        }
        XCTAssertFalse(engine.state.tripped, "只做 GC 不得提前熔断")
    }

    func testGCAttemptFlagResetsOnlyAfterMemoryRecovers() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        XCTAssertEqual(self.driveToDecision(&engine, now: 0), .collectGarbage)
        // GC 后仍超限：同一轮超限事件内不再给出 GC 决策，直接给实际重启需求。
        for tick in 11..<(11 + MemoryGuardEngine.debounceSamples - 1) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.ingest(self.over, now: 20), .restart)
        // 内存回落复位 GC 尝试位：下一轮超限事件可再次先 GC。
        _ = engine.ingest(self.below, now: 21)
        XCTAssertEqual(self.driveToDecision(&engine, now: 100), .collectGarbage)
    }

    func testRestartDecisionAloneDoesNotConsumeOrTrip() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        // 被拦截的场景：反复给出重启需求但从不执行实际重启——不计数、不冷却、不熔断。
        XCTAssertEqual(self.driveToDecision(&engine, now: 0), .collectGarbage)
        // 同一轮超限事件内不再重复 GC，持续超限的每个样本都给出实际重启需求。
        for tick in 1..<MemoryGuardEngine.debounceSamples {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .none)
        }
        for tick in MemoryGuardEngine.debounceSamples..<(MemoryGuardEngine.debounceSamples + 40) {
            XCTAssertEqual(engine.ingest(self.over, now: TimeInterval(tick)), .restart)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 0, "需求不计数")
        XCTAssertEqual(engine.state.cooldownUntil, 0, "未实际重启不进冷却")
        XCTAssertFalse(engine.state.tripped, "被拦截不提前熔断")
    }

    func testConsumeActualRestartTripsOnFourth() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for round in 0..<3 {
            XCTAssertTrue(engine.consumeActualRestart(now: TimeInterval(round) * 700), "前三次实际重启放行")
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 3)
        XCTAssertFalse(engine.state.tripped)
        XCTAssertFalse(engine.consumeActualRestart(now: 2100), "第四次熔断（不执行本次重启）")
        XCTAssertTrue(engine.state.tripped)
    }

    func testConsumeActualRestartSetsCooldown() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        XCTAssertTrue(engine.consumeActualRestart(now: 1000))
        XCTAssertEqual(engine.state.cooldownUntil, 1000 + MemoryGuardEngine.cooldown)
        XCTAssertEqual(engine.state.overThresholdStreak, 0)
    }

    // MARK: - 计数清零

    func testCounterResetsAfterSustainedRecovery() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        // 两次实际重启（每轮：去抖＋GC＋持续超限 → 需求 → 实际计次；重启后内存回落，
        // 第二轮起点在第一轮冷却之后，GC 尝试位已随回落复位）。
        var restartAt: [TimeInterval] = []
        for round in 0..<2 {
            let base = TimeInterval(round) * (MemoryGuardEngine.cooldown + 30)
            XCTAssertEqual(self.driveToDecision(&engine, now: base), .collectGarbage)
            for tick in 1..<MemoryGuardEngine.debounceSamples {
                _ = engine.ingest(self.over, now: base + TimeInterval(tick))
            }
            let at = base + 10
            XCTAssertEqual(engine.ingest(self.over, now: at), .restart)
            XCTAssertTrue(engine.consumeActualRestart(now: at))
            restartAt.append(at)
            // 重启生效、内存回落（GC 尝试位复位）。
            _ = engine.ingest(self.below, now: at + 1)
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
        for _ in 0..<3 {
            XCTAssertEqual(self.driveToDecision(&engine, now: leakBase), .collectGarbage)
            for tick in 1..<MemoryGuardEngine.debounceSamples {
                _ = engine.ingest(self.over, now: leakBase + TimeInterval(tick))
            }
            XCTAssertEqual(engine.ingest(self.over, now: leakBase + 10), .restart)
            XCTAssertTrue(engine.consumeActualRestart(now: leakBase + 10))
            _ = engine.ingest(self.below, now: leakBase + 11)
            leakBase += MemoryGuardEngine.cooldown + 30
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 3)
        XCTAssertFalse(engine.state.tripped)
    }

    func testCooldownSamplesBelowThresholdDoNotAccumulate() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        let firstRestartAt: TimeInterval = 20
        XCTAssertEqual(self.driveToDecision(&engine, now: 0), .collectGarbage)
        for tick in 1..<MemoryGuardEngine.debounceSamples {
            _ = engine.ingest(self.over, now: TimeInterval(tick))
        }
        XCTAssertEqual(engine.ingest(self.over, now: firstRestartAt), .restart)
        XCTAssertTrue(engine.consumeActualRestart(now: firstRestartAt))
        // 冷却窗内低样本不计入清零窗口（计数不归零）。
        for tick in 1..<(Int(MemoryGuardEngine.cooldown) - 5) {
            XCTAssertEqual(engine.ingest(self.below, now: firstRestartAt + TimeInterval(tick)), .none)
        }
        XCTAssertEqual(engine.state.consecutiveRestarts, 1)
    }

    // MARK: - 边界

    func testThresholdBoundaryDoesNotTriggerAtExactValue() {
        var engine = MemoryGuardEngine(thresholdBytes: self.threshold)
        for tick in 0...20 {
            XCTAssertEqual(engine.ingest(self.threshold, now: TimeInterval(tick)), .none)
        }
    }
}
