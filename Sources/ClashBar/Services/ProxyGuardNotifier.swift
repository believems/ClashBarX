import Foundation
import UserNotifications

/// 件M I1：内核停摆且系统代理悬挂的通知标识（同标识符相互替换＝同一事件不
/// 堆叠；文件级常量供 AppDelegate 的 nonisolated 点击回调比对）。
let systemProxyStallNotificationIdentifier = "clashbarx.systemproxy.stall"

/// v1.5 件L L2.3b：回放未恢复汇总通知标识（同标识符相互替换＝同一事件不堆叠；
/// 模型侧测试注入点经此常量比对）。
let regionLockReplayUnrestoredNotificationIdentifier = "clashbarx.regionlock.replay-unrestored"

/// 代理守护的桌面通知：授权走 provisional（静默、不弹窗），通知只进通知中心——
/// 挂机无人在场时回来可见；想横幅提醒的用户可在系统设置里自行升级授权。
/// 文案由调用方本地化后传入；测试与命令行环境没有通知中心，静默跳过。
@MainActor
enum ProxyGuardNotifier {
    private static let recoveredIdentifier = "clashbarx.proxyguard.recovered"
    private static let exhaustedIdentifier = "clashbarx.proxyguard.exhausted"
    private static let memoryGuardRestartedIdentifier = "clashbarx.memoryguard.restarted"
    private static let memoryGuardTrippedIdentifier = "clashbarx.memoryguard.tripped"
    private static let manualKeptIdentifier = "clashbarx.proxyguard.manual-kept"
    private static let chainUnknownIdentifier = "clashbarx.proxyguard.chain-unknown"
    /// v1.5 件L L2.3a：地区锁定通知（偏离发现／提示重测）。
    private static let regionLockIdentifier = "clashbarx.regionlock.notice"

    static func requestAuthorizationIfNeeded() async {
        guard self.hasNotificationCenter else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.provisional])
    }

    /// 同一标识符的通知相互替换，不堆叠。
    static func postRecovered(title: String, body: String) async {
        await self.post(identifier: self.recoveredIdentifier, title: title, body: body)
    }

    /// 件M I1：停摆通知（provisional 授权，静默进通知中心；正文为固定文案，
    /// 不含端口等可变信息）。
    static func postSystemProxyStall(title: String, body: String) async {
        await self.post(identifier: systemProxyStallNotificationIdentifier, title: title, body: body)
    }

    static func postRecoveryExhausted(title: String, body: String) async {
        await self.post(identifier: self.exhaustedIdentifier, title: title, body: body)
    }

    static func postMemoryGuardRestarted(title: String, body: String) async {
        await self.post(identifier: self.memoryGuardRestartedIdentifier, title: title, body: body)
    }

    /// v1.5 件L L1：「已保持」（手选组不可用，未自动切换）通知。
    static func postManualKept(title: String, body: String) async {
        await self.post(identifier: self.manualKeptIdentifier, title: title, body: body)
    }

    /// v1.5 件L L1：「链路未知」（无法确认探测链路，本轮未自动改选）通知。
    static func postChainUnknown(title: String, body: String) async {
        await self.post(identifier: self.chainUnknownIdentifier, title: title, body: body)
    }

    /// v1.5 件L L2.3a：地区锁定通知（同标识符相互替换，不堆叠）。
    static func postRegionLockNotice(title: String, body: String) async {
        await self.post(identifier: self.regionLockIdentifier, title: title, body: body)
    }

    /// v1.5 件L L2.3a：撤下地区锁定通知（状态恢复后清掉「保护未确认」持续告警）。
    static func retractRegionLockNotice() async {
        guard self.hasNotificationCenter else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(
            withIdentifiers: [self.regionLockIdentifier])
    }

    /// v1.5 件L L2.3b：回放连续失败汇总（同标识符相互替换，不堆叠）。
    static func postRegionLockReplayUnrestored(title: String, body: String) async {
        await self.post(
            identifier: regionLockReplayUnrestoredNotificationIdentifier, title: title, body: body)
    }

    static func postMemoryGuardTripped(title: String, body: String) async {
        await self.post(identifier: self.memoryGuardTrippedIdentifier, title: title, body: body)
    }

    private static func post(identifier: String, title: String, body: String) async {
        guard self.hasNotificationCenter, !title.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    private static var hasNotificationCenter: Bool {
        // swift-test 宿主是 Xcode 的 xctest runner，其 bundleIdentifier 不带 .xctest 后缀，
        // 仅按后缀判定会误放行并在取通知中心时崩溃（v1.5 件H 测试暴露）。
        guard NSClassFromString("XCTestCase") == nil,
              let bundleIdentifier = Bundle.main.bundleIdentifier else { return false }
        return !bundleIdentifier.hasSuffix(".xctest")
    }
}
