import AppKit
import Foundation
import ProxyHelperShared

// v1.5 件B（CORE_UPGRADE_SPEC r10）：本地内核安装与事务升级的编排层。
// B1 先分流（缺核首装／已停核／运行中／远程），B3 七步（操作权与基线 → 版本比对 →
// 候选试跑 → 独立授权 → 进入切换 → 只交换一次 → 验收后提交），B4 分阶段失败与退出。
// 状态机与阶段判定在 Services（CoreUpgradeService／CoreTransactionRecord）可单测。

/// 件B 事务内部选择恢复的权限凭证：构造面收在本文件（fileprivate init），
/// 事务编排作用域内生成并持有；performProxySelection 核对凭证与当前在途事务
/// 一致且 origin 为恢复操作才放行升级互斥下的改选。普通调用方不传凭证
/// （默认拒绝），凭证不匹配或来源不是恢复同样拒绝——不是可被滥用的开关，
/// 事务结束即失效。
struct CoreTransactionAuthority: Equatable, Sendable {
    let token: UUID

    fileprivate init() {
        self.token = UUID()
    }
}

/// 评审 I2：凭证令牌容器（RunningLaunchStore 同构——扩展不能加存储属性，
/// 由 AppViewModel 本体持有引用）。写面收在本文件（begin／expire），模块内
/// 其他文件只能读 current——模块内代码无法自行写入令牌后自我授权。
@MainActor
final class CoreTransactionAuthorityStore {
    private(set) var current: CoreTransactionAuthority?

    /// 事务作用域开始：生成新凭证（仅事务编排调用；返回值由事务持有）。
    func begin() -> CoreTransactionAuthority {
        let authority = CoreTransactionAuthority()
        self.current = authority
        return authority
    }

    /// 事务收尾：令牌失效。
    func expire() {
        self.current = nil
    }

