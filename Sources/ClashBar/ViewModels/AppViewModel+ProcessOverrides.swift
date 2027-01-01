import Foundation

/// 件H（mh567 3ec72ab9 移植）：进程覆写运行态事务的恢复快照。
struct ProcessRouteRecovery: Equatable {
    let path: String
    let identity: String?
    let status: CoreLifecycleStatus
    let controller: String
    let version: String?
    let route: ProcessRoute
}

/// 账本编辑会话。identity 用所选配置名（本仓无上游的 activeConfigOverrideID 订阅覆写标识）。
struct ProcessSession: Sendable {
    let identity: String
    let path: String
    let source: ProcessSource
    var draft: ProcessBook
    var reviewRequired = false
    var catalog: ProcessCatalog?
    var targets: [ProcessTarget] {
        self.source.targets + (self.catalog?.available.sorted { $0.name < $1.name } ?? [])
    }

    var missingPaths: Set<String> = []

    func isOutdated(comparedTo book: ProcessBook) -> Bool { self.draft.revision != book.revision }

    var needsProviderCheck: Bool {
        self.source.providers && self.draft.enabled && self.draft.records.contains { entry in
            guard entry.enabled, let target = entry.target, target.kind == .node else { return false }
            return !self.source.targets.contains(target)
        }
    }

    var invalid: Set<UUID> {
        let targets = Set(self.targets)
        let originals = Set(self.source.items.map(\.key))
        return Set(self.draft.records.compactMap { entry in
            if self.catalog == nil, self.source.providers, entry.target?.kind == .node { return nil }
            let valid = entry.target.map(targets.contains) ?? originals.contains(entry.key)
            return valid ? nil : entry.id
        })
    }
}

@MainActor
extension AppViewModel {
    /// 上游 processMutationBusy 的本仓等价：任何核级变更进行中都不动账本运行态。
    var isProcessMutationBusy: Bool {
        self.isCoreActionProcessing || self.isCoreSettingSyncing || self.isTunSyncing
            || self.isProxySyncing || self.modeSwitchInFlight || self.isCoreUpgradeInFlight
            || self.isGeoUpdateInFlight
    }

    var processSourceKey: String {
        self.isRemoteTarget ? "" : self.selectedConfigName + self.processSourceVersion.uuidString
    }

    func processRoute(_ mode: ConfigPatchValue?) async throws -> ProcessRoute {
        guard !self.isRemoteTarget, let mode, case let .string(value) = mode, CoreMode(rawValue: value) != nil
        else { throw ProcessIssue.unverified }
        let list: ProxyGroupsResponse = try await self.clientOrThrow().request(.proxies)
        guard let global = list.proxies["GLOBAL"]?.now, !global.isEmpty else { throw ProcessIssue.unverified }
        let route = ProcessRoute(mode: mode, global: global, members: list.proxies["GLOBAL"]?.all ?? [])
        let result = try ProcessTransaction.mapRoute?(route) ?? route
        guard result.members.contains(result.global) else { throw ProcessIssue.unverified }
        return result
    }

    func verifyProcessRoute(_ route: ProcessRoute?) async throws {
        guard let route else { return }
        let mode = try await self.fetchRuntimeConfigSnapshot().mode
        let actual = try await self.processRoute(mode.map(ConfigPatchValue.string))
        guard actual.mode == route.mode, route.updatingSource || actual.members == route.members
        else { throw ProcessIssue.unverified }
        guard actual.global != route.global else { return }
        if route.updatingSource, !actual.members.contains(route.global) { return }
        ProcessTransaction.observe?(.reselect)
        // v1.5 件L L1：GLOBAL 恢复改经统一选择写入口（来源＝恢复操作：不新建 user、
        // 不把既有 user 改成 auto），在途登记使外部改选识别不误判本次写入。
        _ = try await self.performProxySelection(group: "GLOBAL", target: route.global, origin: .recovery)
        let currentMode = try await self.fetchRuntimeConfigSnapshot().mode
        let checked = try await self.processRoute(currentMode.map(ConfigPatchValue.string))
        guard checked.mode == route.mode, checked.global == route.global, checked.members == actual.members
        else { throw ProcessIssue.unverified }
    }

    func verifiedProcessRules(_ yaml: String) async throws -> ProcessReadback {
        guard !self.isRemoteTarget else { throw ProcessIssue.stale }
        let live: ProcessReadback = try await self.clientOrThrow().request(.rules)
        let rules = ProcessTransaction.mapRules?(live) ?? live
        try await Task.detached {
            let source = try ProcessSource(yaml)
            try ProcessOutput(yaml: yaml, rules: source.rules, invalid: []).verify(rules)
        }.value
        return rules
    }

