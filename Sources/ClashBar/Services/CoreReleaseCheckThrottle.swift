import Foundation

// v1.5 件C（CORE_UPGRADE_SPEC r10）：内核发布检查的节流与并发控制——按通道与架构分别
// 节流，打开面板每 6 小时至多检查一次；合并在途查询；旧响应不得覆盖新通道的请求。

struct CoreReleaseCheckKey: Hashable, Equatable, Sendable {
    let channel: CoreReleaseChannel
    let architecture: CoreArchitecture
}

/// 纯值类型节流器：状态由调用方（AppViewModel）持有，时间由调用方注入，可单测。
struct CoreReleaseCheckThrottle: Equatable, Sendable {
    static let defaultInterval: TimeInterval = 6 * 60 * 60

    let interval: TimeInterval
    /// 按通道＋架构分别记录上次检查时间（成败均计入冷却）。
    private(set) var lastCheckAt: [CoreReleaseCheckKey: Date] = [:]
    /// 在途查询合并：同键查询进行中时不再发起。
    private(set) var inFlightKeys: Set<CoreReleaseCheckKey> = []
    /// 请求代次：每次新查询开始递增，迟到响应按代次丢弃。
    private(set) var checkGeneration = 0

    init(interval: TimeInterval = CoreReleaseCheckThrottle.defaultInterval) {
        self.interval = interval
    }

    /// 是否允许发起新检查：节流窗口外且同键无在途查询。允许时登记在途并递增代次。
    mutating func admitCheck(key: CoreReleaseCheckKey, now: Date) -> Bool {
        guard !self.inFlightKeys.contains(key) else { return false }
        if let lastCheck = self.lastCheckAt[key], now.timeIntervalSince(lastCheck) < self.interval {
            return false
        }
        self.inFlightKeys.insert(key)
        self.lastCheckAt[key] = now
        self.checkGeneration += 1
        return true
    }

    /// 查询结束（成败都算）：移除在途标记。返回移除前的代次供迟到响应核对。
    @discardableResult
    mutating func finishCheck(key: CoreReleaseCheckKey) -> Int {
        self.inFlightKeys.remove(key)
        return self.checkGeneration
    }

    /// 代次是否仍为当前（旧响应不得覆盖新通道）。
    func isCurrent(generation: Int) -> Bool {
        generation == self.checkGeneration
    }
}
