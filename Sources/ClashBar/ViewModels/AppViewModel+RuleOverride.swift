import AppKit
import Foundation

/// 交给 mihomo 的实际配置：订阅合并生效时是 state/merged/ 下的产物，
/// 覆写生效时是 state/runtime/ 下的生成文件，内网前置代理启用时是 state/corp/
/// 下的注入文件，工作目录仍取原配置的。
/// 组装链各环节基于上游产物派生时一律值复制、只改本环节负责的字段，
/// 上游标志原样跟随——防止新增标志被逐字段抄写漏传。
struct CoreLaunchConfig {
    var path: String
    var workingDirectory: URL?
    var overrideContent: RuleOverrideContent?
    /// 订阅合并管道产物（Issue #3）。
    var isMergePipelined = false
    /// 前置代理注入版（Issue #2）。
    var isCorpInjected = false
    /// 件H：进程覆写合成产物（mh567 移植，D2 拍最高序位）。
    var isProcessOverridden = false
    /// 件B2：内核能力适配降级产物（smart → url-test）。
    var isCapabilityAdapted = false
    /// 件L2：地区锁定受限产物（映射说明随产物带出，供 L2.3 呈报与读回核对）。
    var isRegionLocked = false
    var regionLockMapping: RegionRestrictionNote?

    var isOverridden: Bool {
        self.overrideContent?.counts.isEmpty == false
    }

    /// path 指向生成文件（合并 / 覆写 / 前置代理注入）而非用户配置文件：
    /// PUT /configs 重载必须推送内容而不是路径——配置目录可由用户自选，
    /// state 下的生成文件不在 mihomo 的 -d 之内，按路径加载会被拒绝。
    var isGenerated: Bool {
        self.isOverridden || self.isCorpInjected || self.isMergePipelined || self.isProcessOverridden
            || self.isCapabilityAdapted || self.isRegionLocked
    }
}

/// 件B2 能力上下文：合成链末环按哪个二进制的记录降级（B3 步 3「分清不适配试跑／
/// 按候选结果试跑／按实际运行指纹重载／按旧核恢复」）。
enum CoreCapabilityContext: Equatable, Sendable {
    /// 查托管文件（现有调用行为：冷启动、重启、重载、恢复）。
    case managed
    /// 按指定候选二进制的记录（候选试跑第二遍）。
    case candidate(URL)
    /// 不降级（候选试跑第一遍：先验原始配置，明确命中 smart 才按候选指纹降级重试）。
    case bypass
}

@MainActor
extension AppViewModel {
    var ruleOverrideService: RuleOverrideService {
        RuleOverrideService(workingDirectoryManager: self.workingDirectoryManager)
    }

    // MARK: - Launch / reload integration

    /// 链首过订阅合并管道（Issue #3）：模板订阅 + 覆写层生成 state/merged/ 产物，
    /// 规则覆写与前置代理注入在其上叠加。覆写开启且有内容时生成运行时配置，否则原样返回。
    /// 生成失败会抛出，调用方按启动失败处理——不悄悄退回原配置，免得用户以为规则已经生效。
    /// 末段统一过内网前置代理注入（Issue #2）：启用时在覆写产物之上再生成注入版。
    /// capabilityContext 指定链尾能力降级查哪个二进制（件B 候选试跑传 .bypass／.candidate；
    /// 缺省 .managed 查托管文件，现有调用行为不变）。
    func prepareCoreLaunchConfig(
        configPath: String,
        skipProcessOverrides: Bool = false,
        capabilityContext: CoreCapabilityContext = .managed) throws -> CoreLaunchConfig
    {
        let adapted = try self.prepareCoreLaunchConfigUpToRegionLock(
            configPath: configPath,
            skipProcessOverrides: skipProcessOverrides,
            capabilityContext: capabilityContext)
        // 件L2：地区锁定策略在内核能力适配之后收尾；失败即阻断（不加载无限制配置）。
        return try self.applyRegionLockPolicyIfNeeded(adapted, sourceConfigPath: configPath)
    }

