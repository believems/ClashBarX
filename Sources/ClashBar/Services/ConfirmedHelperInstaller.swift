import Foundation
import os
import ProxyHelperShared

/// 件N：带提交确认的 Helper 安装执行器——系统代理开关与孤儿清理两条授权安装路径
/// 共用同一事务终局：并发核对（等标记→应答→写回执）、失败分类、三态返回。
struct ConfirmedHelperInstaller: Sendable {
    /// 应答探针：对提交点之后的新 Helper 做一次真实通信（XPC ping）。false＝不应答。
    let probe: @Sendable () async -> Bool
    /// osascript 授权弹窗说明（系统弹窗不渲染该文案，走调用方日志先行说明的既有约定）。
    let authorizationPrompt: String?

    /// 核对任务总预算＝脚本回执等待 10 秒（D25）＋核对余量（评审 C2）。
    private static let verificationBudgetSeconds = 15

    private static let log = Logger(subsystem: "com.clashbar", category: "helper-install")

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

    /// 评审 C2：等标记→应答核对→写回执，总预算 15 秒；超时返回 false 且不再写回执。
    /// 标记等待不做独立超时——由脚本退出后取消本任务收尾，总预算兜住极端挂起。
    private func verifyNewHelperAndWriteReceipt(_ confirmation: HelperInstallConfirmation) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(Self.verificationBudgetSeconds)
        while !FileManager.default.fileExists(atPath: confirmation.markerPath) {
            if Task.isCancelled { return false }
            if ContinuousClock.now >= deadline { return false }
            do {
                try await Task.sleep(nanoseconds: 200_000_000)
            } catch {
                return false
            }
        }
        guard await self.probe() else { return false }
        if Task.isCancelled { return false }
        if ContinuousClock.now >= deadline { return false }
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