    func confirmProcessRules(_ yaml: String) async throws {
        let rules = try await self.verifiedProcessRules(yaml)
        guard self.isRuntimeRunning else { throw ConfigApplicationError.stale }
        self.publishProcessRules(rules)
    }

    func publishProcessRules(_ rules: ProcessReadback) {
        self.rulesCount = rules.rules.count
        self.ruleItems = Array(rules.rules.prefix(RulesSummary.retainedRuleLimit))
    }

    func openProcessSession() async {
        guard !self.processSaving else { return }
        let identity = self.selectedConfigName
        if let old = self.processSession, old.identity != identity {
            if old.draft != self.processBook { self.suspendedProcessDrafts[old.identity] = old }
            self.processSession = nil
        }
        guard !self.isRemoteTarget, let path = self.configService.selectedConfig?.path else { return }
        let store = self.processStorage
        do {
            let (book, source, missing) = try await Task.detached {
                let book = try store.read()
                let source = try ProcessSource(String(contentsOfFile: path, encoding: .utf8))
                let paths = book.records.compactMap(\.path)
                let missing = Set(paths.filter { !FileManager.default.fileExists(atPath: $0) })
                return (book, source, missing)
            }.value
            guard !Task.isCancelled, !self.isRemoteTarget, !self.processSaving,
                  self.configService.selectedConfig?.path == path else { return }
            let cached = self.suspendedProcessDrafts.removeValue(forKey: identity)
            let current = self.processSession ?? cached
            var session = ProcessSession(
                identity: identity,
                path: path,
                source: source,
                draft: book,
                missingPaths: missing)
            if let current, current.draft != self.processBook || cached != nil {
                session.draft = current.draft
                session.reviewRequired = current.reviewRequired || cached != nil || current.source.yaml != source.yaml
            }
            if let catalog = self.processCatalog, catalog.path == path,
               self.runtimeVersionMatches(catalog), self.currentConfigYAML() == source.yaml
            {
                session.catalog = catalog
            }
            self.processBook = book
            self.processSession = session
            self.processMessage = session.draft.revision == book.revision ? nil : self.tr("process.outdated")
            if session.source.providers { await self.refreshProcessProviders() }
        } catch {
            guard !Task.isCancelled, self.configService.selectedConfig?.path == path else { return }
            if let old = self.processSession, old.draft != self.processBook {
                self.suspendedProcessDrafts[old.identity] = old
            }
            self.processSession = nil
            self.processMessage = self.tr(error as? ProcessIssue == .storage ? "process.storage" : "process.source")
        }
    }

    /// 本仓无上游 RuntimeConfigInput.version，目录缓存的时效用 processSourceVersion 代际判定。
    private func runtimeVersionMatches(_ catalog: ProcessCatalog) -> Bool {
        catalog.version == self.processSourceVersion.uuidString
    }

    func currentConfigYAML() -> String? {
        guard let path = self.configService.selectedConfig?.path else { return nil }
        return try? String(contentsOfFile: path, encoding: .utf8)
    }

