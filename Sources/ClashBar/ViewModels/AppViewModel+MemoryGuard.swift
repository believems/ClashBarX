import Foundation
import os

// 内核内存守护（MEMORY_GUARD_SPEC r3，IL3QHI 批 A·Mac 先行）：内存样本超阈值去抖 →
// （v1.5 件H：debug 日志级别下先 PUT /debug/gc，回落复位，不可用或持续超限才继续）→
// 重启内核（复用既有 restartCore 链）→ 冷却 600s → 连续重启上限熔断（会话内停用）。
// v1.5 件H 接入验收：「垃圾回收尝试」与「实际重启」分开计数——只做 GC 不消耗重启
// 次数、不触发熔断；GC 成功后内存回落才复位 GC 尝试位；实际重启被拦截（事务／
// 远程目标／动作互斥）不计数；异步返回后复核目标、阈值、守护开关与最新内存样本，
// 远程目标的数据不得触发本地重启。样本源＝memory WS 流（守护开启时流常开，见
// AppViewModel+Polling 两分支）；通知走 ProxyGuardNotifier（provisional 授权）。
// 状态机为纯逻辑（时钟由调用方注入），与 Windows 侧共享同一规格（MEMORY_GUARD_SPEC §2.1）。

/// 内存守护状态机：去抖 D=5 样本 / 冷却 600s / 连续上限 M=3（自守护启用起累计）；
/// 冷却结束后连续 D 个样本低于阈值 → 计数清零。
struct MemoryGuardEngine: Equatable {
    static let debounceSamples = 5
    static let cooldown: TimeInterval = 600
    static let maxRestarts = 3

    enum Decision: Equatable {
        case none
        /// 超限去抖通过且本轮未尝试过 GC：先触发一次内核垃圾回收——不消耗重启
        /// 次数、不进冷却（件H）；GC 不可用或 GC 后持续超限才走原阶梯重启。
        case collectGarbage
        /// 需要实际重启：调用方确认本次重启确实会执行（未被拦截）后回调
        /// consumeActualRestart 计次；被拦截未重启不回调（不消耗、不熔断、不误报）。
        case restart
    }

    struct State: Equatable {
        var overThresholdStreak = 0
        var belowThresholdStreak = 0
        var consecutiveRestarts = 0
        var cooldownUntil: TimeInterval = 0
        var tripped = false
        /// 件H：本轮超限事件中是否已尝试过垃圾回收（内存回落才复位）。
        var garbageCollectionAttempted = false
    }

    let thresholdBytes: Int64
    var state = State()

