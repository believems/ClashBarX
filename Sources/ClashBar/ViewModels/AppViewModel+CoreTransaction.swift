import AppKit
import Foundation
import ProxyHelperShared

// v1.5 件B（CORE_UPGRADE_SPEC r10）：本地内核安装与事务升级的编排层。
// B1 先分流（缺核首装／已停核／运行中／远程），B3 七步（操作权与基线 → 版本比对 →
// 候选试跑 → 独立授权 → 进入切换 → 只交换一次 → 验收后提交），B4 分阶段失败与退出。
// 状态机与阶段判定在 Services（CoreUpgradeService／CoreTransactionRecord）可单测。

@MainActor
extension AppViewModel {
    // MARK: - Derived state

    var requestedCoreChannel: CoreReleaseChannel {
        CoreReleaseChannel(rawValue: self.requestedCoreChannelRaw) ?? .stable
    }

    /// 生效通道：只在事务提交成功后写入；失败、取消、回滚不改。
    var effectiveCoreChannel: CoreReleaseChannel {
        CoreReleaseChannel(rawValue: self.effectiveCoreChannelRaw) ?? .stable
    }

    var upgradeFileService: CoreUpgradeService {
        CoreUpgradeService()
    }

    var coreTransactionRecordStore: CoreTransactionRecordStore {
        CoreTransactionRecordStore(stateDirectory: self.workingDirectoryManager.stateDirectoryURL)
    }

    var hasActiveCoreTransaction: Bool {
        self.coreTransactionTask != nil && !self.coreTransactionTask!.isCancelled
            || self.coreTransactionWriteLockHeld
    }

    // MARK: - Managed core availability（件C）

    /// 识别托管内核可用性：不依赖默认 false 的 isMihomoCoreAvailable，也不只判文件存在
    /// （符号链接／不可执行等异常给诊断，不当缺失覆盖）。摘要计算放后台线程。
    func refreshManagedCoreAvailability() async {
        guard !self.isRemoteTarget, !self.showsDashboard else { return }
        self.managedCoreAvailability = .checking
        let managedURL = self.workingDirectoryManager.managedMihomoBinaryURL
        let facts = await Self.fileFactsDetached(at: managedURL)

        guard facts.exists else {
            self.managedCoreAvailability = .missing
            return
        }
        if facts.isSymbolicLink {
            self.managedCoreAvailability = .irregular(reasonKey: "symbolic_link")
            return
        }
        guard facts.isRegularFile else {
            self.managedCoreAvailability = .irregular(reasonKey: "not_regular_file")
            return
        }
        if !FileManager.default.isExecutableFile(atPath: managedURL.path) {
            self.managedCoreAvailability = .irregular(reasonKey: "not_executable")
            return
        }
        self.managedCoreAvailability = self.isRuntimeRunning ? .running : .installedNotRunning
    }

    static func fileFactsDetached(at url: URL) async -> ManagedCoreFileFacts {
        let service = CoreUpgradeService()
        return await Task.detached(priority: .utility) {
            service.fileFacts(at: url)
        }.value
    }