    /// 合成链的「地区锁定收尾之前」阶段（订阅合并 → 规则覆写 → 进程覆写 → 前置代理
    /// 注入 → 内核能力适配）。件L L2.3 编排的候选目录与环境摘要从这一层的原始组图
    /// 取（L2.1：从原始组图计算候选，否则首次拒绝后再也发现不了新节点）。
    func prepareCoreLaunchConfigUpToRegionLock(
        configPath: String,
        skipProcessOverrides: Bool = false,
        capabilityContext: CoreCapabilityContext = .managed) throws -> CoreLaunchConfig
    {
        let original = CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil)
        guard !self.isRemoteTarget else { return original }
        var launch = try self.applySubscriptionMergeToLaunch(original)
        if self.ruleOverrideStore.isEnabled {
            do {
                let service = self.ruleOverrideService
                let content = try service.loadContent()
                self.ruleOverrideStore.counts = content.counts
                if content.counts.isEmpty {
                    var derived = launch
                    derived.overrideContent = content
                    launch = derived
                } else {
                    let runtimeURL = try service.writeRuntimeConfig(originalConfigPath: launch.path, content: content)
                    var derived = launch
                    derived.path = runtimeURL.path
                    derived.workingDirectory = launch.workingDirectory
                        ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: configPath)
                    derived.overrideContent = content
                    launch = derived
                }
            } catch {
                self.markRuleOverrideFailed(error.localizedDescription)
                throw error
            }
        }
        // 件H（D2 已拍最高序位）：账本 PROCESS-* 条目由 ProcessSource.merge 前插，
        // 压过手写 prepend 与订阅原规则；合成失败如实上抛，不悄悄退回原配置。
        launch = try self.applyProcessOverridesToLaunch(launch, skip: skipProcessOverrides)
        let corpInjected = self.applyCorpProxyToLaunch(launch)
        return switch capabilityContext {
        case .managed:
            self.applyCoreCapabilityAdaptationToLaunch(corpInjected)
        case let .candidate(binaryURL):
            self.applyCoreCapabilityAdaptationToLaunch(corpInjected, binaryURL: binaryURL)
        case .bypass:
            corpInjected
        }
    }

    /// 件B2 内核能力适配：目标内核记录为「不支持 smart」且配置含 smart 组时，把该组
    /// 降级为 url-test（保留字段与成员空池语义见 SmartGroupAdapter，其余未识别字段
    /// 丢弃并记告警）。用户源配置一字不改，只改运行时产物；无记录或无法安全改写时
    /// 沿用原产物，由合成产物校验把关。binaryURL 指定取能力记录的二进制（件B 候选
    /// 试跑传候选路径；缺省固定查托管文件，现有调用行为不变）。
    func applyCoreCapabilityAdaptationToLaunch(
        _ launch: CoreLaunchConfig, binaryURL: URL? = nil) -> CoreLaunchConfig
    {
        let capabilityBinary = binaryURL ?? self.workingDirectoryManager.managedMihomoBinaryURL
        guard let record = self.coreCapabilityStore.record(forBinaryAt: capabilityBinary),
              !record.supportsSmartGroups,
              let raw = try? String(
                  contentsOfFile: launch.path,
                  encoding: .utf8) else { return launch }

        switch SmartGroupAdapter.adapt(raw) {
        case .notNeeded:
            return launch
        case let .unable(reason):
            self.appendLog(
                level: "warning",
                message: self.tr("log.core_capability.adaptation_skipped", reason))
            return launch
        case let .adapted(result):
            let target: URL
            do {
                target = try self.writeCapabilityAdaptedProduct(result, forOriginal: launch.path)
            } catch {
                self.appendLog(
                    level: "error",
                    message: self.tr("log.core_capability.product_write_failed", "\(error)"))
                return launch
            }
            self.announceSmartGroupDegradation(result)
            var derived = launch
            derived.path = target.path
            derived.isCapabilityAdapted = true
            return derived
        }
    }

    private func writeCapabilityAdaptedProduct(
        _ result: SmartGroupAdaptation, forOriginal path: String) throws -> URL
    {
        let stateDirectory = self.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(stateDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = "runtime-adapted-\(URL(fileURLWithPath: path).lastPathComponent)"
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            directory.appendingPathComponent(name, isDirectory: false))
        try Data(result.yaml.utf8).write(to: target, options: .atomic)
        return target
    }

    /// 被降级时在日志与面板各提示一次「当前内核不支持 smart 策略组，已按 url-test 运行」。
    private func announceSmartGroupDegradation(_ result: SmartGroupAdaptation) {
        let message = self.tr("log.core_capability.smart_degraded", result.degradedGroupNames.count)
        self.appendLog(level: "warning", message: message)
        if !result.droppedFieldNames.isEmpty {
            self.appendLog(
                level: "warning",
                message: self.tr(
                    "log.core_capability.smart_fields_dropped",
                    result.droppedFieldNames.joined(separator: ", ")))
        }
        self.statusItemBanner = StatusItemBanner(
            symbolName: "exclamationmark.triangle.fill",
            title: self.tr("app.core_capability.banner.title"),
            primaryDetail: message,
            secondaryDetail: nil)
    }

    /// 件B2：把当前托管内核记录为「不支持 smart」；尚无记录时补写，已有记录沿用不重复写。
    @discardableResult
    func noteSmartGroupsUnsupportedByCurrentCore() -> Bool {
        self.coreCapabilityStore.recordSmartGroupsUnsupported(
            binaryURL: self.workingDirectoryManager.managedMihomoBinaryURL,
            version: nil)
    }

    /// 件B 事务：把指定二进制（候选内核）记录为「不支持 smart」。写入失败显式返回
    /// false——事务不得假定已写成功（未能保证重启一致时不提交）。
    @discardableResult
    func noteSmartGroupsUnsupported(binaryURL: URL, version: String?) -> Bool {
        self.coreCapabilityStore.recordSmartGroupsUnsupported(binaryURL: binaryURL, version: version)
    }

    /// 件B2 原始配置校验点：失败可归因 smart（无论是否已有记录）时记录「不支持」并
    /// 继续走合成链——由链尾降级、合成产物校验把关；返回 false 表示不可归因，按原路径抛出。
    func shouldContinueLaunchAfterCandidateValidationFailure(_ error: Error) -> Bool {
        guard CoreCapabilityAttribution.isSmartUnsupportedFailure(self.coreErrorMessage(error)) else {
            return false
        }
        self.noteSmartGroupsUnsupportedByCurrentCore()
        return true
    }

    /// 件B2 合成产物校验点（启动 / 重启两路径共用）：先静默校验；失败且可归因 smart 时
    /// （无论是否已有记录）记录「不支持」、重新合成（链尾按记录降级）并再校验一次。
    /// 重试成功不产生任何失败告警与错误日志；重试仍失败（或不可归因）才走
    /// validateCoreLaunchConfig 的原有失败副作用。只重试一次。返回校验通过的最终
    /// launch；失败返回 nil；合成错误原样上抛。
    func prepareValidatedCoreLaunchConfig(
        configPath: String,
        skipProcessOverrides: Bool = false) async throws -> CoreLaunchConfig?
    {
        let launch = try self.prepareCoreLaunchConfig(
            configPath: configPath, skipProcessOverrides: skipProcessOverrides)
        guard let details = await self.configValidationFailureDetails(
            configPath: launch.path, workingDirectory: launch.workingDirectory)
        else { return launch }

        guard CoreCapabilityAttribution.isSmartUnsupportedFailure(details) else {
            _ = await self.validateCoreLaunchConfig(launch, details: details)
            return nil
        }

        self.noteSmartGroupsUnsupportedByCurrentCore()
        let retryLaunch = try self.prepareCoreLaunchConfig(
            configPath: configPath, skipProcessOverrides: skipProcessOverrides)
        guard let retryDetails = await self.configValidationFailureDetails(
            configPath: retryLaunch.path, workingDirectory: retryLaunch.workingDirectory)
        else { return retryLaunch }
        _ = await self.validateCoreLaunchConfig(retryLaunch, details: retryDetails)
        return nil
    }

    /// 件H：账本启用且有生效记录时，把当前 launch 配置合成进程覆写产物（state/runtime/）。
    /// 与规则覆写产物同目录，文件名以 `runtime-process-` 前缀区分。
    func applyProcessOverridesToLaunch(_ launch: CoreLaunchConfig, skip: Bool = false) throws -> CoreLaunchConfig {
        guard !self.isRemoteTarget, !skip else { return launch }
        let book = try self.processStorage.read()
        guard book.enabled, book.records.contains(where: \.enabled) else { return launch }
        let source = try String(contentsOfFile: launch.path, encoding: .utf8)
        let merged = try ProcessSource(source).merge(book, dynamic: self.processCatalog?.available ?? [])
        guard let output = merged.yaml.isEmpty ? nil : merged, !merged.rules.isEmpty, output.yaml != source
        else { return launch }

        let stateDirectory = self.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(stateDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = "runtime-process-\(URL(fileURLWithPath: launch.path).lastPathComponent)"
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            directory.appendingPathComponent(name, isDirectory: false))
        try Data(output.yaml.utf8).write(to: target, options: .atomic)
        var derived = launch
        derived.path = target.path
        derived.isProcessOverridden = true
        return derived
    }

    /// details 传入已取得的校验失败详情（件B2 自愈链复用同一次 mihomo -t 的输出，
    /// 不重复跑校验）；缺省时自行执行校验。
    func validateCoreLaunchConfig(_ launch: CoreLaunchConfig, details: String? = nil) async -> Bool {
        let failureDetails: String? = if let details {
            details
        } else {
            await self.configValidationFailureDetails(
                configPath: launch.path,
                workingDirectory: launch.workingDirectory)
        }
        guard let failureDetails else {
            return true
        }

        if launch.isOverridden {
            self.markRuleOverrideFailed(failureDetails)
        }
        if launch.isMergePipelined {
            // mihomo -t 对合并产物的报错（悬空引用 / 非法字段），归因到合并管道。
            self.markSubscriptionMergeFailed(failureDetails)
        }
        await self.handleConfigValidationFailure(configPath: launch.path, details: failureDetails)
        return false
    }

    func markRuleOverrideApplied(_ launch: CoreLaunchConfig) {
        guard !self.isRemoteTarget else { return }
        self.ruleOverrideStore.lastContent = launch.overrideContent
        guard let counts = launch.overrideContent?.counts else {
            self.ruleOverrideStore.status = nil
            return
        }
        guard !counts.isEmpty else {
            self.ruleOverrideStore.status = .empty
            return
        }
        let configName = URL(fileURLWithPath: launch.path).lastPathComponent
        self.ruleOverrideStore.status = .applied(configName: configName, at: Date())
        let message = self.tr(
            "log.rule_override.applied",
            configName,
            counts.prepend,
            counts.append,
            counts.ruleProviders)
        self.appendLog(level: "info", message: message)
    }

    /// `PUT /configs` 重载所选配置（统一提交点入口，0.2 收口）：所有本地重载入口经此。
    /// 完整合成（订阅合并 → 规则覆写 → 进程覆写 → 企业代理 → 能力适配）后按内容提交
    /// 并做生效核对；覆写生效时推送生成后的内容而不是路径：配置目录可以由用户自选，
    /// 那时 state/runtime/ 不在 mihomo 的 -d 之下，按路径加载会被拒绝。
    @discardableResult
    func putSelectedConfig(configPath: String) async throws -> ConfigSubmitOutcome {
        let launch = try self.prepareCoreLaunchConfig(configPath: configPath)
        do {
            let outcome = try await self.submitCoreLaunchConfig(
                launch,
                client: self.clientOrThrow(),
                sourceConfigPath: configPath)
            if case .applied = outcome {
                self.markRuleOverrideApplied(launch)
            }
            return outcome
        } catch {
            // 0.7.1：过期请求（身份不符抛 CancellationError）不得改覆写状态。
            if !(error is CancellationError), launch.isOverridden {
                self.markRuleOverrideFailed(error.localizedDescription)
            }
            throw error
        }
    }

    /// 统一提交点（0.2/0.7）：所有本地 `PUT /configs` 都经此提交，生成物按内容提交。
    /// 提交前捕获 0.7.1 身份并在每次异步写入前与返回后核对，过期抛 CancellationError；
    /// 工作目录与启动时一致（0.7.3，一律从源配置推算）。提交成功后读回运行配置：
    /// 指纹与提交产物一致才确认（0.7.4）；进程覆写参与时按启动链同口径 /rules 读回
    /// 核验，失败作废指纹并提示。请求超时按结果不明处理：先核对代次，再查运行内容
    /// 能否证实已生效（进程覆写产物经 /rules 读回证实），无法证明即返回 unverified。
    /// recordsRunningLaunch 置 false 时不写运行记录，由调用方在事务真正提交成功后
    /// 显式记录（I-2：回退需要未被本次提交覆盖的旧记录）；verifiesProcessRules
    /// 置 false 时跳过本层的 /rules 核验，由调用方事务承接同内容核验（M-3 去重）。
    @discardableResult
    func submitCoreLaunchConfig(
        _ launch: CoreLaunchConfig,
        client: MihomoAPIService,
        sourceConfigPath: String? = nil,
        content: String? = nil,
        recordsRunningLaunch: Bool = true,
        verifiesProcessRules: Bool = true) async throws -> ConfigSubmitOutcome
    {
        // 远程机器重载自己的配置（RemoteCoreAction），绝不传本机产物。
        guard !self.isRemoteTarget else { throw CancellationError() }
        // 件L L1：本地提交会使内核侧选择复位（重载／重启／切配置），提交开始前
        // 重建选择会话基线——旧基线与新快照的差异不得被识别为外部改选。
        // 重载经此入口；重启／切配置经 clearProxyPresentation（Polling）同口径。
        self.noteProxySelectionSessionChanged()
        let resolvedSourcePath = sourceConfigPath ?? self.configService.selectedConfig?.path
        self.configSubmitSequence += 1
        // v1.5 件O O4：配置提交后出口检测结果过期，仅静态提示，不做后台重查。
        self.noteExitRegionRouteInvalidation()
        let identity = self.captureConfigCommitIdentity(client: client, sourceConfigPath: resolvedSourcePath)

        let payload: String? = if let content {
            content
        } else {
            launch.isGenerated ? try String(contentsOfFile: launch.path, encoding: .utf8) : nil
        }
        try self.assertWorkingDirectoryConsistency(launch, sourceConfigPath: resolvedSourcePath)

        self.ruleOverrideStore.applyingContent = launch.overrideContent
        defer { self.ruleOverrideStore.applyingContent = nil }

        // M-3：超时证实经发布版 /rules 读回（核验＋发布一次完成），证实后跳过
        // 成功路径的同内容重复读回。
        var processRulesConfirmed = false
        do {
            try self.throwIfConfigCommitStale(identity)
            try await client.requestNoResponse(.putConfigs(force: false, path: launch.path, payload: payload))
        } catch {
            guard MihomoAPIService.shouldRetry(error: error) else { throw error }
            // 超时／丢响应：结果不明。先核对代次，再以运行内容判定成败；
            // 只有进程覆写产物能经 /rules 读回证实，其余无法证明即按结果不明返回。
            if Task.isCancelled || self.isConfigCommitStale(identity) { throw CancellationError() }
            let reason = self.coreErrorMessage(error)
            var verifiedByReadback = false
            if launch.isProcessOverridden, let yaml = payload {
                if await (try? self.confirmProcessRules(yaml)) != nil {
                    verifiedByReadback = true
                    processRulesConfirmed = true
                }
            }
            guard verifiedByReadback else {
                self.invalidateRuntimeFingerprintAfterSubmit()
                self.appendLog(level: "warning", message: self.tr("log.config.reload_unverified", reason))
                return .unverified(reason: reason)
            }
        }

        if Task.isCancelled || self.isConfigCommitStale(identity) { throw CancellationError() }

        // 生效核对（0.7.4）：读回运行配置；失败按结果不明处理（指纹作废）。
        do {
            try await self.readBackRunningConfigAfterReload(client: client)
        } catch {
            if Task.isCancelled || self.isConfigCommitStale(identity) { throw CancellationError() }
            self.invalidateRuntimeFingerprintAfterSubmit()
            let reason = self.coreErrorMessage(error)
            self.appendLog(level: "warning", message: self.tr("log.config.reload_unverified", reason))
            return .unverified(reason: reason)
        }
        if Task.isCancelled || self.isConfigCommitStale(identity) { throw CancellationError() }

        // 件H D1 两段式第二段（与启动链同口径）：先确认指纹，账本参与时 /rules 读回 fail-closed。
        // verifiesProcessRules 置 false 时由调用方事务承接同内容核验（进程保存路径），
        // 核验职责不缺位；超时证实已读过时不再重复读。
        self.confirmRuntimeFingerprintForSubmittedLaunch(launch, content: payload)
        if !processRulesConfirmed, verifiesProcessRules, launch.isProcessOverridden, let yaml = payload {
            do {
                try await self.confirmProcessRules(yaml)
            } catch {
                self.appendLog(level: "error", message: self.tr("process.unverified"))
                self.invalidateRuntimeFingerprintAfterSubmit()
                throw error
            }
        }
        if Task.isCancelled || self.isConfigCommitStale(identity) { throw CancellationError() }
        // recordsRunningLaunch 置 false 时由调用方在事务真正提交成功后显式记录
        // （I-2：避免提交点先行覆盖旧运行记录，回退需要旧产物）。
        if recordsRunningLaunch {
            self.recordRunningLaunch(launch: launch, sourcePath: resolvedSourcePath, content: payload)
        }
        return .applied
    }

    private func markRuleOverrideFailed(_ message: String) {
        self.ruleOverrideStore.status = .failed(message: message, at: Date())
        self.appendLog(level: "error", message: self.tr("log.rule_override.failed", message))
    }

    // MARK: - User actions

    func setRuleOverrideEnabled(_ enabled: Bool) async {
        guard self.ruleOverrideStore.isEnabled != enabled else { return }
        self.ruleOverrideStore.isEnabled = enabled
        await self.applyRuleOverridesIfRunning(force: true)
    }

    /// 核心在本机运行时重载配置让覆写生效；没运行时只刷新条数，下次启动再生成。
    func applyRuleOverridesIfRunning(force: Bool = false, afterWake: Bool = false) async {
        self.refreshRuleOverrideCounts()
        guard !self.isRemoteTarget, self.processManager.isRunning,
              force || self.ruleOverrideStore.isEnabled else { return }
        // 启动 / 重启本身会重新生成运行时配置，这时再 PUT 只会和它抢。
        guard !self.isCoreActionProcessing else { return }
        // 重载进行中又保存了一次：记下来，等这一轮结束再补一次，而不是丢掉这次修改。
        guard !self.ruleOverrideStore.isApplying else {
            self.ruleOverrideStore.needsReapply = true
            return
        }

        self.ruleOverrideStore.isApplying = true
        defer { self.ruleOverrideStore.isApplying = false }
        repeat {
            self.ruleOverrideStore.needsReapply = false
            if afterWake, self.ruleOverrideStore.isEnabled {
                await self.reloadRuleOverridesAfterWake()
            } else {
                await self.reloadConfig()
            }
        } while self.ruleOverrideStore.needsReapply && !Task.isCancelled && !self.isRemoteTarget
            && self.processManager.isRunning && !self.isCoreActionProcessing
    }

    func refreshRuleOverrideCounts() {
        do {
            let content = try self.ruleOverrideService.loadContent()
            self.ruleOverrideStore.counts = content.counts
        } catch {
            self.markRuleOverrideFailed(error.localizedDescription)
        }
    }

    // MARK: - In-panel editor

    func toggleRuleOverrideEditor(_ file: RuleOverrideFile) {
        let store = self.ruleOverrideStore
        guard store.expandedFile != file else {
            store.expandedFile = nil
            return
        }
        if store.drafts[file] == nil {
            do {
                let text = try self.ruleOverrideService.editableText(for: file)
                store.savedTexts[file] = text
                store.drafts[file] = text
            } catch {
                self.markRuleOverrideFailed(error.localizedDescription)
                return
            }
        }
        store.expandedFile = file
    }

    func saveRuleOverrideDraft(_ file: RuleOverrideFile) async {
        let store = self.ruleOverrideStore
        guard let draft = store.drafts[file], store.isDirty(file) else { return }
        do {
            try self.ruleOverrideService.write(draft, to: file)
        } catch {
            self.markRuleOverrideFailed(error.localizedDescription)
            return
        }
        store.savedTexts[file] = draft
        // 文件监控随后也会触发，但那时内容已与 lastContent 相同，不会重复重载。
        await self.applyRuleOverridesIfRunning()
    }

    func revertRuleOverrideDraft(_ file: RuleOverrideFile) {
        let store = self.ruleOverrideStore
        store.drafts[file] = store.savedTexts[file]
    }

    /// 文件在面板外被改动时，把没有未保存修改的草稿同步成磁盘上的新内容；有修改的草稿保持不动。
    private func syncRuleOverrideDraftsFromDisk() {
        let store = self.ruleOverrideStore
        for file in RuleOverrideFile.allCases where store.drafts[file] != nil {
            guard let text = try? self.ruleOverrideService.editableText(for: file) else { continue }
            let wasDirty = store.isDirty(file)
            store.savedTexts[file] = text
            if !wasDirty {
                store.drafts[file] = text
            }
        }
    }

    func showRuleOverrideDirectoryInFinder() {
        let service = self.ruleOverrideService
        do {
            try service.ensureOverridesDirectory()
            if !NSWorkspace.shared.open(service.overridesDirectoryURL) {
                throw CocoaError(.fileNoSuchFile)
            }
        } catch {
            let path = service.overridesDirectoryURL.path
            self.appendLog(
                level: "error",
                message: self.tr("log.rule_override.open_failed", path, error.localizedDescription))
        }
    }

    // MARK: - File monitoring

    func startRuleOverrideMonitoringIfNeeded() {
        guard self.ruleOverrideStore.monitor == nil else { return }
        let service = self.ruleOverrideService
        do {
            try service.ensureOverridesDirectory()
        } catch {
            self.appendLog(level: "error", message: self.tr("log.rule_override.failed", error.localizedDescription))
            return
        }

        self.refreshRuleOverrideCounts()
        self.ruleOverrideStore.monitor = RuleOverrideDirectoryMonitor(
            directoryURL: service.overridesDirectoryURL,
            fileURLs: RuleOverrideFile.allCases.map(service.url(for:)))
        { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleRuleOverrideRefresh()
            }
        }
    }

    private func scheduleRuleOverrideRefresh() {
        self.ruleOverrideStore.debounceTask?.cancel()
        self.ruleOverrideStore.debounceTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 350_000_000)
            } catch {
                return
            }
            await self?.handleRuleOverrideFilesChanged()
        }
    }

    private func handleRuleOverrideFilesChanged() async {
        self.syncRuleOverrideDraftsFromDisk()
        let content: RuleOverrideContent
        do {
            content = try self.ruleOverrideService.loadContent()
        } catch {
            self.markRuleOverrideFailed(error.localizedDescription)
            return
        }
        // 只动了注释、属性或保存了相同内容时不重载。
        guard content != (self.ruleOverrideStore.applyingContent ?? self.ruleOverrideStore.lastContent) else { return }
        await self.applyRuleOverridesIfRunning()
    }

    // MARK: - System wake

    func scheduleRuleOverrideRecoveryAfterWake() {
        let store = self.ruleOverrideStore
        guard !self.isRemoteTarget, store.isEnabled, store.wakeRecoveryTask == nil else { return }
        store.wakeRecoveryTask = Task { [weak self] in
            defer { self?.ruleOverrideStore.wakeRecoveryTask = nil }
            for _ in 0..<60 {
                guard await (try? Task.sleep(for: .milliseconds(500))) != nil, let self, !self.isRemoteTarget,
                      self.ruleOverrideStore.isEnabled else { return }
                if self.isCoreActionProcessing || self.shouldResumeCoreAfterNetworkRecovery {
                    continue
                }
                guard self.processManager.isRunning else { return }
                if self.ruleOverrideStore.isApplying || self.isTunSyncing || self.settingsSyncingKey != nil
                    || self.networkReachabilityStatus == .offline
                {
                    continue
                }
                await self.applyRuleOverridesIfRunning(afterWake: true)
                return
            }
        }
    }

    private func reloadRuleOverridesAfterWake() async {
        // 评审 M2：升级在途判定前置——切换窗口（内核已停／内核操作中）等其他
        // 前置 guard 挡掉时也并入待办（0.2 自动事件按配置身份合并），
        // 由升级收尾重算（合成链按当时覆写内容重新生成）。
        if self.isCoreUpgradeInFlight {
            self.deferConfigReloadDuringUpgradeTransaction()
            return
        }
        // M-6：提交身份核对客户端实例（apiClient 重建即过期），改经当前客户端
        // 提交而不是自建实例；唤醒场景内核在跑、客户端应可用。
        guard self.ruleOverrideStore.lastContent?.counts.isEmpty == false
            || !self.ruleOverrideStore.counts.isEmpty,
            let configPath = await self.resolveSelectedConfigPath(),
            let client = try? self.clientOrThrow(),
            !self.isRemoteTarget, self.processManager.isRunning, !self.isCoreActionProcessing
        else { return }

        let coreStatus = self.processManager.status
        var settingsPatch: [String: JSONValue]?
        var shouldRestoreSettings = false

        func isSameLocalCore() -> Bool {
            !Task.isCancelled && !self.isRemoteTarget && !self.isCoreActionProcessing
                && self.processManager.isRunning && self.processManager.status == coreStatus
                && self.configService.selectedConfig?.path == configPath
        }

        // 单轮提交：返回是否确认生效；结果不明时末轮按失败口径提示并返回 false。
        func submitForWake(_ launch: CoreLaunchConfig, attempt: Int) async throws -> Bool {
            do {
                let outcome = try await self.submitCoreLaunchConfig(
                    launch,
                    client: client,
                    sourceConfigPath: configPath)
                shouldRestoreSettings = true
                if case .applied = outcome { return true }
                if case let .unverified(reason) = outcome, attempt >= 3 {
                    self.markRuleOverrideFailed(reason)
                }
            } catch {
                // A lost response can mean the core already accepted the reload.
                shouldRestoreSettings = shouldRestoreSettings || MihomoAPIService.shouldRetry(error: error)
                throw error
            }
            return false
        }

        for attempt in 1...3 {
            guard isSameLocalCore(), self.ruleOverrideStore.isEnabled else { break }
            do {
                if settingsPatch == nil {
                    let config: ConfigSnapshot = try await client.request(.getConfigs)
                    guard let body = await self.editableSettingsOverlayBody(
                        EditableSettingsSnapshot(config: config),
                        tunStack: config.tun?.stack)
                    else { return }
                    settingsPatch = body.mapValues(\.jsonValue)
                }
                guard isSameLocalCore(), self.ruleOverrideStore.isEnabled else { break }
                let launch = try self.prepareCoreLaunchConfig(configPath: configPath)
                let applied = try await submitForWake(launch, attempt: attempt)
                guard isSameLocalCore() else { return }
                if applied {
                    self.markRuleOverrideApplied(launch)
                    break
                }
                // 结果不明（attempt < 3）：提交内容幂等，按原超时口径整轮重试。
                guard await (try? Task.sleep(for: .seconds(1))) != nil else { return }
            } catch {
                guard isSameLocalCore() else { return }
                guard attempt < 3, MihomoAPIService.shouldRetry(error: error) else {
                    self.markRuleOverrideFailed(error.localizedDescription)
                    break
                }
                guard await (try? Task.sleep(for: .seconds(1))) != nil else { return }
            }
        }

        guard shouldRestoreSettings, let settingsPatch else { return }
        // 提交成功后恢复重载前的运行时设置（整轮重试；独立嵌套函数控制主函数复杂度）。
        func restoreSettingsPatch() async {
            for attempt in 1...3 {
                guard isSameLocalCore() else { return }
                do {
                    try await client.requestNoResponse(.patchConfigs(body: settingsPatch))
                    return
                } catch {
                    guard isSameLocalCore() else { return }
                    guard attempt < 3, MihomoAPIService.shouldRetry(error: error) else {
                        self.appendLog(
                            level: "error",
                            message: self.tr(
                                "log.action.failed",
                                self.tr("log.action_name.reload_config"),
                                error.localizedDescription))
                        return
                    }
                    guard await (try? Task.sleep(for: .seconds(1))) != nil else { return }
                }
            }
        }
        await restoreSettingsPatch()
    }
}
