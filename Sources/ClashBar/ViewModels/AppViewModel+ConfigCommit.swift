import Foundation
import ProxyHelperShared

/// v1.5 T01（CORE_UPGRADE_SPEC 0.7.4）：统一提交点的可判定结果——提交与生效
/// 核对（读回、指纹、有条件的 /rules）均通过为 applied；请求超时／丢响应等
/// 结果不明为 unverified，指纹与运行记录均不确认。
enum ConfigSubmitOutcome: Equatable, Sendable {
    case applied
    case unverified(reason: String)
}

/// v1.5 T01（0.7.1）：本地配置提交的身份快照——本地目标、配置稳定身份与修订、
/// 进程代次、API 客户端（实例标识＋凭据）、操作序号。每次异步写入前与返回后
/// 核对；不一致即过期请求，不得提交或改状态。相同地址、同名配置、同名节点
/// 均不构成同一身份。
struct ConfigCommitIdentity {
    let isRemoteTarget: Bool
    let selectedConfigPath: String?
    let selectedConfigSignature: ConfigFileSignature?
    let processStatus: CoreLifecycleStatus
    let clientObjectID: ObjectIdentifier
    let clientController: String
    let clientSecret: String?
    let operationSequence: Int

    /// 路径归一（标准化＋符号链接解析）：身份比较用绝对归一形态。
    static func canonicalPath(_ path: String?) -> String? {
        path.map { URL(fileURLWithPath: $0).standardizedFileURL.resolvingSymlinksInPath().path }
    }
}

@MainActor
extension AppViewModel {
    // MARK: - Identity capture & staleness

    /// 捕获 0.7.1 身份。operationSequence 取当前递增后的操作序号。
    func captureConfigCommitIdentity(
        client: MihomoAPIService,
        sourceConfigPath: String?) -> ConfigCommitIdentity
    {
        let sourceURL = sourceConfigPath.map { URL(fileURLWithPath: $0) }
        return ConfigCommitIdentity(
            isRemoteTarget: self.isRemoteTarget,
            selectedConfigPath: ConfigCommitIdentity.canonicalPath(sourceConfigPath),
            selectedConfigSignature: sourceURL.map { ConfigFileSignature(url: $0) },
            processStatus: self.processManager.status,
            clientObjectID: ObjectIdentifier(client),
            clientController: client.controller,
            clientSecret: client.secret,
            operationSequence: self.configSubmitSequence)
    }

    /// 身份是否已过期：切机、换配置、配置修订变化、进程代次变化、
    /// API 客户端重建（即便凭据相同）、控制器凭据变化或有更新的提交开始。
    func isConfigCommitStale(_ identity: ConfigCommitIdentity) -> Bool {
        if Task.isCancelled { return true }
        if identity.isRemoteTarget || self.isRemoteTarget { return true }
        if identity.processStatus != self.processManager.status { return true }
        if identity.operationSequence != self.configSubmitSequence { return true }
        if self.apiClient.map(ObjectIdentifier.init) != identity.clientObjectID { return true }
        if identity.clientController != self.controller || identity.clientSecret != self.controllerSecret {
            return true
        }
        if identity.selectedConfigPath != ConfigCommitIdentity.canonicalPath(self.configService.selectedConfig?.path) {
            return true
        }
        if let sourcePath = identity.selectedConfigPath,
           let signature = identity.selectedConfigSignature,
           signature != ConfigFileSignature(url: URL(fileURLWithPath: sourcePath))
        {
            return true
        }
        return false
    }

    func throwIfConfigCommitStale(_ identity: ConfigCommitIdentity) throws {
        if self.isConfigCommitStale(identity) { throw CancellationError() }
    }

    // MARK: - Working directory consistency (0.7.3)

    /// 提交产物的工作目录必须与启动时一致：有同源运行记录时强制相等；
    /// 工作目录只从源配置与既有合并管道推算，不从生成文件的位置再推算。
    func assertWorkingDirectoryConsistency(_ launch: CoreLaunchConfig, sourceConfigPath: String?) throws {
        guard let sourceConfigPath,
              let confirmed = self.runningLaunch,
              ConfigCommitIdentity.canonicalPath(confirmed.sourcePath)
              == ConfigCommitIdentity.canonicalPath(sourceConfigPath),
              let recorded = confirmed.launch.workingDirectory
        else { return }
        let effective = launch.workingDirectory
            ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: sourceConfigPath)
        guard effective == recorded else {
            self.appendLog(
                level: "warning",
                message: self.tr("log.config.working_directory_mismatch", effective.path, recorded.path))
            throw CancellationError()
        }
    }

    // MARK: - Readback & fingerprint (0.7.4)

    /// 生效核对第一步：重载后控制器须能读回运行配置（GET /configs）。
    /// 内核重载瞬间可能短暂拒绝应答，带 3 次递增退避（300／600／1200 毫秒）重试。
    func readBackRunningConfigAfterReload(client: MihomoAPIService) async throws {
        var lastError: Error?
        let retryDelays: [UInt64] = [300, 600, 1200]
        for index in 0...retryDelays.count {
            do {
                let _: ConfigSnapshot = try await client.request(.getConfigs)
                return
            } catch {
                lastError = error
                if index < retryDelays.count {
                    try? await Task.sleep(for: .milliseconds(retryDelays[index]))
                }
            }
        }
        throw lastError ?? APIError.invalidResponse
    }

    /// 生效核对第二步（件H D1 两段式，与启动链同口径）：指纹与提交产物一致才确认。
    /// 先清空旧指纹（中途中断即未确认态），再写入新指纹完成确认；运行态记录
    /// 不属于当前进程（pid／引导标识／进程启动时间任一不符）时无指纹可确认，
    /// 静默跳过——与 CoreRuntimeStateStore.confirm 的整记录口径一致。
    func confirmRuntimeFingerprintForSubmittedLaunch(_ launch: CoreLaunchConfig, content: String?) {
        let store = CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
        guard case let .running(pid) = self.processManager.status,
              let record = store.load(),
              record.pid == pid,
              record.bootIdentifier == self.coreBootIdentifier,
              record.processStartTime == (CoreProcessIdentity.snapshot(pid: pid)?.startTime ?? 0)
        else { return }
        let fingerprint: String = if let content {
            CoreRuntimeState.fingerprint(of: content)
        } else {
            (try? CoreRuntimeState.fingerprint(ofContentsAt: launch.path)) ?? ""
        }
        try? store.invalidateConfigFingerprint(for: self.processManager.status)
        if var pending = store.load(), pending.pid == pid {
            pending.configFingerprint = fingerprint
            try? store.save(pending)
        }
    }

    /// 作废当前进程的运行指纹（生效核对失败或结果不明时）。
    func invalidateRuntimeFingerprintAfterSubmit() {
        try? CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
            .invalidateConfigFingerprint(for: self.processManager.status)
    }
}
