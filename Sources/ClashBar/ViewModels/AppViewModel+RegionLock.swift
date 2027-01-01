import Foundation

/// v1.5 件L L2.1（CORE_UPGRADE_SPEC 件L）：地区锁定策略的链尾接入（内核能力适配之后）。
/// 策略启用且有有效准入 → 受限产物；启用但无准入（首次启用／冷启动／记录过期）→
/// 受保护路径显式拒绝；未启用 → 原样返回。合成失败即上抛（阻断，不加载无限制配置）。
/// 派生一律值复制，上游标志与 -d 工作目录原样跟随；映射说明随 CoreLaunchConfig 带出。
@MainActor
extension AppViewModel {
    /// M3：账本损伤告警每进程只落一次（跨实例／跨重启收敛，不刷屏）。
    private static var didLogAdmissionDamage = false

    func applyRegionLockPolicyIfNeeded(
        _ launch: CoreLaunchConfig, sourceConfigPath: String) throws -> CoreLaunchConfig
    {
        guard !self.isRemoteTarget, let configID = self.manualSelectionConfigID else { return launch }
        let store = RegionLockPolicyStore(stateDirectory: self.workingDirectoryManager.stateDirectoryURL)
        store.onDiagnostic = { [weak self] reason in
            guard let self else { return }
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.policy_state_unreadable", reason))
        }
        guard let policy = store.policy(configID: configID), policy.enabled, !policy.group.isEmpty else {
            return launch
        }

        guard let content = try? String(contentsOfFile: launch.path, encoding: .utf8) else {
            throw RegionLockApplicationError.productUnreadable(launch.path)
        }
        let workingDirectory = launch.workingDirectory
            ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: sourceConfigPath)
        let providers = RegionProviderContentLoader.load(yaml: content, workingDirectory: workingDirectory)
        let catalog = RegionCandidateResolver.resolve(
            configID: configID, yaml: content, providers: providers)

        let admission: RegionAdmissionInput
        switch RegionAdmissionLedger.load(
            stateDirectory: self.workingDirectoryManager.stateDirectoryURL,
            configID: configID,
            expectedCountry: policy.country,
            policyFingerprint: policy.judgmentFingerprint)
        {
        case let .loaded(view):
            admission = RegionAdmissionInput(
                qualifiedIdentities: view.qualifiedIdentities, hasEvidence: view.hasEvidence)
        case .noRecords:
            admission = RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: false)
        case let .damaged(reason):
            if !Self.didLogAdmissionDamage {
                Self.didLogAdmissionDamage = true
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.admission_state_unreadable", reason))
            }
            admission = RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: false)
        }

        let manualSelections = self.manualSelectionStore.records(configID: configID)
            .filter { $0.value.origin == .user }
            .mapValues { $0.target }

        let result = try RegionRestrictedConfigBuilder.build(
            yaml: content,
            policy: policy,
            admission: admission,
            catalog: catalog,
            manualSelections: manualSelections)

        let target = try self.writeRegionLockedProduct(result.yaml, forOriginal: launch.path)
        var derived = launch
        derived.path = target.path
        derived.isRegionLocked = true
        derived.regionLockMapping = result.note
        return derived
    }

    /// 受限产物落 state/runtime/（与既有运行时产物同目录，文件名以 runtime-regionlock- 区分）。
    private func writeRegionLockedProduct(_ yaml: String, forOriginal path: String) throws -> URL {
        let stateDirectory = self.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(stateDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = "runtime-regionlock-\(URL(fileURLWithPath: path).lastPathComponent)"
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            directory.appendingPathComponent(name, isDirectory: false))
        try Data(yaml.utf8).write(to: target, options: .atomic)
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
