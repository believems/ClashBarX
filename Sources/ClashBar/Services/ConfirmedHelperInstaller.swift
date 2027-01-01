import Foundation
import os
import ProxyHelperShared

/// 件N：带提交确认的 Helper 安装执行器——系统代理开关与孤儿清理两条授权安装路径
/// 共用同一事务终局：并发核对（等标记→应答→写回执）、失败分类、三态返回。
struct ConfirmedHelperInstaller: Sendable {
    /// 应答探针：对提交点之后的新 Helper 做一次真实通信（XPC ping＋版本回读）。
    /// false＝不应答或版本不符。
    let probe: @Sendable () async -> Bool
    /// osascript 授权弹窗说明（系统弹窗不渲染该文案，走调用方日志先行说明的既有约定）。
    let authorizationPrompt: String?
    /// 可注入的当前时刻（单测拨快授权停留／探针耗时）；默认单调时钟。
    let now: @Sendable () -> ContinuousClock.Instant

    /// 自标记出现起的核对预算（探针＋写回执）。必须小于脚本回执等待 10 秒（D25）：
    /// 预算内写回执才赶得上脚本窗口，预算先于脚本回执到期则不写、由脚本按 N4 回滚。
    /// 授权弹窗上的停留不计入（见 verifyNewHelperAndWriteReceipt 注释）。
    static let postMarkerBudgetSeconds = 8

    private static let log = Logger(subsystem: "com.clashbar", category: "helper-install")

    init(
        probe: @escaping @Sendable () async -> Bool,
        authorizationPrompt: String?,
        now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now })
    {
        self.probe = probe
        self.authorizationPrompt = authorizationPrompt
        self.now = now
    }

    /// 运行一次事务化安装。环境校验与授权取消仍按错误抛出；脚本终局按三态返回。
    func install() async throws -> HelperInstallOutcome {
        let confirmation = try SystemProxyService.makeHelperInstallConfirmation()
        defer {
            try? FileManager.default.removeItem(
                atPath: (confirmation.markerPath as NSString).deletingLastPathComponent)
        }

        // N5：授权脚本经 osascript 同步等待，核对任务必须并发运行。
        let verifier = Task {
            await self.verifyNewHelperAndWriteReceipt(confirmation)
        }
        do {
            try await ProxyHelperInstaller.installBundledHelper(
                authorizationPrompt: self.authorizationPrompt,
                confirmation: confirmation)
        } catch {
            verifier.cancel()
            _ = await verifier.value
            if let outcome = SystemProxyService.outcomeForFailedInstall(
                error: error,
                statusPath: confirmation.statusPath)
            {
                return outcome
            }
            throw error
        }
        // 评审 I5：脚本报成功也必须以核对结果为准——核对未过按状态文件判终局，
        // 状态不可读或与成功矛盾则抛错；不得仅凭版本文件在位判「已确认」
        // （同版本重装被回滚时旧 Helper 同样满足版本判据）。
        let verified = await verifier.value
        guard verified else {
            return try SystemProxyService.outcomeForUnverifiedInstall(
                statusPath: confirmation.statusPath)
        }
        return .confirmed
    }

    /// 等标记→应答核对→写回执。标记等待**不计时**：安装脚本经 osascript 同步等待，
    /// 授权弹窗期间脚本一行不执行、标记不可能出现，用户停留多久都不应导致放弃
    /// （否则慢授权必然误回滚）；仅响应取消，由脚本退出后取消收尾。核对预算
    /// **自标记出现起算**——标记出现即提交点已过，脚本至多再等 10 秒回执。
    func verifyNewHelperAndWriteReceipt(_ confirmation: HelperInstallConfirmation) async -> Bool {
        while !FileManager.default.fileExists(atPath: confirmation.markerPath) {
            if Task.isCancelled { return false }
            do {
                try await Task.sleep(nanoseconds: 200_000_000)
            } catch {
                return false
            }
        }
        let deadline = self.now() + .seconds(Self.postMarkerBudgetSeconds)
        guard await self.probe() else { return false }
        if Task.isCancelled { return false }
        if self.now() >= deadline { return false }
        guard let receipt = confirmation.nonce.data(using: .utf8) else { return false }
        do {
            try receipt.write(to: URL(fileURLWithPath: confirmation.receiptPath), options: .atomic)
        } catch {
            return false
        }
        // 评审 I4：0600 补充权限失败不改变核对结果，记 warn 级日志
        // （回执位于 0700 应用私有目录，权限失败不扩大暴露面）。
        do {
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: confirmation.receiptPath)
        } catch {
            Self.log.warning(
                "Helper install receipt permission update failed: \(error.localizedDescription)")
        }
        return true
    }
}
