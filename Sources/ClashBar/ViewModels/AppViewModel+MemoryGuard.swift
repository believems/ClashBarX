import Foundation
import os

// 内核内存守护（MEMORY_GUARD_SPEC r3，IL3QHI 批 A·Mac 先行）：内存样本超阈值去抖 →
// 重启内核（复用既有 restartCore 链）→ 冷却 600s → 连续重启上限熔断（会话内停用）。
// 样本源＝memory WS 流（守护开启时流常开，见 AppViewModel+Polling 两分支）；
// 通知走 ProxyGuardNotifier（provisional 授权，挂机回来可见）。
// 状态机为纯逻辑（时钟由调用方注入），与 Windows 侧共享同一规格（MEMORY_GUARD_SPEC §2.1）。

/// 内存守护状态机：去抖 D=5 样本 / 冷却 600s / 连续上限 M=3（自守护启用起累计）；
/// 冷却结束后连续 D 个样本低于阈值 → 计数清零。
struct MemoryGuardEngine: Equatable {
    static let debounceSamples = 5
    static let cooldown: TimeInterval = 600
    static let maxRestarts = 3

    enum Decision: Equatable {
        case none
        case restart
        case trip
    }

    struct State: Equatable {
        var overThresholdStreak = 0
        var belowThresholdStreak = 0
        var consecutiveRestarts = 0
        var cooldownUntil: TimeInterval = 0
        var tripped = false
    }

    let thresholdBytes: Int64
    var state = State()

    /// 喂入一个内存样本（字节）与当前时刻，返回守护决策。纯逻辑，时钟由调用方注入。
    mutating func ingest(_ bytes: Int64, now: TimeInterval) -> Decision {
        guard !self.state.tripped, self.thresholdBytes > 0 else { return .none }
        if bytes > self.thresholdBytes {
            self.state.belowThresholdStreak = 0
            self.state.overThresholdStreak += 1
            guard self.state.overThresholdStreak >= Self.debounceSamples,
                  now >= self.state.cooldownUntil
            else { return .none }
            self.state.consecutiveRestarts += 1
            if self.state.consecutiveRestarts > Self.maxRestarts {
                self.state.tripped = true
                return .trip
            }
            self.state.cooldownUntil = now + Self.cooldown
            self.state.overThresholdStreak = 0
            return .restart
        }
        self.state.overThresholdStreak = 0
        guard self.state.consecutiveRestarts > 0, now >= self.state.cooldownUntil else {
            self.state.belowThresholdStreak = 0
            return .none
        }
        self.state.belowThresholdStreak += 1
        if self.state.belowThresholdStreak >= Self.debounceSamples {
            self.state.consecutiveRestarts = 0
            self.state.belowThresholdStreak = 0
        }
        return .none
    }
}

// MARK: - Type + MemoryGuard

extension AppViewModel {
    /// 守护开关（档位 0 = 关闭）。
    var memoryGuardEnabled: Bool {
        self.memoryGuardThresholdMB > 0
    }

    /// 开关打开或启动恢复时调用（幂等，对齐 startProxyGuardIfNeeded 先例）：
    /// 重建引擎（档位变更即重置守护状态）并立即重算数据获取策略——
    /// 既有触发集只有面板显隐/页签切换/状态栏模式，开关切换不在集内，须显式调。
    func startMemoryGuardIfNeeded() {
        guard self.memoryGuardEnabled else { return }
        let thresholdBytes = Int64(self.memoryGuardThresholdMB) * 1_048_576
        if self.memoryGuardEngine?.thresholdBytes != thresholdBytes {
            self.memoryGuardEngine = MemoryGuardEngine(thresholdBytes: thresholdBytes)
        }
        Task { await ProxyGuardNotifier.requestAuthorizationIfNeeded() }
        self.updateDataAcquisitionPolicy()
    }

    func stopMemoryGuard() {
        self.memoryGuardEngine = nil
        self.updateDataAcquisitionPolicy()
    }

    /// memory WS 流每个样本喂入（onDecoded 与既有 memory = snapshot 同一 MainActor 上下文）。
    func ingestMemorySample(_ bytes: Int64) {
        guard self.memoryGuardEnabled, var engine = self.memoryGuardEngine else { return }
        let decision = engine.ingest(bytes, now: Date().timeIntervalSinceReferenceDate)
        self.memoryGuardEngine = engine
        switch decision {
        case .none:
            break
        case .restart:
            self.appendLog(
                level: "warning",
                message: self.tr(
                    "app.memoryguard.restarted",
                    self.memoryGuardThresholdMB))
            Task { [self] in
                await ProxyGuardNotifier.postMemoryGuardRestarted(
                    title: self.tr("app.memoryguard.notifier.restarted.title"),
                    body: self.tr("app.memoryguard.notifier.restarted.body"))
                await self.restartCore(trigger: .restart)
            }
        case .trip:
            self.appendLog(
                level: "error",
                message: self.tr(
                    "app.memoryguard.tripped",
                    self.memoryGuardThresholdMB,
                    MemoryGuardEngine.maxRestarts))
            Task { [self] in
                await ProxyGuardNotifier.postMemoryGuardTripped(
                    title: self.tr("app.memoryguard.notifier.tripped.title"),
                    body: self.tr("app.memoryguard.notifier.tripped.body"))
            }
        }
    }
}