    /// v1.5 件C：内核目录变化（手工放入／替换文件）后刷新识别结果。轻量 vnode 监视
    /// ＋去抖：只做识别刷新，不触发任何自动安装或启动（T10 钩子自此接入）。
    func startCoreDirectoryMonitoring() {
        guard self.coreDirectoryWatchSource == nil else { return }
        let coreDirectory = self.workingDirectoryManager.coreDirectoryURL
        try? FileManager.default.createDirectory(at: coreDirectory, withIntermediateDirectories: true)
        let descriptor = open(coreDirectory.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.scheduleManagedCoreAvailabilityRefresh()
            }
        }
        source.setCancelHandler {
            close(descriptor)
        }
        source.resume()
        self.coreDirectoryWatchSource = source
    }

    private func scheduleManagedCoreAvailabilityRefresh() {
        self.managedCoreAvailabilityRefreshTask?.cancel()
        self.managedCoreAvailabilityRefreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            await self?.refreshManagedCoreAvailability()
        }
    }

    // MARK: - Entry points

    /// 用户显式触发（页脚／系统页／通道切换）。本地目标走事务，远程目标由 upgradeCore
    /// 保留原 POST /upgrade 路径，不在此分流。
    func upgradeLocalCore(trigger: CoreUpgradeTrigger) async {
        guard !self.isCoreUpgradeInFlight, self.coreTransactionTask == nil else { return }
        self.coreTransactionTask = Task { [weak self] in
            await self?.runLocalCoreTransaction(trigger: trigger)
        }
        await self.coreTransactionTask?.value
    }

    /// 首次缺核引导的一键安装（D3）：入口与升级共用事务编排（首装模式）。
    func installMissingCoreFromOfficialRelease() async {
        await self.upgradeLocalCore(trigger: .userInitiated)
    }

    /// 取消本地事务：可取消段（下载／试跑／授权前）取消并等待收尾；切换段忽略取消
    /// （事务自身到提交或回滚的安全点后返回）。
    func cancelLocalCoreTransaction() {
        guard let task = self.coreTransactionTask, !task.isCancelled,
              self.isLocalCoreTransactionCancelable else { return }
        task.cancel()
    }

    /// 事务是否处于可取消段：进入切换（写 switching 记录）后不可取消。
    var isLocalCoreTransactionCancelable: Bool {
        switch self.coreUpgradeState {
        case .checking, .downloading, .verifying:
            true
        default:
            false
        }
    }

    // MARK: - Channel（件C）

    /// 切换通道：只写请求值并触发件B 事务；失败、取消、回滚不改生效通道（不写新通道）。
    /// 事务失败后请求值回退到生效值，避免界面长期显示未生效的通道。
    func setCoreReleaseChannel(_ channel: CoreReleaseChannel) {
        guard channel != self.requestedCoreChannel else { return }
        self.requestedCoreChannelRaw = channel.rawValue
        Task { [weak self] in
            await self?.upgradeLocalCore(trigger: .userInitiated)
        }
    }

    /// 打开面板的节流检查：按通道与架构分别节流、合并在途查询、旧响应按代次丢弃；
    /// 后台检查失败静默（不占写锁、不提示）。
    func checkCoreReleaseUpdateInBackground() async {
        guard !self.isRemoteTarget, !self.showsDashboard, !self.isCoreUpgradeInFlight,
              self.coreTransactionTask == nil else { return }

        let key = CoreReleaseCheckKey(channel: self.requestedCoreChannel, architecture: .current)
        guard self.coreReleaseCheckThrottleState.admitCheck(key: key, now: Date()) else { return }
        let generation = self.coreReleaseCheckThrottleState.checkGeneration

        do {
            let candidate = try await self.coreInstallationService.latestCandidate(channel: key.channel)
            guard self.coreReleaseCheckThrottleState.isCurrent(generation: generation) else {
                return
            }
            let decision = CoreUpgradeService.decideUpgrade(
                candidate: candidate, runningVersion: self.runningVersionForVersionCheck, trigger: .backgroundCheck)
            if decision == .needsUpdate {
                self.noteAvailableCoreReleaseUpdate(candidate.version)
            }
        } catch {
            // 后台检查失败静默；用户主动检查（升级事务）可看原因。
        }
        self.coreReleaseCheckThrottleState.finishCheck(key: key)
    }

    private func noteAvailableCoreReleaseUpdate(_ version: String) {
        appendLog(level: "info", message: tr("log.core_upgrade.update_available", version))
    }

    private var runningVersionForVersionCheck: String? {
        if self.isRuntimeRunning {
            let version = self.version.trimmingCharacters(in: .whitespacesAndNewlines)
            return version.isEmpty ? nil : version
        }
        let persisted = self.lastVerifiedCoreVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        return persisted.isEmpty ? nil : persisted
    }

    // MARK: - Exit coordination（B4）

    /// 退出协调（quitApp 与 AppKit applicationShouldTerminate 共用）：可取消段取消并
    /// 等待收尾；切换后等事务到提交或回滚的安全点。不阻塞调用方语义（await 收尾）。
    func coordinatedShutdownForApplicationTermination() async {
        guard let task = self.coreTransactionTask else { return }
        if self.isLocalCoreTransactionCancelable {
            task.cancel()
        }
        await task.value
    }

    // MARK: - Transaction orchestration（B3）

    private enum LocalCoreTransactionMode: Equatable {
        case firstInstall
        case stoppedCoreUpdate
        case runningCoreUpdate
    }

    /// 已暂存并通过试跑／授权的候选（B3 步 2-4 的产物）。
    private struct StagedCoreCandidate {
        let candidate: CoreReleaseCandidate
        let stageDirectory: URL
        let stagedBinary: URL
        let stagedFacts: ManagedCoreFileFacts
        let launchProduct: CoreLaunchConfig?
    }

    /// B4 失败恢复上下文。
    private struct TransactionFailureContext {
        let mode: LocalCoreTransactionMode
        let phase: CoreTransactionPhase
        let swapSucceeded: Bool?
        let stagedDirectory: URL?
        let managedURL: URL
        let managedFactsBefore: ManagedCoreFileFacts
        let wasRunning: Bool
        let settingsOverlay: EditableSettingsSnapshot
    }

    private func runLocalCoreTransaction(trigger: CoreUpgradeTrigger) async {
        // B3 步 1：在首个 await 前占用件C 的本地事务（写锁）。
        self.coreTransactionWriteLockHeld = true
        defer {
            self.coreTransactionWriteLockHeld = false
            self.coreTransactionTask = nil
        }
        self.coreUpgradeFeedbackClearTask?.cancel()
        self.coreUpgradeFeedbackClearTask = nil

        let service = self.upgradeFileService
        let managedURL = self.workingDirectoryManager.managedMihomoBinaryURL

        // B1 分流。
        let facts = await Self.fileFactsDetached(at: managedURL)
        let mode: LocalCoreTransactionMode
        if !facts.exists {
            mode = .firstInstall
        } else if facts.isSymbolicLink || !facts.isRegularFile
            || !FileManager.default.isExecutableFile(atPath: managedURL.path)
        {
            let reasonKey = if facts.isSymbolicLink {
                "symbolic_link"
            } else if !facts.isRegularFile {
                "not_regular_file"
            } else {
                "not_executable"
            }
            self.managedCoreAvailability = .irregular(reasonKey: reasonKey)
            self.applyLocalTransactionTerminalState(
                .failed(message: tr("app.core_upgrade.error.irregular_file")))
            self.scheduleCoreUpgradeFeedbackAutoClear()
            return
        } else if self.isRuntimeRunning, case .running = self.processManager.status {
            mode = .runningCoreUpdate
        } else {
            mode = .stoppedCoreUpdate
        }
        let managedFactsBefore = facts

        // 基线留存（B3 步 1）：文件身份与内容指纹、原通道、实际版本、运行意愿。
        let wasRunning = mode == .runningCoreUpdate
        let previousVersion = self.runningVersionForVersionCheck ?? self.version.trimmed
        let settingsOverlay = self.currentEditableSettingsSnapshot()

        var phase = CoreTransactionPhase.staged
        var stagedDirectory: URL?
        var swapSucceeded: Bool?

        do {
            // B3 步 2-4：查询比版本 → 暂存下载 → 内容裁决 → 候选试跑 → 独立授权。
            guard let staged = try await self.resolveStagedCandidate(
                mode: mode,
                trigger: trigger,
                managedFactsBefore: managedFactsBefore,
                previousVersion: previousVersion)
            else { return }
            stagedDirectory = staged.stageDirectory
            phase = .validated

            // B3 步 5：进入切换前写入可恢复的事务记录（破坏性动作前写意图）。
            var record = try self.makeTransactionRecord(
                staged: staged, mode: mode, managedFactsBefore: managedFactsBefore, wasRunning: wasRunning)
            record.phase = .switching
            try self.coreTransactionRecordStore.save(record)
            phase = .switching

            if mode == .firstInstall {
                // D3：同卷目标不存在才落位；并发放入文件则中止并重新识别，绝不覆盖或交换。
                _ = try service.installExclusively(from: staged.stagedBinary, to: managedURL)
                record.phase = .committed
                record.outcome = .committed
                try self.coreTransactionRecordStore.save(record)
                try self.commitTransaction(mode: mode, record: record)
                await self.refreshManagedCoreAvailability()
                return
            }

            if mode == .stoppedCoreUpdate {
                // 已停核更新：交换后保持原停核状态（不启动、不宣称可运行）。
                try service.swapFiles(at: staged.stagedBinary, with: managedURL)
                swapSucceeded = true
                record.phase = .swapped
                try self.coreTransactionRecordStore.save(record)
                try self.verifySwappedFiles(
                    service: service, managedURL: managedURL, stagedBinary: staged.stagedBinary, record: record)
                record.phase = .committed
                record.outcome = .committed
                try self.coreTransactionRecordStore.save(record)
                try self.commitTransaction(mode: mode, record: record)
                await self.refreshManagedCoreAvailability()
                return
            }

            // B3 步 5（运行中）：收束轮询与连接、停核一次（复用 Lifecycle 单次段）。
            self.coreUpgradeState = .installing
            self.coreActionState = .restarting
            defer { self.coreActionState = .idle }
            await self.teardownManagedCoreOnce(reason: "core upgrade")
            try Task.checkCancellation()

            // B3 步 6：只交换一次；交换后旧文件在暂存侧，核对两边身份再起新核。
            try service.swapFiles(at: staged.stagedBinary, with: managedURL)
            swapSucceeded = true
            record.phase = .swapped
            try self.coreTransactionRecordStore.save(record)
            phase = .swapped
            try self.verifySwappedFiles(
                service: service, managedURL: managedURL, stagedBinary: staged.stagedBinary, record: record)

            // 用新核与冻结产物启动（单次启动段），就绪握手精确比对候选版本。
            guard let launchProduct = staged.launchProduct else {
                throw CoreTransactionOrchestrationError.noConfigToValidate
            }
            try await self.launchVerifiedProductForTransaction(
                launch: launchProduct, expectedVersion: staged.candidate.version)
            record.phase = .verifying
            try self.coreTransactionRecordStore.save(record)
            phase = .verifying

            // B3 步 7：验收后提交（B6 设置恢复由 completeCoreBootstrap 承接）。
            await self.completeCoreBootstrap(
                configPath: launchProduct.path,
                settingsOverlay: settingsOverlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "core-upgrade-overlay",
                    providerTrigger: .restart,
                    refreshProxyGroupsAfterBootstrap: true,
                    refreshSystemProxyBeforeOverlay: false,
                    refreshSystemProxyAfterBootstrap: true,
                    autoTestGroupLatencies: false))
            record.phase = .committed
            record.outcome = .committed
            try self.coreTransactionRecordStore.save(record)
            phase = .committed
            try self.commitTransaction(mode: mode, record: record)
            await self.refreshManagedCoreAvailability()
        } catch {
            let context = TransactionFailureContext(
                mode: mode,
                phase: phase,
                swapSucceeded: swapSucceeded,
                stagedDirectory: stagedDirectory,
                managedURL: managedURL,
                managedFactsBefore: managedFactsBefore,
                wasRunning: wasRunning,
                settingsOverlay: settingsOverlay)
            await self.recoverFromTransactionFailure(service: service, context: context, error: error)
        }
    }

    /// B3 步 2-4：查询后先比版本（后台检查按版本、显式触发不拦同版本异来源），
    /// 需要更换时在私有暂存目录下载，暂存后按内容摘要裁决同版本不同来源；
    /// 试跑候选（无配置时跳过）；仅确需恢复 TUN 特权时独立授权。
    /// 已是最新时清理暂存并返回 nil。
    private func resolveStagedCandidate(
        mode: LocalCoreTransactionMode,
        trigger: CoreUpgradeTrigger,
        managedFactsBefore: ManagedCoreFileFacts,
        previousVersion: String?) async throws -> StagedCoreCandidate?
    {
        let service = self.upgradeFileService
        self.coreUpgradeState = .checking
        let candidate = try await self.coreInstallationService.latestCandidate(
            channel: self.requestedCoreChannel)
        let decision = CoreUpgradeService.decideUpgrade(
            candidate: candidate, runningVersion: previousVersion, trigger: trigger)
        if decision == .alreadyCurrent {
            self.applyLocalTransactionTerminalState(.alreadyLatest(version: candidate.version))
            self.scheduleCoreUpgradeFeedbackAutoClear()
            return nil
        }

        let stageDirectory = try service.makePrivateStageDirectory(
            beside: self.workingDirectoryManager.coreDirectoryURL)
        let stagedBinary = try await self.stageCandidate(candidate, in: stageDirectory)
        try Task.checkCancellation()

        let stagedFacts = await Self.fileFactsDetached(at: stagedBinary)
        // 同版本不同来源不被版本串拦截：暂存后按内容摘要裁决（B3 步 2）。
        if decision == .incomparable {
            let postDecision = CoreUpgradeService.decideAfterStaging(
                stagedBinarySHA256: stagedFacts.contentSHA256,
                currentManagedBinarySHA256: managedFactsBefore.contentSHA256)
            if postDecision == .alreadyCurrent {
                service.removeStageDirectory(stageDirectory)
                self.applyLocalTransactionTerminalState(.alreadyLatest(version: candidate.version))
                self.scheduleCoreUpgradeFeedbackAutoClear()
                return nil
            }
        }

        // B3 步 3：试跑候选而非当前核（隔离产物位置、冻结输入、候选二进制 -t）。
        // 首装／停核无选中配置时只显示待验证，不宣称可运行（跳过试跑继续安装）。
        self.coreUpgradeState = .verifying(version: candidate.version)
        let launchProduct: CoreLaunchConfig?
        if let configPath = await self.resolveSelectedConfigPath() {
            launchProduct = try await self.validateCandidateProduct(
                candidate: candidate,
                configPath: configPath,
                stagedBinary: stagedBinary,
                stagedFacts: stagedFacts)
        } else {
            guard mode != .runningCoreUpdate else {
                service.removeStageDirectory(stageDirectory)
                throw CoreTransactionOrchestrationError.noConfigToValidate
            }
            launchProduct = nil
        }
        try Task.checkCancellation()

        // B3 步 4：授权独立于升级确认（仅确需恢复 TUN 特权时；取消即清理暂存）。
        _ = try await self.authorizeTunPrivilegeForCandidateIfNeeded(
            candidate: candidate, stagedBinary: stagedBinary, stagedFacts: stagedFacts)
        try Task.checkCancellation()

        return StagedCoreCandidate(
            candidate: candidate,
            stageDirectory: stageDirectory,
            stagedBinary: stagedBinary,
            stagedFacts: stagedFacts,
            launchProduct: launchProduct)
    }

    private func makeTransactionRecord(
        staged: StagedCoreCandidate,
        mode: LocalCoreTransactionMode,
        managedFactsBefore: ManagedCoreFileFacts,
        wasRunning: Bool) throws -> CoreTransactionRecord
    {
        guard let newFileDigest = staged.stagedFacts.digest else {
            throw CoreTransactionOrchestrationError.swappedIdentityMismatch
        }
        return CoreTransactionRecord(
            transactionID: UUID().uuidString,
            startedAt: Date(),
            channel: self.requestedCoreChannel,
            version: staged.candidate.version,
            wasRunning: wasRunning,
            isFirstInstall: mode == .firstInstall,
            oldFile: managedFactsBefore.digest,
            newFile: newFileDigest,
            stagedPath: staged.stageDirectory.path,
            managedPath: self.workingDirectoryManager.managedMihomoBinaryURL.path,
            phase: .staged,
            outcome: nil)
    }

    // MARK: - Transaction steps

    private func stageCandidate(
        _ candidate: CoreReleaseCandidate, in stageDirectory: URL) async throws -> URL
    {
        self.coreUpgradeState = .downloading(version: candidate.version, progress: nil)
        let progressHandler: @Sendable (CoreDownloadProgress) -> Void = { [weak self] progress in
            Task { @MainActor in
                guard let self, case let .downloading(version, _) = self.coreUpgradeState else { return }
                self.coreUpgradeState = .downloading(version: version, progress: progress.fraction)
            }
        }
        return try await self.coreInstallationService.stage(
            candidate, in: stageDirectory, progress: progressHandler)
    }

    /// B3 步 3：候选试跑——隔离产物位置合成（第一次不降级）、指定候选二进制 -t；
    /// 明确命中 smart 才按候选指纹记录「不支持」并降级重试一次；候选配置确有 smart
    /// 且原样通过才记「支持」。能力记录写入失败显式中止（未能保证重启一致时不提交）。
    private func validateCandidateProduct(
        candidate: CoreReleaseCandidate,
        configPath: String,
        stagedBinary: URL,
        stagedFacts: ManagedCoreFileFacts) async throws -> CoreLaunchConfig
    {
        // 第一次：不适配试跑（跳过能力降级；试跑不覆盖正在使用的文件）。
        let product = try self.prepareCoreLaunchConfig(
            configPath: configPath, capabilityContext: .bypass)
        if let details = await self.candidateValidationFailureDetails(
            configPath: product.path, workingDirectory: product.workingDirectory, binaryPath: stagedBinary.path)
        {
            guard CoreCapabilityAttribution.isSmartUnsupportedFailure(details) else {
                throw MihomoConfigValidationError.failed(exitCode: 1, details: details)
            }
            // 只有明确的类型错误才记「不支持」（排除 smart-* 前缀误命中已在归因判据收口）。
            guard self.noteSmartGroupsUnsupported(binaryURL: stagedBinary, version: candidate.version) else {
                throw CoreTransactionOrchestrationError.capabilityRecordWriteFailed
            }
            // 按候选记录降级重试一次；降级产物核对成员语义，不能保真即拒绝。
            let retryProduct = try self.prepareCoreLaunchConfig(
                configPath: configPath, capabilityContext: .candidate(stagedBinary))
            let retryDetails = await self.candidateValidationFailureDetails(
                configPath: retryProduct.path,
                workingDirectory: retryProduct.workingDirectory,
                binaryPath: stagedBinary.path)
            if let retryDetails {
                throw MihomoConfigValidationError.failed(exitCode: 1, details: retryDetails)
            }
            return retryProduct
        }

        // 候选配置确有 smart 且原样通过才记「支持」。
        if let raw = try? String(contentsOfFile: product.path, encoding: .utf8) {
            if case .notNeeded = SmartGroupAdapter.adapt(raw) {
                // 无 smart 组：不推断能力。
            } else {
                guard self.coreCapabilityStore.recordSmartGroupsSupported(
                    binaryURL: stagedBinary, version: candidate.version)
                else {
                    throw CoreTransactionOrchestrationError.capabilityRecordWriteFailed
                }
            }
        }
        return product
    }

    private func candidateValidationFailureDetails(
        configPath: String, workingDirectory: URL?, binaryPath: String) async -> String?
    {
        do {
            try await self.processManager.validateConfigAsync(
                configPath: configPath, workingDirectory: workingDirectory, binaryPath: binaryPath)
            return nil
        } catch {
            let details = self.coreErrorMessage(error).trimmingCharacters(in: .whitespacesAndNewlines)
            return details.isEmpty ? tr("ui.common.unknown") : details
        }
    }

    /// B3 步 4：授权独立于升级确认。仅确需恢复 TUN 特权时，在系统授权前由应用说明
    /// 本次授权对象与取消后果（借用 confirmHelperPreInstall 的交互样式）；取消即
    /// 清理暂存，旧核、旧通道与设置不变。授权动作自身校验同一文件身份与预期摘要。
    private func authorizeTunPrivilegeForCandidateIfNeeded(
        candidate: CoreReleaseCandidate, stagedBinary: URL, stagedFacts: ManagedCoreFileFacts) async throws -> Bool
    {
        guard self.pendingCoreFeatureRecoveryState?.tunEnabled == true
            || self.currentEditableSettingsSnapshot().tunEnabled
        else { return false }

        let informative = tr(
            "app.core_upgrade.tun_privilege.notice",
            candidate.version,
            self.workingDirectoryManager.managedMihomoBinaryURL.lastPathComponent)
        guard self.presentPrivilegeAuthorizationNotice(
            message: tr("app.core_upgrade.tun_privilege.title"),
            informative: informative,
            confirmTitle: tr("app.core_upgrade.tun_privilege.confirm"))
        else {
            throw CancellationError()
        }

        // 授权动作自身校验同一文件身份与预期摘要（不能仅依赖调用前后的路径检查）。
        let digestBefore = stagedFacts.contentSHA256
        try await self.tunPermissionService.grantPermissions(binaryPath: stagedBinary.path)
        let factsAfter = await Self.fileFactsDetached(at: stagedBinary)
        guard factsAfter.contentSHA256 == digestBefore, factsAfter.exists, factsAfter.isRegularFile,
              !factsAfter.isSymbolicLink
        else {
            throw CoreTransactionOrchestrationError.candidateIdentityChangedDuringAuthorization
        }
        return true
    }

    /// 交换后核对两边身份：托管位置应是候选摘要，暂存侧应是旧核摘要。
    private func verifySwappedFiles(
        service: CoreUpgradeService, managedURL: URL, stagedBinary: URL, record: CoreTransactionRecord) throws
    {
        let managedAfter = service.fileFacts(at: managedURL)
        let stagedAfter = service.fileFacts(at: stagedBinary)
        guard managedAfter.contentSHA256 == record.newFile.contentSHA256,
              managedAfter.digest == record.newFile,
              stagedAfter.digest == record.oldFile
        else {
            throw CoreTransactionOrchestrationError.swappedIdentityMismatch
        }
    }

    /// 用新核启动（冻结产物）并做就绪握手（精确比对候选版本，不能拿「不低于候选」代替相等）。
    private func launchVerifiedProductForTransaction(
        launch: CoreLaunchConfig, expectedVersion: String) async throws
    {
        self.coreUpgradeState = .installing
        let launchController = self.applyExternalControllerFromSelectedConfigFile(
            configPath: self.configService.selectedConfig?.path ?? launch.path)
        let startStatus = try await self.startCoreProcessWithPortRetry(
            launch: launch, controller: launchController)
        self.markRuleOverrideApplied(launch)

        let runtimeStore = CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
        if case let .running(pid) = startStatus {
            let snapshot = CoreProcessIdentity.snapshot(pid: pid)
            let pendingState = CoreRuntimeState(
                schemaVersion: CoreRuntimeState.currentSchemaVersion,
                bootIdentifier: self.coreBootIdentifier,
                pid: pid,
                processStartTime: snapshot?.startTime ?? 0,
                binaryPath: snapshot?.executablePath ?? "",
                configPath: launch.path,
                configFingerprint: "",
                controller: launchController)
            try? runtimeStore.save(pendingState)
        }

        statusText = tr("ui.core.status.starting_handshake")
        let readiness = await self.waitForCoreReadiness(expectedVersion: expectedVersion)
        guard readiness == .ready else {
            switch readiness {
            case let .versionMismatch(actual):
                throw MihomoConfigValidationError.launchFailed(
                    tr("app.core.error.version_mismatch", actual))
            case .timedOut:
                throw MihomoConfigValidationError.timedOut(
                    seconds: Int(CoreReadinessHandshake.defaultTimeout),
                    details: tr("log.core.handshake.timeout", Int(CoreReadinessHandshake.defaultTimeout)))
            default:
                throw CancellationError()
            }
        }
        if case let .running(pid) = startStatus {
            let snapshot = CoreProcessIdentity.snapshot(pid: pid)
            let confirmedState = CoreRuntimeState(
                schemaVersion: CoreRuntimeState.currentSchemaVersion,
                bootIdentifier: self.coreBootIdentifier,
                pid: pid,
                processStartTime: snapshot?.startTime ?? 0,
                binaryPath: snapshot?.executablePath ?? "",
                configPath: launch.path,
                configFingerprint: (try? CoreRuntimeState.fingerprint(ofContentsAt: launch.path)) ?? "",
                controller: launchController)
            try? runtimeStore.confirm(confirmedState)
        }
    }

    /// B3 步 7：提交——写新通道与运行指纹、恢复后台任务、清理旧核（暂存侧）。
    private func commitTransaction(mode: LocalCoreTransactionMode, record: CoreTransactionRecord) throws {
        self.effectiveCoreChannelRaw = record.channel.rawValue
        self.requestedCoreChannelRaw = record.channel.rawValue
        self.lastVerifiedCoreVersion = record.version
        self.version = record.version

        if mode == .firstInstall {
            // 安装成功与启动成功分开显示；更新可用性；无配置提示导入。
            self.appendLog(level: "info", message: tr("log.core_upgrade.installed", record.version))
            if self.configService.selectedConfig == nil {
                self.appendLog(level: "info", message: tr("log.core_upgrade.need_config"))
            }
        } else if mode == .stoppedCoreUpdate {
            self.appendLog(level: "info", message: tr("log.core_upgrade.updated_stopped", record.version))
        } else {
            self.appendLog(level: "info", message: tr("log.core_upgrade.updated", record.version))
        }

        self.applyLocalTransactionTerminalState(.succeeded)
        self.scheduleCoreUpgradeFeedbackAutoClear()

        // 清理暂存目录（含交换后落在暂存侧的旧核；只删自建形态目录）。
        self.upgradeFileService.removeStageDirectory(URL(fileURLWithPath: record.stagedPath))
        self.coreTransactionRecordStore.clear()
    }

    // MARK: - B4 failure recovery

    /// 分阶段失败恢复：交换前失败零次反向交换；交换后失败最多反向一次；身份不明保留现场。
    private func recoverFromTransactionFailure(
        service: CoreUpgradeService,
        context: TransactionFailureContext,
        error: Error) async
    {
        let phase = context.phase
        let swapSucceeded = context.swapSucceeded
        let stagedDirectory = context.stagedDirectory
        let managedURL = context.managedURL
        let managedFactsBefore = context.managedFactsBefore
        let wasRunning = context.wasRunning
        let settingsOverlay = context.settingsOverlay
        let plan = CoreTransactionFailurePlanner.plan(phase: phase, swapSucceeded: swapSucceeded)
        let cancelled = error.isRequestCancellation || Task.isCancelled
        let reason = self.coreErrorMessage(error)

        if let record = self.coreTransactionRecordStore.load(), record.outcome == nil {
            var applied = record
            switch plan {
            case .restorePreviousState, .restoreOldCoreInPlace:
                applied.outcome = .aborted
            case .swapBackOnce:
                applied.outcome = .rolledBack
            case .keepScene:
                applied.outcome = nil
            }
            if applied.outcome != nil {
                try? self.coreTransactionRecordStore.save(applied)
            }
        }

        switch plan {
        case .restorePreviousState:
            // 未停核／未交换：不重启、不交换；清理私有暂存目录。
            if let stagedDirectory {
                service.removeStageDirectory(stagedDirectory)
            }
            self.finishTransactionFailureState(cancelled: cancelled, reason: reason)

        case .restoreOldCoreInPlace:
            // 已停核、交换未发生：核对托管位置仍是旧文件，直接恢复旧核、已确认配置及原状态。
            let managedNow = service.fileFacts(at: managedURL)
            if managedNow.digest == managedFactsBefore.digest {
                if let stagedDirectory {
                    service.removeStageDirectory(stagedDirectory)
                }
                if wasRunning {
                    await self.restoreOldCoreAfterFailure(settingsOverlay: settingsOverlay)
                } else {
                    // 原本停核则保持停核。
                    self.statusText = "Stopped"
                    self.apiStatus = .unknown
                }
                self.finishTransactionFailureState(cancelled: cancelled, reason: reason)
            } else {
                self.enterRecoveryFailedState(reason: reason)
            }

        case .swapBackOnce:
            self.coreUpgradeState = .rollingBack
            // 先停本次新进程并确认退出（新核若已启动）。
            if self.processManager.isRunning {
                await self.teardownManagedCoreOnce(reason: "core upgrade rollback")
            }
            let stagedPath = stagedDirectory?.appendingPathComponent("mihomo")
            guard let stagedPath, service.fileFacts(at: stagedPath).digest != nil,
                  service.fileFacts(at: managedURL).digest != nil
            else {
                self.enterRecoveryFailedState(reason: reason)
                return
            }
            do {
                // 两边身份正确才交换回一次。
                try service.swapFiles(at: stagedPath, with: managedURL)
                let managedAfter = service.fileFacts(at: managedURL)
                guard managedAfter.digest == managedFactsBefore.digest else {
                    self.enterRecoveryFailedState(reason: reason)
                    return
                }
                if let stagedDirectory {
                    service.removeStageDirectory(stagedDirectory)
                }
                if let record = self.coreTransactionRecordStore.load(), record.outcome == nil {
                    var applied = record
                    applied.outcome = .rolledBack
                    try? self.coreTransactionRecordStore.save(applied)
                }
                if wasRunning {
                    await self.restoreOldCoreAfterFailure(settingsOverlay: settingsOverlay)
                } else {
                    self.statusText = "Stopped"
                    self.apiStatus = .unknown
                }
                self.applyLocalTransactionTerminalState(
                    .rolledBack(message: reason.isEmpty ? nil : reason))
                // 已回滚的提示照常自动清除（恢复失败才保留）。
                self.scheduleCoreUpgradeFeedbackAutoClear()
                self.appendLog(level: "warning", message: tr("log.core_upgrade.rolled_back", reason))
            } catch {
                self.enterRecoveryFailedState(reason: reason)
            }

        case .keepScene:
            // 交换状态不明／回滚失败：保留现场、停止自动动作并提示恢复路径，不报「已回滚」。
            self.enterRecoveryFailedState(reason: reason)
        }
    }

    /// 恢复旧核（托管位置已是旧文件）：用冻结的已确认产物重启并核对（不新建 user 记录、
    /// 不走会吞错的公共入口）。
    private func restoreOldCoreAfterFailure(settingsOverlay: EditableSettingsSnapshot) async {
        self.coreUpgradeState = .restoring
        self.coreActionState = .restarting
        defer { self.coreActionState = .idle }
        do {
            guard let configPath = await self.resolveSelectedConfigPath() else { return }
            let launch = try self.prepareCoreLaunchConfig(configPath: configPath, capabilityContext: .managed)
            let launchController = self.applyExternalControllerFromSelectedConfigFile(configPath: configPath)
            _ = try await self.startCoreProcessWithPortRetry(launch: launch, controller: launchController)
            self.markRuleOverrideApplied(launch)
            let readiness = await self.waitForCoreReadiness()
            guard readiness == .ready else { return }
            await self.completeCoreBootstrap(
                configPath: configPath,
                settingsOverlay: settingsOverlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "core-rollback-overlay",
                    providerTrigger: .restart,
                    refreshProxyGroupsAfterBootstrap: true,
                    refreshSystemProxyBeforeOverlay: false,
                    refreshSystemProxyAfterBootstrap: true,
                    autoTestGroupLatencies: false))
        } catch {
            self.appendLog(
                level: "error",
                message: tr("log.core_upgrade.old_core_restore_failed", self.coreErrorMessage(error)))
        }
    }

    private func finishTransactionFailureState(cancelled: Bool, reason: String) {
        if cancelled {
            // 取消＝清理暂存，旧核、旧通道与设置不变；请求通道回退到生效通道。
            self.requestedCoreChannelRaw = self.effectiveCoreChannelRaw
            self.applyLocalTransactionTerminalState(.cancelled(message: nil))
            self.appendLog(level: "info", message: tr("log.core_upgrade.cancelled"))
        } else {
            self.requestedCoreChannelRaw = self.effectiveCoreChannelRaw
            self.applyLocalTransactionTerminalState(.failed(message: reason))
            self.appendLog(level: "error", message: tr("log.core_upgrade.failed", reason))
        }
        self.scheduleCoreUpgradeFeedbackAutoClear()
        Task { [weak self] in
            await self?.refreshManagedCoreAvailability()
        }
    }

    /// 恢复失败：保留提示与恢复位置，不由普通反馈定时器自动抹去。
    private func enterRecoveryFailedState(reason: String) {
        self.applyLocalTransactionTerminalState(.recoveryFailed(message: reason))
        self.appendLog(level: "error", message: tr("log.core_upgrade.recovery_failed", reason))
        self.statusItemBanner = StatusItemBanner(
            symbolName: "exclamationmark.triangle.fill",
            title: self.tr("app.core_upgrade.recovery_failed.banner"),
            primaryDetail: reason,
            secondaryDetail: nil)
        Task { [weak self] in
            await self?.refreshManagedCoreAvailability()
        }
    }

    /// 本地事务终态直写（不经远程路径的状态映射）。
    private func applyLocalTransactionTerminalState(_ state: CoreUpgradeState) {
        self.coreUpgradeState = state
    }

    // MARK: - Startup reconciliation（B4 行 4）

    /// 下次启动在自动启动、目录补位和守护之前按两侧文件对账：未提交优先恢复旧状态，
    /// 已提交只收尾，首次安装单独辨认；无法判定则保留现场、停止自动动作并提示恢复路径。
    func reconcilePendingCoreUpgradeTransactionIfNeeded() async {
        guard !self.isRemoteTarget, !self.showsDashboard else { return }
        let store = self.coreTransactionRecordStore
        guard let record = store.load() else { return }

        let service = self.upgradeFileService
        let managedURL = URL(fileURLWithPath: record.managedPath)
        let managedFacts = await Self.fileFactsDetached(at: managedURL)
        let decision = CoreTransactionReconciler.decide(record: record, managedDigest: managedFacts.digest)

        switch decision {
        case .cleanupStageOnly:
            service.removeStageDirectory(URL(fileURLWithPath: record.stagedPath))
            store.clear()
            if record.outcome == .committed || record.phase == .committed {
                self.lastVerifiedCoreVersion = record.version
                self.effectiveCoreChannelRaw = record.channel.rawValue
                self.requestedCoreChannelRaw = record.channel.rawValue
            }
        case let .swapBackOnce(reason):
            let stagedBinary = URL(fileURLWithPath: record.stagedPath).appendingPathComponent("mihomo")
            do {
                try service.swapFiles(at: stagedBinary, with: managedURL)
                var applied = record
                applied.outcome = .rolledBack
                try store.save(applied)
                service.removeStageDirectory(URL(fileURLWithPath: record.stagedPath))
                store.clear()
                self.appendLog(level: "warning", message: tr("log.core_upgrade.reconciled_rollback", reason))
            } catch {
                self.reportInconclusiveTransactionScene(reason: reason)
            }
        case let .keepSceneAndReport(reason):
            self.reportInconclusiveTransactionScene(reason: reason)
        }
        Task { [weak self] in
            await self?.refreshManagedCoreAvailability()
        }
    }

    /// 无法判定：保留现场（不动文件）、停止自动动作并提示恢复路径；不盲目再次交换或清理。
    private func reportInconclusiveTransactionScene(reason: String) {
        self.didAttemptAutoStart = true
        self.appendLog(level: "error", message: tr("log.core_upgrade.recovery_failed", reason))
        self.statusItemBanner = StatusItemBanner(
            symbolName: "exclamationmark.triangle.fill",
            title: self.tr("app.core_upgrade.recovery_failed.banner"),
            primaryDetail: reason,
            secondaryDetail: nil)
    }
}

enum CoreTransactionOrchestrationError: Error, LocalizedError, Equatable {
    case noConfigToValidate
    case capabilityRecordWriteFailed
    case candidateIdentityChangedDuringAuthorization
    case swappedIdentityMismatch

    var errorDescription: String? {
        switch self {
        case .noConfigToValidate:
            "No selected config available for candidate validation."
        case .capabilityRecordWriteFailed:
            "The core capability record could not be written; restart consistency is not guaranteed."
        case .candidateIdentityChangedDuringAuthorization:
            "The candidate core binary changed during authorization."
        case .swappedIdentityMismatch:
            "File identities after the swap do not match the transaction record."
        }
    }
}
