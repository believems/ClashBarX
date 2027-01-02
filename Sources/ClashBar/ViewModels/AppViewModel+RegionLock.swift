import Darwin
import Foundation

/// v1.5 件L L2.1（CORE_UPGRADE_SPEC 件L）：地区锁定策略的链尾接入（内核能力适配之后）。
/// 策略启用且有有效准入 → 受限产物；启用但无准入（首次启用／冷启动／记录过期）→
/// 受保护路径显式拒绝；未启用 → 原样返回。合成失败即上抛（阻断，不加载无限制配置）。
/// 派生一律值复制，上游标志与 -d 工作目录原样跟随；映射说明随 CoreLaunchConfig 带出。
@MainActor
extension AppViewModel {
    func applyRegionLockPolicyIfNeeded(
        _ launch: CoreLaunchConfig, sourceConfigPath: String) throws -> CoreLaunchConfig
    {
        guard !self.isRemoteTarget, let configID = self.manualSelectionConfigID else { return launch }
        // 策略读取走长生命周期实例（AppViewModel init 装配；诊断出口同点接线），
        // 链尾不再每次新建 store 读盘。
        let store = self.regionLockPolicyStore
        guard let policy = store.policy(configID: configID), policy.enabled, !policy.group.isEmpty else {
            // v1.5 件L L2.3d：解锁清理——产物不再受限即失效取证会话（下一轮锁定重新
            // 分配端口与凭据；产物不再含监听器，重载即关闭主核上的入口）。
            self.regionLockResetEvidenceSession()
            return launch
        }

        guard let content = try? String(contentsOfFile: launch.path, encoding: .utf8) else {
            throw RegionLockApplicationError.productUnreadable(launch.path)
        }
        let workingDirectory = launch.workingDirectory
            ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: sourceConfigPath)
        let providers = RegionProviderContentLoader.load(
            yaml: content, workingDirectory: workingDirectory, language: self.uiLanguage)
        let catalog = RegionCandidateResolver.resolve(
            configID: configID, yaml: content, providers: providers, language: self.uiLanguage)

        // 账本读取走长生命周期实例（作用域＝配置稳定 ID＋锁定组）；加载损伤经 store 的
        // onDiagnostic 出口告警（init 装配，含每进程一次守卫），链尾不再重复落日志。
        let admission = switch self.regionAdmissionStore.admissionView(
            configID: configID,
            group: policy.group,
            expectedCountry: policy.country,
            policyFingerprint: policy.judgmentFingerprint)
        {
        case let .loaded(view):
            RegionAdmissionInput(
                qualifiedIdentities: view.qualifiedIdentities, hasEvidence: view.hasEvidence)
        case .noRecords, .damaged:
            RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: false)
        }

        let manualSelections = self.manualSelectionStore.records(configID: configID)
            .filter { $0.value.origin == .user }
            .mapValues { $0.target }

        // v1.5 件L L2.3d：取证回环入口入参——端口从独立窗口分配（避让本产物生产端口
        // 与当前控制器端口，先探测可绑定），凭据会话内随机生成后稳定复用（产物逐字
        // 稳定优先：每次重合成换随机凭据会令「只有有效产物变化才重载」失真）。密码
        // 随产物 YAML 提交内核（users 认证需要）并经 writeRegionLockedProduct 收紧文件
        // 权限；不进 note 持久化编码、日志与账本。
        let verificationListener = self.regionLockEnsureVerificationListenerInput(yaml: content)
        let result = try RegionRestrictedConfigBuilder.build(
            yaml: content,
            policy: policy,
            admission: admission,
            catalog: catalog,
            manualSelections: manualSelections,
            verificationListenerPort: verificationListener?.port,
            verificationListenerCredential: verificationListener?.credential)

        let target = try self.writeRegionLockedProduct(result.yaml, forOriginal: launch.path)
        var derived = launch
        derived.path = target.path
        derived.isRegionLocked = true
        derived.regionLockMapping = result.note
        return derived
    }

    /// 受限产物落 state/runtime/（与既有运行时产物同目录，文件名以 runtime-regionlock- 区分）。
    /// v1.5 件L L2.3d 评审 I1：受限产物 YAML 因内核 users 认证需要必然包含取证监听凭据
    /// （只绑 127.0.0.1、凭据会话级随机）——文件按 0600 收紧（临时文件＋rename，原子且
    /// 无 0644 中间态窗口，参照 ProcessStorage 的私有写先例），运行产物目录一并 0700
    /// （内核以当前用户运行，读取不受影响）。
    func writeRegionLockedProduct(_ yaml: String, forOriginal path: String) throws -> URL {
        let stateDirectory = self.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(stateDirectory)
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        let name = "runtime-regionlock-\(URL(fileURLWithPath: path).lastPathComponent)"
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            directory.appendingPathComponent(name, isDirectory: false))
        let temporary = directory.appendingPathComponent(".clashbar-regionlock-\(UUID())")
        defer { try? manager.removeItem(at: temporary) }
        guard manager.createFile(
            atPath: temporary.path,
            contents: Data(yaml.utf8),
            attributes: [.posixPermissions: 0o600])
        else { throw CocoaError(.fileWriteUnknown) }
        if Darwin.rename(temporary.path, target.path) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        return target
    }
}

enum RegionLockApplicationError: LocalizedError {
    case productUnreadable(String)

    var errorDescription: String? {
        switch self {
        case let .productUnreadable(path):
            "Failed to read the launch config product for region-lock rewrite: \(path)"
        }
    }
}
