import Foundation
import os

// 内核内存守护（MEMORY_GUARD_SPEC r3，IL3QHI 批 A·Mac 先行）：内存样本超阈值去抖 →
// （v1.5 件H：debug 日志级别下先 PUT /debug/gc，接口不可用或仍超限才继续）→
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
        // 件H：低于阈值的样本标志本轮超限事件结束，GC 尝试位随之复位，下一轮可再先触发 GC。
        if bytes <= engine.thresholdBytes { self.memoryGuardGCCAttempted = false }
        let decision = engine.ingest(bytes, now: Date().timeIntervalSinceReferenceDate)
        self.memoryGuardEngine = engine
        switch decision {
        case .none:
            break
        case .restart:
            // 件H：内核以 debug 日志级别运行且本轮尚未尝试过时，先触发 /debug/gc 而不立即重启；
            // GC 接口不可用、或本轮已试过仍超限 → 原阶梯重启。非 debug 直接走原流程，不额外提示。
            if !self.memoryGuardGCCAttempted, self.coreRunsAtDebugLogLevel {
                self.memoryGuardGCCAttempted = true
                Task { [self] in
                    if await self.attemptCoreGC() { return }
                    await self.performMemoryGuardRestart()
                }
            } else {
                Task { [self] in
                    await self.performMemoryGuardRestart()
                }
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

    /// 件H：日志级别来源＝既有设置同步链路（本地 settingsLogLevel / 远程 remoteConfig 的 log-level）。
    private var coreRunsAtDebugLogLevel: Bool {
        let level = self.stringValue(for: .logLevel).trimmed.lowercased()
        return ConfigLogLevel(rawValue: level) == .debug
    }

    /// 件H：触发内核垃圾回收（PUT /debug/gc）。返回是否成功触发。
    private func attemptCoreGC() async -> Bool {
        guard let client = self.apiClient else { return false }
        do {
            try await client.requestNoResponse(.triggerCoreGC)
            self.appendLog(level: "info", message: self.tr("app.memoryguard.gc_triggered"))
            return true
        } catch {
            self.appendLog(level: "warning", message: self.tr("app.memoryguard.gc_unavailable"))
            return false
        }
    }

    private func performMemoryGuardRestart() async {
        self.appendLog(
            level: "warning",
            message: self.tr(
                "app.memoryguard.restarted",
                self.memoryGuardThresholdMB))
        await ProxyGuardNotifier.postMemoryGuardRestarted(
            title: self.tr("app.memoryguard.notifier.restarted.title"),
            body: self.tr("app.memoryguard.notifier.restarted.body"))
        await self.restartCore(trigger: .restart)
    }
}
