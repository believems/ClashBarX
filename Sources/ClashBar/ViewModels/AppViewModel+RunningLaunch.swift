import Foundation

/// v1.5 T01（CORE_UPGRADE_SPEC 0.2/0.7.4）：当前运行所用启动配置的确认记录。
/// 统一提交点提交成功且生效核对通过后写入；进程规则保存与导入恢复的回退
/// 用它作为「已确认的旧运行产物」，不把原订阅 YAML 当成旧产物。
/// content 为提交时的产物内容（生成物按内容提交；按路径提交的记录为 nil），
/// 回退重推按记录内容提交，不依赖产物文件仍保持原样。
struct RunningLaunchConfig {
    let launch: CoreLaunchConfig
    let sourcePath: String
    let content: String?
    /// v1.5 件L L2.3b 评审 I4：登记时账本中 user 记录的修订号快照（键＝账本原组名键）
    /// ——「本次运行输入所消费的账本代次」。回放时账本修订晚于快照（或快照无该组而
    /// 账本有）即判「输入早于账本」，时钟无关。
    let manualSelectionRevisions: [String: Int]

    init(
        launch: CoreLaunchConfig,
        sourcePath: String,
        content: String?,
        manualSelectionRevisions: [String: Int] = [:])
    {
        self.launch = launch
        self.sourcePath = sourcePath
        self.content = content
        self.manualSelectionRevisions = manualSelectionRevisions
    }
}

/// AppViewModel 上的存储载体：Swift 扩展不能加存储属性，由本体持有引用，
/// 读写辅助集中在本文件。
@MainActor
final class RunningLaunchStore {
    var confirmed: RunningLaunchConfig?
}

@MainActor
extension AppViewModel {
    /// 最近一次确认通过的运行启动配置（可能属于旧源配置，用前先核归属）。
    var runningLaunch: RunningLaunchConfig? {
        self.runningLaunchRecord.confirmed
    }

    /// 当前源配置对应的已确认运行产物；记录缺失或归属不符（已换配置）时为 nil，
    /// 调用方须保持保守回退，不得把未经确认的内容当作旧产物。
    var confirmedRunningLaunchForCurrentSource: RunningLaunchConfig? {
        guard let confirmed = self.runningLaunch,
              let selectedPath = self.configService.selectedConfig?.path,
              ConfigCommitIdentity.canonicalPath(confirmed.sourcePath)
              == ConfigCommitIdentity.canonicalPath(selectedPath)
        else { return nil }
        return confirmed
    }

    /// 统一提交点确认成功后记录（由 submitCoreLaunchConfig 调用）；启动链
    /// （startCore 就绪后、launchCore /rules 核验后）在启动成功处同样登记，
    /// 内容与真正提交给内核的启动配置一致。v1.5 件L L2.3b 评审 I4：登记时快照
    /// 账本 user 记录的修订号（本次运行输入消费的账本代次，回放判「输入早于账本」用）。
    func recordRunningLaunch(launch: CoreLaunchConfig, sourcePath: String?, content: String?) {
        guard let sourcePath else { return }
        var resolved = launch
        if resolved.workingDirectory == nil {
            resolved.workingDirectory = MihomoProcessManager.resolveWorkingDirectoryURL(configPath: sourcePath)
        }
        var revisions: [String: Int] = [:]
        if let configID = self.manualSelectionConfigID {
            for (group, record) in self.manualSelectionStore.records(configID: configID)
                where record.origin == .user
            {
                revisions[group] = record.revision
            }
        }
        self.runningLaunchRecord.confirmed = RunningLaunchConfig(
            launch: resolved,
            sourcePath: sourcePath,
            content: content,
            manualSelectionRevisions: revisions)
    }

    /// 停核或启动失败收尾时作废运行记录。注意 stopCore（用户主动停核）不清
    /// 本记录、也不清 CoreRuntimeStateStore——与「清运行态缓存必清登记」的
    /// 成对口径一致（stopCore 本就不清运行态缓存；停核后无运行产物语义消费方，
    /// 下次启动覆盖）。评审 M5 口径说明。v1.5 件L L2.3b 评审 M2：作废时清零
    /// 回放痕迹状态（「未恢复」标记与连续失败计数不跨运行产物残留）。
    func clearRunningLaunch() {
        self.runningLaunchRecord.confirmed = nil
        self.resetRegionLockReplayStateForInactiveMapping()
    }

    /// T01（0.2 恢复行）：经统一提交点重推最近一次确认的运行产物（按记录内容提交）。
    /// 导入／订阅恢复路径使用——候选提交失败时 live 记录尚未被覆盖。返回 false 表示
    /// 无可用的确认记录（尚未接入或归属不符），调用方保持既有保守行为并记录原因；
    /// 重推结果不明（超时等）抛错交由上层按失败恢复处理。
    @discardableResult
    func submitConfirmedRunningLaunch() async throws -> Bool {
        try await self.submitRunningLaunchRecord(self.confirmedRunningLaunchForCurrentSource)
    }

    /// I-2：重推指定的已确认运行记录（经统一提交点、按记录内容提交）。
    /// 进程保存回退传入事务前冻结的旧记录，不依赖可能已被本次提交覆盖的
    /// runningLaunch；记录为 nil 时返回 false，由调用方保持保守回退。
    @discardableResult
    func submitRunningLaunchRecord(_ confirmed: RunningLaunchConfig?) async throws -> Bool {
        guard let confirmed else { return false }
        switch try await self.submitCoreLaunchConfig(
            confirmed.launch,
            client: self.clientOrThrow(),
            sourceConfigPath: confirmed.sourcePath,
            content: confirmed.content)
        {
        case .applied:
            return true
        case let .unverified(reason):
            throw ConfigReloadFailure(reason: reason)
        }
    }
}