    func saveProcesses() async -> Bool {
        guard !self.processSaving, !self.isProcessMutationBusy, !self.isRemoteTarget,
              let session = self.processSession, !session.reviewRequired,
              session.identity == self.selectedConfigName, session.draft.revision == self.processBook.revision,
              session.path == self.configService.selectedConfig?.path
        else { return false }
        var dynamic = Set<ProcessTarget>()
        if session.needsProviderCheck, self.isRuntimeRunning {
            guard let catalog = session.catalog, catalog == self.processCatalog, catalog.path == session.path
            else {
                self.processMessage = self.tr("process.awaitCatalog")
                return false
            }
            dynamic = catalog.available
        }
        self.processSaving = true
        self.processMutationGeneration += 1
        defer {
            self.processSaving = false
            self.processMutationGeneration += 1
        }
        let storage = self.processStorage
        let path = session.path
        let yaml = session.source.yaml
        let running = self.isRuntimeRunning
        var transactionRoute: ProcessRoute?
        func check() throws {
            guard !Task.isCancelled, !self.isRemoteTarget, self.configService.selectedConfig?.path == path,
                  session.identity == self.selectedConfigName, self.isRuntimeRunning == running,
                  session.draft == self.processSession?.draft,
                  (try? String(contentsOfFile: path, encoding: .utf8)) == yaml
            else { throw ProcessIssue.stale }
        }
        do {
            try check()
            // 旧账本本就未参与合成时，关闭账本只需落盘，运行核无需动。
            if running, !session.draft.enabled,
               !self.processBook.enabled || !self.processBook.records.contains(where: \.enabled)
            {
                let staged = try await Task.detached { try storage.stage(session.draft) }.value
                defer { staged.cleanup() }
                try check()
                try staged.commit()
                self.processBook = staged.book
                self.processSession?.draft = staged.book
                self.processMessage = self.tr("process.savedDisabled")
                return true
            }
            ProcessTransaction.observe?(.prepare)
            let baseline = try await running ? self.fetchRuntimeConfigSnapshot() : nil
            let route = try await running ? self.processRoute(baseline?.mode.map(ConfigPatchValue.string)) : nil
            transactionRoute = route
            let (pending, candidate) = try await Task.detached {
                let candidate = try ProcessCandidate(
                    path: path,
                    source: yaml,
                    book: session.draft,
                    verify: true,
                    route: route,
                    dynamic: dynamic)
                do {
                    return try (storage.stage(session.draft), candidate)
                } catch {
                    candidate.cleanup()
                    throw error
                }
            }.value
            defer {
                pending.cleanup()
                candidate.cleanup()
            }
            try check()
            if running {
                guard baseline != nil, let route else { throw ProcessIssue.unverified }
                let unchanged = try await Task.detached {
                    try ProcessSource(yaml).rules == candidate.output?.rules
                }.value
                if unchanged {
                    let live: ProcessReadback = try await self.clientOrThrow().request(.rules)
                    guard let output = candidate.output else { throw ProcessIssue.unverified }
                    do {
                        try await Task.detached { try output.verify(live) }.value
                        try await self.verifyProcessRoute(route)
                    } catch ProcessIssue.unverified {
                        self.invalidateProcessSnapshot(live: live, route: route)
                        return false
                    }
                    try check()
                    try pending.commit()
                    self.processBook = pending.book
                    self.processSession?.draft = pending.book
                } else {
                    // T01（0.2 进程规则保存行）：规则有变化时用尚未提交的 draft 账本走
                    // 完整合成链生成最终产物，经统一提交点按内容提交；校验用原配置的
                    // 工作目录（0.7.3），不从产物位置推算。
                    let draftLaunch = try self.prepareDraftProcessLaunchConfig(
                        configPath: path,
                        draft: session.draft,
                        dynamic: dynamic,
                        route: route)
                    // M-1：draft 合成产物是一次性提交件——运行记录按冻结内容回退
                    // （runningLaunch.content），回退不依赖产物文件，事务收尾一律清理。
                    defer { try? FileManager.default.removeItem(at: URL(fileURLWithPath: draftLaunch.launch.path)) }
                    try await self.processManager.validateConfigAsync(
                        configPath: draftLaunch.launch.path,
                        workingDirectory: draftLaunch.launch.workingDirectory
                            ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: path))
                    try check()
                    let client = try self.clientOrThrow()
                    // I-2：进事务前冻结「之前已确认的运行记录」（属于当前源配置时）——
                    // 回退恢复这一份，不依赖可能被本次提交覆盖的 runningLaunch。
                    let previousConfirmedLaunch = self.confirmedRunningLaunchForCurrentSource
                    try await ProcessTransaction.run {
                        // 运行核吃合成产物：生成文件不在 -d 之内，按内容推送而不是路径。
                        // 运行记录与 /rules 核验均由事务承接（I-2／M-3）。
                        _ = try await self.submitCoreLaunchConfig(
                            draftLaunch.launch,
                            client: client,
                            sourceConfigPath: path,
                            content: draftLaunch.content,
                            recordsRunningLaunch: false,
                            verifiesProcessRules: false)
                        ProcessTransaction.observe?(.config)
                        try await self.confirmProcessRules(draftLaunch.content)
                    } commit: {
                        ProcessTransaction.observe?(.commit)
                        try check()
                        try pending.commit()
                        self.processBook = pending.book
                        self.processSession?.draft = pending.book
                        // 运行指纹两段式确认与统一提交点同口径（提交点跳过处在此闭合）。
                        self.confirmRuntimeFingerprintForSubmittedLaunch(
                            draftLaunch.launch,
                            content: draftLaunch.content)
                        // I-2：事务真正提交成功后才记录运行产物——提交结果不明但核验
                        // 与提交都成功时同样算确认（核验已证明新产物生效）。
                        self.recordRunningLaunch(
                            launch: draftLaunch.launch,
                            sourcePath: path,
                            content: draftLaunch.content)
                    } recover: {
                        ProcessTransaction.observe?(.rollback)
                        try await self.recoverProcessSaveToConfirmedLaunch(
                            previousConfirmedLaunch: previousConfirmedLaunch,
                            sourceYAML: yaml)
                        ProcessTransaction.observe?(.restored)
                    }
                }
            } else {
                try pending.commit()
                self.processBook = pending.book
                self.processSession?.draft = pending.book
            }
            self.processReload.reset()
            self.scheduleProcessProviderMonitor()
            self.processMessage = self.tr(running ? "process.confirmed" : "process.pending")
            return true
        } catch {
            self.reportProcessSaveFailure(error, route: transactionRoute)
            return false
        }
    }

    /// T01（0.2 进程规则保存行）：用尚未提交的 draft 账本走完整合成链生成最终产物。
    /// 链序与 prepareCoreLaunchConfig 一致（订阅合并 → 规则覆写 → 进程覆写 → 企业代理 → 件B2）；
    /// 进程环节之前的各环复用 prepareCoreLaunchConfig(skipProcessOverrides: true) 的产物，
    /// 其后的企业代理与 B2 只改 proxies／providers／dns／proxy-groups 节，与进程覆写
    /// 只改的 rules／find-process-mode 节不相交，先后等价——draft 合并叠加其上，
    /// PROCESS-* 规则仍保持最高序位（D2）。产物写独占文件名并即刻捕获内容，
    /// 校验等待期间不被并发重载的同名产物覆盖（0.7.3 冻结输入）。
    func prepareDraftProcessLaunchConfig(
        configPath: String,
        draft: ProcessBook,
        dynamic: Set<ProcessTarget>,
        route: ProcessRoute?) throws -> (launch: CoreLaunchConfig, content: String)
    {
        let base = try self.prepareCoreLaunchConfig(configPath: configPath, skipProcessOverrides: true)
        let source = try String(contentsOfFile: base.path, encoding: .utf8)
        let merged = try ProcessSource(source).merge(draft, dynamic: dynamic)
        guard !merged.rules.isEmpty, merged.yaml != source else {
            // 进入此路径的前提是规则确有变化；合并结果无变化说明用户意图丢失，宁可拒绝。
            throw ProcessIssue.unverified
        }
        let active = draft.enabled && draft.records.contains(where: \.enabled)
        let payload = try route?.payload(merged.yaml, ordinary: !active) ?? merged.yaml

        let stateDirectory = self.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(stateDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = "runtime-process-\(UUID().uuidString)-\(URL(fileURLWithPath: base.path).lastPathComponent)"
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            directory.appendingPathComponent(name, isDirectory: false))
        try Data(payload.utf8).write(to: target, options: .atomic)

        var derived = base
        derived.path = target.path
        derived.isProcessOverridden = true
        return (derived, payload)
    }

    /// I-2：进程保存失败回退——经统一提交点重推进入事务前冻结的旧运行记录，
    /// 不依赖可能已被本次提交覆盖的 runningLaunch；冻结记录不可得（尚未接入或
    /// 归属不符）时保持现有保守行为（推原订阅 YAML）并记录原因，
    /// 不把未经确认的内容当作旧产物。
    private func recoverProcessSaveToConfirmedLaunch(
        previousConfirmedLaunch: RunningLaunchConfig?,
        sourceYAML: String) async throws
    {
        if try await self.submitRunningLaunchRecord(previousConfirmedLaunch) { return }
        self.appendLog(level: "warning", message: self.tr("log.config.restore_source_fallback"))
        try await self.clientOrThrow().requestNoResponse(.putConfigs(force: false, path: "", payload: sourceYAML))
    }

    private func invalidateProcessSnapshot(live: ProcessReadback, route: ProcessRoute) {
        self.publishProcessRules(live)
        self.processMessage = self.tr("process.unverified")
        try? CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
            .invalidateConfigFingerprint(for: self.processManager.status)
        _ = route
    }

    func reportProcessSaveFailure(_ error: Error, route: ProcessRoute? = nil) {
        if error is UnsupportedRule {
            self.processMessage = error.localizedDescription
            return
        }
        let key = switch error as? ProcessIssue {
        case .recovery: "process.unverified"
        case .duplicate: "process.duplicate"
        case .stale: "app.config.apply.stale"
        case .storage: "process.storage"
        case .selection: "process.selection"
        default: "process.failed"
        }
        if error as? ProcessIssue == .stale { self.processSourceVersion = UUID() }
        self.processMessage = self.tr(key)
        _ = route
    }
}