    /// 喂入一个内存样本（字节）与当前时刻，返回守护决策。纯逻辑，时钟由调用方注入。
    /// 计次与决策分离（件H 接入验收）：`.collectGarbage` 与 `.restart` 都不在这里
    /// 消耗重启次数——实际重启的计次与熔断只在 consumeActualRestart。
    mutating func ingest(_ bytes: Int64, now: TimeInterval) -> Decision {
        guard !self.state.tripped, self.thresholdBytes > 0 else { return .none }
        if bytes > self.thresholdBytes {
            self.state.belowThresholdStreak = 0
            self.state.overThresholdStreak += 1
            guard self.state.overThresholdStreak >= Self.debounceSamples,
                  now >= self.state.cooldownUntil
            else { return .none }
            if !self.state.garbageCollectionAttempted {
                // 件H：先 GC——去抖重计（GC 后等新样本：回落复位，持续超限由下一轮
                // 去抖通过走原阶梯重启），不消耗重启次数、不触发熔断。
                self.state.garbageCollectionAttempted = true
                self.state.overThresholdStreak = 0
                return .collectGarbage
            }
            return .restart
        }
        self.state.overThresholdStreak = 0
        self.state.garbageCollectionAttempted = false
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

    /// 件H：实际重启的计次与熔断判定（与 GC 尝试分开计数）。仅在确认本次重启确实
    /// 会执行（未被事务、远程目标或动作互斥拦截）后调用；返回 false＝连续重启上限
    /// 已到（已熔断），本次不得再重启。
    @discardableResult
    mutating func consumeActualRestart(now: TimeInterval) -> Bool {
        guard !self.state.tripped else { return false }
        self.state.consecutiveRestarts += 1
        self.state.cooldownUntil = now + Self.cooldown
        self.state.overThresholdStreak = 0
        if self.state.consecutiveRestarts > Self.maxRestarts {
            self.state.tripped = true
            return false
        }
        return true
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
    /// 件H：远程目标（预览／纯远程）的数据不得触发本地重启，不喂本地引擎。
    func ingestMemorySample(_ bytes: Int64) {
        guard !self.isRemoteTarget, !self.showsDashboard, self.memoryGuardEnabled,
              var engine = self.memoryGuardEngine else { return }
        let decision = engine.ingest(bytes, now: Date().timeIntervalSinceReferenceDate)
        self.memoryGuardEngine = engine
        switch decision {
        case .none:
            break
        case .collectGarbage:
            // 件H：仅 debug 日志级别先触发 /debug/gc；非 debug 不额外请求，直接走
            // 实际重启路径。GC 成功后等新样本（回落复位），不立即重启。
            if self.coreRunsAtDebugLogLevel {
                Task { [self] in
                    if await self.attemptCoreGC() { return }
                    await self.performMemoryGuardRestartIfStillOverThreshold(
                        thresholdBytes: engine.thresholdBytes)
                }
            } else {
                Task { [self] in
                    await self.performMemoryGuardRestartIfStillOverThreshold(
                        thresholdBytes: engine.thresholdBytes)
                }
            }
        case .restart:
            Task { [self] in
                await self.performMemoryGuardRestartIfStillOverThreshold(
                    thresholdBytes: engine.thresholdBytes)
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

    /// 件H：实际重启前复核（异步返回后再核对目标、阈值、守护开关和最新内存样本）
    /// 与计次——被拦截（事务／远程／动作互斥）或内存已回落时不重启、不计数、
    /// 不误报已重启，也不因被拦截提前熔断。
    /// 单一在途控制（评审 I1）：检查并置位在同一主线程同步段内完成（两者之间不得有
    /// 等待点），重启调用返回后清除；在途期间到达的其他决策任务（如慢 GC 失败后的
    /// 回退任务）直接结束，不消耗计数、不重复重启。
    private func performMemoryGuardRestartIfStillOverThreshold(thresholdBytes: Int64) async {
        guard !self.memoryGuardRestartInFlight else { return }
        guard self.canPerformMemoryGuardRestartNow(thresholdBytes: thresholdBytes) else {
            // 拦截只是推迟：复位去抖，避免长事务期间每个超限样本都再产生一个空转
            // 决策任务（复位后需重新积累连续超限样本才会再决策）。
            self.resetMemoryGuardDebounceAfterInterception()
            return
        }
        guard var engine = self.memoryGuardEngine, engine.thresholdBytes == thresholdBytes else { return }
        self.memoryGuardRestartInFlight = true
        defer { self.memoryGuardRestartInFlight = false }
        let allowed = engine.consumeActualRestart(now: Date().timeIntervalSinceReferenceDate)
        self.memoryGuardEngine = engine
        if !allowed {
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
            return
        }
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

    /// 件H：实际重启可执行判定——守护开关仍开、阈值未被改（引擎未被重建）、目标
    /// 仍是本地、无内核操作／升级事务在途、引擎不在刚重启过的冷却窗内（迟到的
    /// 决策任务被冷却挡住，见 I1）、最新内存样本仍超限。
    private func canPerformMemoryGuardRestartNow(thresholdBytes: Int64) -> Bool {
        guard let engine = self.memoryGuardEngine, engine.thresholdBytes == thresholdBytes, self.memoryGuardEnabled,
              !self.isRemoteTarget, !self.showsDashboard, !self.isCoreActionProcessing, !self.isCoreUpgradeInFlight,
              Date().timeIntervalSinceReferenceDate >= engine.state.cooldownUntil,
              self.memory.inuse > thresholdBytes else { return false }
        return true
    }

    /// 件H（评审 I1）：被拦截的决策任务复位去抖（不动计数、冷却与 GC 尝试位）。
    private func resetMemoryGuardDebounceAfterInterception() {
        guard var engine = self.memoryGuardEngine, engine.state.overThresholdStreak > 0 else { return }
        engine.state.overThresholdStreak = 0
        self.memoryGuardEngine = engine
    }
}