    /// 仅测试装配（评审 I2）：替换当前凭证——生产代码不得调用。
    func replaceForTesting(_ authority: CoreTransactionAuthority?) {
        self.current = authority
    }
}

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
        // T01/件C：写锁已释放（事务收尾 defer 先于本行执行），重算被拦下的重载待办——
        // 只重算仍有效的最新请求，失败收尾同样重算（用户不必再手动重载一次）。
        await self.flushPendingConfigReloadIfNeeded()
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
    /// M2：事务在途时直接提示并拒绝修改请求值（用户选择不被收尾覆盖丢失）。
    func setCoreReleaseChannel(_ channel: CoreReleaseChannel) {
        guard channel != self.requestedCoreChannel else { return }
        guard !self.isCoreUpgradeInFlight, self.coreTransactionTask == nil else {
            self.noteCoreUpgradeInFlightRejection(tr("ui.settings.core_release_channel"))
            return
        }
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
        let generation = self.coreReleaseCheckThrottleState.currentGeneration(key: key)

        do {
            let candidate = try await self.coreInstallationService.latestCandidate(channel: key.channel)
            guard self.coreReleaseCheckThrottleState.isCurrent(key: key, generation: generation) else {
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

    /// M2：节流检查发现新版本——不只写日志，界面给可见提示（状态栏横幅）。
    private func noteAvailableCoreReleaseUpdate(_ version: String) {
        appendLog(level: "info", message: tr("log.core_upgrade.update_available", version))
        self.statusItemBanner = StatusItemBanner(
            symbolName: "arrow.down.circle",
            title: self.tr("app.core_upgrade.update_available.banner"),
            primaryDetail: tr("log.core_upgrade.update_available", version),
            secondaryDetail: nil)
    }

    /// I1：写事务在途时用户主动内核操作的统一提示（不静默丢弃）。
    func noteCoreUpgradeInFlightRejection(_ actionName: String) {
        appendLog(level: "warning", message: tr("log.core_upgrade.busy", actionName))
        self.statusItemBanner = StatusItemBanner(
            symbolName: "clock.badge.exclamationmark",
            title: self.tr("app.core_upgrade.busy.title"),
            primaryDetail: tr("log.core_upgrade.busy", actionName),
            secondaryDetail: nil)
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
        /// 试跑所用源配置路径（launchProduct 非 nil 时必非 nil）——提交路径的
        /// 「上次成功配置」按它记账，不记 launchProduct 的合成产物路径。
        let sourceConfigPath: String?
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
        /// 事务自己执行过停核（恢复段据此决定是否重启旧核；下载期间意外退出不自启）。
        let didTearDownCore: Bool
        let settingsOverlay: EditableSettingsSnapshot
        /// B3 步 1 基线：停核前的 TUN／系统代理实际生效状态（验收读回判定用）。
        let expectedTunEnabled: Bool
        let expectedSystemProxyEnabled: Bool
        /// B3 步 7：停核前的策略组选择快照（新核就绪后比对恢复，不写任何手选账本）。
        let selectionSnapshot: [String: String]
        /// 事务内部选择恢复的权限凭证（旧核恢复链的快照恢复同走统一入口）。
        let authority: CoreTransactionAuthority
    }

    private func runLocalCoreTransaction(trigger: CoreUpgradeTrigger) async {
        // B3 步 1：在首个 await 前占用件C 的本地事务（写锁）。
        self.coreTransactionWriteLockHeld = true
        // 事务内部选择恢复的权限凭证：事务作用域内生成，收尾失效（见 defer）。
        let authority = self.coreTransactionAuthorityStore.begin()
        defer {
            self.coreTransactionWriteLockHeld = false
            self.coreTransactionAuthorityStore.expire()
            self.coreTransactionTask = nil
            // 件G（评审 I3）：事务收尾失效待对账缓存（件G 抑制轮询下次重新读盘一次）。
            self.pendingCoreTransactionRecordCached = nil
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

        // 基线留存（B3 步 1）：文件身份与内容指纹、原通道、实际版本、运行意愿、
        // TUN／系统代理生效状态、provider 代次与策略组选择快照。
        let wasRunning = mode == .runningCoreUpdate
        let previousVersion = self.runningVersionForVersionCheck ?? self.version.trimmed
        let settingsOverlay = self.currentEditableSettingsSnapshot()
        let expectedTunEnabled = self.isTunEnabled || self.pendingCoreFeatureRecoveryState?.tunEnabled == true
        let expectedSystemProxyEnabled = self.isSystemProxyEnabled
        let baselineProviderGeneration = self.providerRefreshGeneration
        let selectionSnapshot = wasRunning ? await self.captureProxySelectionSnapshot() : [:]

        var phase = CoreTransactionPhase.staged
        var stagedDirectory: URL?
        var swapSucceeded: Bool?
        var didTearDownCore = false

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

            // I5：进入不可取消段之前复核基线——托管文件身份仍等于基线、进程运行意愿
            // 未变（运行中被意外退出即中止，不吞退出事件）、候选摘要未变、provider
            // 代次未变、可用空间足够。不符即中止（交换前失败，零次反向交换）。
            try await self.verifyBaselineBeforeSwitch(
                mode: mode,
                staged: staged,
                managedFactsBefore: managedFactsBefore,
                baselineProviderGeneration: baselineProviderGeneration,
                wasRunning: wasRunning)

            // B3 步 5：进入切换前写入可恢复的事务记录（破坏性动作前写意图）。
            var record = try self.makeTransactionRecord(
                staged: staged, mode: mode, managedFactsBefore: managedFactsBefore, wasRunning: wasRunning)
            record.phase = .switching
            try self.coreTransactionRecordStore.save(record)
            phase = .switching

            if mode == .firstInstall {
                try await self.installFirstCoreExclusivelyAndCommit(
                    staged: staged, record: record)
                await self.refreshManagedCoreAvailability()
                return
            }

            if mode == .stoppedCoreUpdate {
                // 已停核更新：交换后保持原停核状态（不启动、不宣称可运行）。
                try service.swapFiles(at: staged.stagedBinary, with: managedURL)
                swapSucceeded = true
                try await self.verifySwappedAndCommitTransaction(
                    service: service, staged: staged, record: record, managedURL: managedURL)
                await self.refreshManagedCoreAvailability()
                return
            }

            // B3 步 5（运行中）：收束轮询与连接、停核一次（复用 Lifecycle 单次段）。
            self.coreUpgradeState = .installing
            self.coreActionState = .restarting
            defer { self.coreActionState = .idle }
            await self.teardownManagedCoreOnce(reason: "core upgrade")
            didTearDownCore = true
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
            // sourceConfigPath 与 launchProduct 成对（试跑有产物必有源配置）——
            // 提交路径的「上次成功配置」按源配置路径记账，不记合成产物路径。
            guard let launchProduct = staged.launchProduct, let sourceConfigPath = staged.sourceConfigPath else {
                throw CoreTransactionOrchestrationError.noConfigToValidate
            }
            try await self.launchVerifiedProductForTransaction(
                launch: launchProduct, expectedVersion: staged.candidate.version)
            record.phase = .verifying
            try self.coreTransactionRecordStore.save(record)
            phase = .verifying

            // B3 步 7：验收后提交（B6 设置恢复由 completeCoreBootstrap 承接）。
            await self.completeCoreBootstrap(
                sourceConfigPath: sourceConfigPath,
                settingsOverlay: settingsOverlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "core-upgrade-overlay",
                    providerTrigger: .restart,
                    refreshProxyGroupsAfterBootstrap: true,
                    refreshSystemProxyBeforeOverlay: false,
                    refreshSystemProxyAfterBootstrap: true,
                    autoTestGroupLatencies: false))

            // B3 步 7：选择快照比对恢复（停核前取的新鲜快照；恢复不写任何手选账本）。
            await self.restoreProxySelectionSnapshotIfDrifted(
                snapshot: selectionSnapshot, authority: authority)

            // I2：关键状态恢复读回判定——新核 TUN／系统代理恢复失败则回滚，
            // 不把异步恢复任务排队当成成功；升级导致的 TUN 失败不写进持久设置。
            let verification = await self.verifyRestoredCoreFeatures(
                expectedTunEnabled: expectedTunEnabled,
                expectedSystemProxyEnabled: expectedSystemProxyEnabled)
            if verification.tunRestoreFailed || verification.systemProxyRestoreFailed {
                self.restoreTunIntentAfterFailedVerification(baselineTunEnabled: expectedTunEnabled)
                throw CoreTransactionOrchestrationError.criticalStateRestoreFailed
            }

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
                didTearDownCore: didTearDownCore,
                settingsOverlay: settingsOverlay,
                expectedTunEnabled: expectedTunEnabled,
                expectedSystemProxyEnabled: expectedSystemProxyEnabled,
                selectionSnapshot: selectionSnapshot,
                authority: authority)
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
        // I4：函数内任何失败（下载后取消、试跑失败、授权取消）都清掉自己的暂存目录——
        // 此刻事务记录尚未写盘，外层与下次启动对账都拿不到这个目录。
        var didHandOverStageDirectory = false
        defer {
            if !didHandOverStageDirectory {
                service.removeStageDirectory(stageDirectory)
            }
        }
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
        let sourceConfigPath: String?
        if let configPath = await self.resolveSelectedConfigPath() {
            launchProduct = try await self.validateCandidateProduct(
                candidate: candidate,
                configPath: configPath,
                stagedBinary: stagedBinary,
                stagedFacts: stagedFacts)
            sourceConfigPath = configPath
        } else {
            guard mode != .runningCoreUpdate else {
                service.removeStageDirectory(stageDirectory)
                throw CoreTransactionOrchestrationError.noConfigToValidate
            }
            launchProduct = nil
            sourceConfigPath = nil
        }
        try Task.checkCancellation()

        // B3 步 4：授权独立于升级确认（仅确需恢复 TUN 特权时；取消即清理暂存）。
        _ = try await self.authorizeTunPrivilegeForCandidateIfNeeded(
            candidate: candidate, stagedBinary: stagedBinary, stagedFacts: stagedFacts)
        try Task.checkCancellation()

        // 暂存目录所有权移交外层（进入有事务记录的失败恢复路径）。
        didHandOverStageDirectory = true
        return StagedCoreCandidate(
            candidate: candidate,
            stageDirectory: stageDirectory,
            stagedBinary: stagedBinary,
            stagedFacts: stagedFacts,
            launchProduct: launchProduct,
            sourceConfigPath: sourceConfigPath)
    }

    /// B1 行 2（已停核更新）：交换后核对两边身份再提交——保持原停核状态
    /// （不启动、不宣称可运行）；提交成功后由调用方刷新可用性。
    private func verifySwappedAndCommitTransaction(
        service: CoreUpgradeService,
        staged: StagedCoreCandidate,
        record: CoreTransactionRecord,
        managedURL: URL) async throws
    {
        var applied = record
        applied.phase = .swapped
        try self.coreTransactionRecordStore.save(applied)
        try self.verifySwappedFiles(
            service: service, managedURL: managedURL, stagedBinary: staged.stagedBinary, record: applied)
        applied.phase = .committed
        applied.outcome = .committed
        try self.coreTransactionRecordStore.save(applied)
        try self.commitTransaction(mode: .stoppedCoreUpdate, record: applied)
    }

    /// D3（B1 行 1 首装）：同卷目标不存在才落位——并发放入文件则中止并重新识别，
    /// 绝不覆盖或交换；落位与记录提交成功后由调用方刷新可用性。
    private func installFirstCoreExclusivelyAndCommit(
        staged: StagedCoreCandidate,
        record: CoreTransactionRecord) async throws
    {
        let managedURL = URL(fileURLWithPath: record.managedPath)
        _ = try self.upgradeFileService.installExclusively(from: staged.stagedBinary, to: managedURL)
        var committed = record
        committed.phase = .committed
        committed.outcome = .committed
        try self.coreTransactionRecordStore.save(committed)
        try self.commitTransaction(mode: .firstInstall, record: committed)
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

    /// B3 步 1：停核前从控制器取新鲜选择快照（组名→now；恢复操作不写任何手选账本，
    /// 账本判断由后续施工组叠加）。控制器不可达时不阻断（空快照＝只比对不恢复）。
    private func captureProxySelectionSnapshot() async -> [String: String] {
        guard let client = self.apiClient else { return [:] }
        do {
            let list: ProxyGroupsResponse = try await client.request(.proxies)
            var snapshot: [String: String] = [:]
            for (_, group) in list.proxies {
                if let now = group.now, !now.isEmpty {
                    snapshot[group.name] = now
                }
            }
            return snapshot
        } catch {
            return [:]
        }
    }

    /// B3 步 7：新核就绪后比对选择快照——不一致且目标仍在组内时恢复并记日志，
    /// 恢复失败告警。恢复是运行态操作，不新建或覆盖任何手选记录。
    /// 改经统一选择写入口（origin＝.recovery：不写账本、推进基线，外部改选识别
    /// 不误判本次写入）；写锁持有期内以事务凭证放行（普通入口在升级互斥下拒绝）。
    private func restoreProxySelectionSnapshotIfDrifted(
        snapshot: [String: String],
        authority: CoreTransactionAuthority) async
    {
        guard !snapshot.isEmpty, let client = self.apiClient else { return }
        do {
            let list: ProxyGroupsResponse = try await client.request(.proxies)
            for (_, group) in list.proxies {
                guard let expected = snapshot[group.name], expected != group.now,
                      group.all.contains(expected)
                else { continue }
                do {
                    let result = try await self.performProxySelection(
                        group: group.name,
                        target: expected,
                        origin: .recovery,
                        transactionAuthority: authority)
                    if case .confirmed = result {
                        self.appendLog(
                            level: "info",
                            message: tr("log.core_upgrade.selection_restored", group.name, expected))
                    } else {
                        self.appendLog(
                            level: "warning",
                            message: tr("log.core_upgrade.selection_restore_failed", group.name, expected))
                    }
                } catch {
                    self.appendLog(
                        level: "warning",
                        message: tr("log.core_upgrade.selection_restore_failed", group.name, expected))
                }
            }
        } catch {
            // 快照比对读失败：非关键路径，只记日志不回滚（B4 非保护性缓存单列警告）。
            self.appendLog(
                level: "warning",
                message: tr("log.core_upgrade.snapshot_compare_failed"))
        }
    }

    /// I5：进入不可取消段（写 switching 记录）之前的基线复核。任一不符即中止——
    /// 交换前失败零次反向交换。运行中模式进程已退出＝下载期间旧核意外退出，中止本次
    /// 升级并保留退出事件（由异常退出处理决定是否自启，不吞掉）。
    private func verifyBaselineBeforeSwitch(
        mode: LocalCoreTransactionMode,
        staged: StagedCoreCandidate,
        managedFactsBefore: ManagedCoreFileFacts,
        baselineProviderGeneration: Int,
        wasRunning: Bool) async throws
    {
        // 托管文件身份仍等于基线（指纹后台线程取，主线程只比对）。
        let managedNow = await Self.fileFactsDetached(at: self.workingDirectoryManager.managedMihomoBinaryURL)
        guard managedNow.digest == managedFactsBefore.digest else {
            throw CoreTransactionOrchestrationError.baselineChangedDuringUpgrade
        }

        // 候选摘要未变（授权或试跑后暂存侧被外部替换）。
        let stagedNow = await Self.fileFactsDetached(at: staged.stagedBinary)
        guard stagedNow.contentSHA256 == staged.stagedFacts.contentSHA256 else {
            throw CoreTransactionOrchestrationError.baselineChangedDuringUpgrade
        }

        // 进程运行意愿未变：运行中被退出即中止（不吞退出事件）。
        if wasRunning, !self.processManager.isRunning {
            throw CoreTransactionOrchestrationError.oldCoreExitedDuringUpgrade
        }
        if !wasRunning, mode == .runningCoreUpdate {
            throw CoreTransactionOrchestrationError.baselineChangedDuringUpgrade
        }

        // provider 代次未变（后台提供者刷新不动旧基线）。
        guard self.providerRefreshGeneration == baselineProviderGeneration else {
            throw CoreTransactionOrchestrationError.baselineChangedDuringUpgrade
        }

        // 可用空间足够（候选二进制两倍＋余量）。
        let requiredBytes = max((staged.stagedFacts.sizeBytes ?? 0) * 2, 100 * 1024 * 1024)
        if let volume = try? self.workingDirectoryManager.rootDirectoryURL
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage, volume < requiredBytes
        {
            throw CoreTransactionOrchestrationError.insufficientDiskSpace
        }
    }

    /// I2：关键状态恢复读回判定——TUN 从运行时配置读回、系统代理按目标读回；
    /// 不能把异步恢复任务排队当成成功。
    struct TransactionStateVerification: Equatable {
        let tunRestoreFailed: Bool
        let systemProxyRestoreFailed: Bool
    }

    func verifyRestoredCoreFeatures(
        expectedTunEnabled: Bool,
        expectedSystemProxyEnabled: Bool) async -> TransactionStateVerification
    {
        var tunFailed = false
        var proxyFailed = false
        if expectedTunEnabled {
            let config = try? await self.fetchRuntimeConfigSnapshot()
            tunFailed = config?.tunEnabled != true
        }
        if expectedSystemProxyEnabled {
            do {
                let target = try await self.resolveSystemProxyTargetFromRuntimeConfig()
                let configured = try await self.isSystemProxyConfigured(host: target.host, ports: target.ports)
                proxyFailed = !configured
            } catch {
                proxyFailed = true
            }
        }
        return TransactionStateVerification(tunRestoreFailed: tunFailed, systemProxyRestoreFailed: proxyFailed)
    }

    /// I2：升级导致的 TUN 失败不得写进用户的持久设置——验收失败时把意图恢复为基线值。
    private func restoreTunIntentAfterFailedVerification(baselineTunEnabled: Bool) {
        guard baselineTunEnabled, !self.isTunEnabled else { return }
        self.isTunEnabled = true
        self.persistEditableSettingsSnapshot()
    }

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
            // 已有一致记录视为沿用成功（同一内核二次试跑不再误判为写入失败）；
            // 结论相反或读写失败才中止（未能保证重启一致）。
            try self.ensureCandidateCapabilityRecordEffective(
                supportsSmartGroups: false, binaryURL: stagedBinary, version: candidate.version)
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
                try self.ensureCandidateCapabilityRecordEffective(
                    supportsSmartGroups: true, binaryURL: stagedBinary, version: candidate.version)
            }
        }
        return product
    }

    /// C2：能力记录写入的显式处置——新写入或已有一致记录沿用均继续；
    /// 已存在但结论相反（同一内容两个结论）按「未能保证重启一致」中止并记日志；
    /// 读写失败同样中止，不得假定已写成功。
    private func ensureCandidateCapabilityRecordEffective(
        supportsSmartGroups: Bool, binaryURL: URL, version: String) throws
    {
        let result = self.coreCapabilityStore.recordSmartGroupsSupportState(
            supportsSmartGroups: supportsSmartGroups, binaryURL: binaryURL, version: version)
        switch result {
        case .written, .reused:
            return
        case .inconsistent:
            self.appendLog(
                level: "error",
                message: tr("log.core_capability.record_inconsistent", version))
            throw CoreTransactionOrchestrationError.capabilityRecordInconsistent
        case .ioFailure, .unavailable:
            throw CoreTransactionOrchestrationError.capabilityRecordWriteFailed
        }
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

        // 评审 I5：事务新核链就绪与指纹确认后登记运行产物（T01——停核段已清登记，
        // 不补则换芯后长期为 nil，进程保存失败的回退会退化成推原订阅）。本链无
        // /rules 核验段（候选经试跑 -t 校验，startCore 形态——就绪即登记）。
        self.recordRunningLaunch(
            launch: launch,
            sourcePath: self.configService.selectedConfig?.path,
            content: launch.isGenerated ? (try? String(contentsOfFile: launch.path, encoding: .utf8)) : nil)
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
    /// C1：`rolledBack` 只在交换回成功且托管摘要等于基线旧核摘要之后写盘——交换回失败
    /// 保持 outcome 为空，让下次启动对账重新尝试（暂存侧的旧核不清理）。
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
        let didTearDownCore = context.didTearDownCore
        let settingsOverlay = context.settingsOverlay
        let plan = CoreTransactionFailurePlanner.plan(phase: phase, swapSucceeded: swapSucceeded)
        let cancelled = error.isRequestCancellation || Task.isCancelled
        let reason = self.coreErrorMessage(error)

        // 未交换的失败（无破坏性动作）可安全写 aborted；交换后的结果只在动作成功后写。
        if plan == .restorePreviousState || plan == .restoreOldCoreInPlace,
           let record = self.coreTransactionRecordStore.load(), record.outcome == nil
        {
            var applied = record
            applied.outcome = .aborted
            try? self.coreTransactionRecordStore.save(applied)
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
                // 只有事务自己停的核才由事务恢复启动；下载期间意外退出保持退出状态
                // （onTermination 已置失败态，是否自启由异常退出处理决定，不吞掉）。
                if didTearDownCore {
                    let restored = await self.restoreOldCoreAfterFailure(
                        context: context, settingsOverlay: settingsOverlay)
                    if restored {
                        self.finishTransactionFailureState(cancelled: cancelled, reason: reason)
                    } else {
                        self.enterRecoveryFailedState(reason: reason)
                    }
                } else {
                    self.finishTransactionFailureState(cancelled: cancelled, reason: reason)
                }
            } else {
                self.enterRecoveryFailedState(reason: reason)
            }

        case .swapBackOnce:
            self.coreUpgradeState = .rollingBack
            // 先停本次新进程并确认退出（新核若已启动）。
            if self.processManager.isRunning {
                await self.teardownManagedCoreOnce(reason: "core upgrade rollback")
            }
            guard let stagedPath = stagedDirectory?.appendingPathComponent("mihomo") else {
                self.enterRecoveryFailedState(reason: reason)
                return
            }
            // I3：交换前核对两侧身份——暂存侧是记录中的旧核、托管位置是未验收的新核。
            let record = self.coreTransactionRecordStore.load()
            guard let record, record.outcome == nil else {
                self.enterRecoveryFailedState(reason: reason)
                return
            }
            let stagedFacts = service.fileFacts(at: stagedPath)
            let managedNow = service.fileFacts(at: managedURL)
            guard stagedFacts.digest == record.oldFile, managedNow.digest == record.newFile else {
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
                // C1：交换回成功且托管位置已核对为旧核，才写 rolledBack。
                var applied = record
                applied.outcome = .rolledBack
                try? self.coreTransactionRecordStore.save(applied)

                var restored = true
                if didTearDownCore {
                    restored = await self.restoreOldCoreAfterFailure(
                        context: context, settingsOverlay: settingsOverlay)
                } else {
                    self.statusText = "Stopped"
                    self.apiStatus = .unknown
                }
                if restored {
                    self.applyLocalTransactionTerminalState(
                        .rolledBack(message: reason.isEmpty ? nil : reason))
                    // 已回滚的提示照常自动清除（恢复失败才保留）。
                    self.scheduleCoreUpgradeFeedbackAutoClear()
                    self.appendLog(level: "warning", message: tr("log.core_upgrade.rolled_back", reason))
                } else {
                    // I2：旧核已换回但关键状态恢复失败——报「恢复失败」，不报「已回滚」。
                    self.enterRecoveryFailedState(reason: reason)
                }
            } catch {
                // 交换回失败：不写 rolledBack、不清暂存（暂存侧是唯一旧核副本），
                // 记录保持未提交，下次启动对账重新尝试交换回。
                self.enterRecoveryFailedState(reason: reason)
            }

        case .keepScene:
            // 交换状态不明／回滚失败：保留现场、停止自动动作并提示恢复路径，不报「已回滚」。
            self.enterRecoveryFailedState(reason: reason)
        }
    }

    /// 恢复旧核（托管位置已是旧文件）：用冻结的已确认产物重启、比对选择快照并验收
    /// （不新建 user 记录、不走会吞错的公共入口）。返回 false＝关键状态恢复失败
    /// （调用方报「恢复失败」，不报「已回滚」）。
    private func restoreOldCoreAfterFailure(
        context: TransactionFailureContext, settingsOverlay: EditableSettingsSnapshot) async -> Bool
    {
        self.coreUpgradeState = .restoring
        self.coreActionState = .restarting
        defer { self.coreActionState = .idle }
        do {
            guard let configPath = await self.resolveSelectedConfigPath() else { return false }
            let launch = try self.prepareCoreLaunchConfig(configPath: configPath, capabilityContext: .managed)
            let launchController = self.applyExternalControllerFromSelectedConfigFile(configPath: configPath)
            _ = try await self.startCoreProcessWithPortRetry(launch: launch, controller: launchController)
            self.markRuleOverrideApplied(launch)
            let readiness = await self.waitForCoreReadiness()
            guard readiness == .ready else { return false }
            // 评审 I5：旧核恢复链就绪后登记运行产物——恢复用「重合成的产物」即
            // 实际提交给内核的配置（A 项口径：登记内容与真正提交给内核的配置一致），
            // 回退期间不按「无确认记录」保守运行。
            self.recordRunningLaunch(
                launch: launch,
                sourcePath: configPath,
                content: launch.isGenerated ? (try? String(contentsOfFile: launch.path, encoding: .utf8)) : nil)
            await self.completeCoreBootstrap(
                sourceConfigPath: configPath,
                settingsOverlay: settingsOverlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "core-rollback-overlay",
                    providerTrigger: .restart,
                    refreshProxyGroupsAfterBootstrap: true,
                    refreshSystemProxyBeforeOverlay: false,
                    refreshSystemProxyAfterBootstrap: true,
                    autoTestGroupLatencies: false))
            await self.restoreProxySelectionSnapshotIfDrifted(
                snapshot: context.selectionSnapshot, authority: context.authority)
            let verification = await self.verifyRestoredCoreFeatures(
                expectedTunEnabled: context.expectedTunEnabled,
                expectedSystemProxyEnabled: context.expectedSystemProxyEnabled)
            if verification.tunRestoreFailed || verification.systemProxyRestoreFailed {
                self.restoreTunIntentAfterFailedVerification(baselineTunEnabled: context.expectedTunEnabled)
                return false
            }
            return true
        } catch {
            self.appendLog(
                level: "error",
                message: tr("log.core_upgrade.old_core_restore_failed", self.coreErrorMessage(error)))
            return false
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
    /// I6：对账单飞——首个 await 前置位（startupRefreshTask 与 autoStartTask 两个调用点
    /// 并发进入时，后到者直接返回，避免按陈旧快照误报）。
    func reconcilePendingCoreUpgradeTransactionIfNeeded() async {
        guard !self.isRemoteTarget, !self.showsDashboard, !self.coreTransactionReconcileInFlight else { return }
        self.coreTransactionReconcileInFlight = true
        defer {
            self.coreTransactionReconcileInFlight = false
            // 件G（评审 I3）：对账收尾失效待对账缓存（件G 抑制轮询下次重新读盘一次）。
            self.pendingCoreTransactionRecordCached = nil
        }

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
            // M6：首装在「独占落位成功」与「写 committed 记录」之间崩溃时，托管位置已是
            // 新文件——对账据此同步通道与已验证版本（文件事实优先于记录阶段）。
            if record.outcome == .committed || record.phase == .committed
                || (record.isFirstInstall && managedFacts.digest == record.newFile)
            {
                self.lastVerifiedCoreVersion = record.version
                self.effectiveCoreChannelRaw = record.channel.rawValue
                self.requestedCoreChannelRaw = record.channel.rawValue
            }
        case let .swapBackOnce(reason):
            let stagedBinary = URL(fileURLWithPath: record.stagedPath).appendingPathComponent("mihomo")
            do {
                // I3：与运行时回滚一致——交换前核对暂存侧是记录中的旧核、托管是未验收的
                // 新核；交换后核对托管已恢复为旧核。任一不符走保留现场。
                let stagedFacts = service.fileFacts(at: stagedBinary)
                guard stagedFacts.digest == record.oldFile, managedFacts.digest == record.newFile else {
                    self.reportInconclusiveTransactionScene(reason: reason)
                    return
                }
                try service.swapFiles(at: stagedBinary, with: managedURL)
                let managedAfter = service.fileFacts(at: managedURL)
                guard managedAfter.digest == record.oldFile else {
                    self.reportInconclusiveTransactionScene(reason: reason)
                    return
                }
                // 交换回成功且已核对，才写 rolledBack（C1）。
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
    case capabilityRecordInconsistent
    case candidateIdentityChangedDuringAuthorization
    case swappedIdentityMismatch
    case baselineChangedDuringUpgrade
    case oldCoreExitedDuringUpgrade
    case insufficientDiskSpace
    case criticalStateRestoreFailed

    var errorDescription: String? {
        switch self {
        case .noConfigToValidate:
            "No selected config available for candidate validation."
        case .capabilityRecordWriteFailed:
            "The core capability record could not be written; restart consistency is not guaranteed."
        case .capabilityRecordInconsistent:
            "The core capability record for this binary contradicts the observed result."
        case .candidateIdentityChangedDuringAuthorization:
            "The candidate core binary changed during authorization."
        case .swappedIdentityMismatch:
            "File identities after the swap do not match the transaction record."
        case .baselineChangedDuringUpgrade:
            "The core baseline changed while the upgrade was staging."
        case .oldCoreExitedDuringUpgrade:
            "The running core exited during the upgrade; aborting without touching it."
        case .insufficientDiskSpace:
            "Not enough disk space to switch the core."
        case .criticalStateRestoreFailed:
            "Critical state (TUN or system proxy) could not be restored after the switch."
        }
    }
}
