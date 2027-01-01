import Foundation

/// 件H（mh567 3ec72ab9 移植）：provider 节点可用性目录。
struct ProcessCatalog: Equatable, Sendable {
    let path: String
    let version: String
    let available: Set<ProcessTarget>
    let unavailable: Set<String>
}

@MainActor
extension AppViewModel {
    func scheduleProcessProviderMonitor() {
        self.processProviderMonitor?.cancel()
        self.processProviderMonitor = nil
        guard self.processBook.enabled, self.processBook.records.contains(where: \.enabled),
              let yaml = self.currentConfigYAML(), yaml.contains("proxy-providers") else { return }
        let version = self.processSourceVersion
        let path = self.configService.selectedConfig?.path
        self.processProviderMonitor = Task { [weak self] in
            var delay = 2
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                guard let self, self.processSourceVersion == version,
                      self.configService.selectedConfig?.path == path else { return }
                if !self.isPanelPresented { await self.refreshProcessProviders() }
                delay = min(delay * 2, 60)
            }
        }
    }

    func currentProcessConnections() async throws -> [ConnectionSummary] {
        guard !self.isRemoteTarget, self.isRuntimeRunning, let client = self.apiClient else {
            throw ProcessIssue.stale
        }
        let snapshot: ConnectionsSnapshot = try await client.request(.connections(interval: nil))
        guard client === self.apiClient, !self.isRemoteTarget, self.isRuntimeRunning else {
            throw ProcessIssue.stale
        }
        return snapshot.connections
    }

    func refreshProcessProviders() async {
        await self.refreshProcessProviders {
            let client = try self.clientOrThrow()
            async let providers: ProviderSummary = client.request(.proxyProviders)
            async let groups: ProxyGroupsResponse = client.request(.proxies)
            return try await (providers, groups)
        }
    }

    func refreshProcessProviders(
        fetch: () async throws -> (ProviderSummary, ProxyGroupsResponse),
        validate: (@MainActor (String) async throws -> Void)? = nil) async
    {
        guard !self.isRemoteTarget else { return }
        // 评审 I1：升级互斥这一原因并入待办（设计稿 0.2 表——该入口的重载共用
        // 提交点，由升级收尾重算）；其他 busy 成分保持现状静默跳过。
        if self.isCoreUpgradeInFlight {
            self.deferConfigReloadDuringUpgradeTransaction()
            return
        }
        guard !self.isProcessMutationBusy,
              let yaml = self.currentConfigYAML(), yaml.contains("proxy-providers"),
              let path = self.configService.selectedConfig?.path
        else { return }
        let version = self.processSourceVersion.uuidString
        let request = UUID()
        self.processProviderRequest = request
        let book = self.processBook
        let client = self.apiClient
        func current() -> Bool {
            let valid = !Task.isCancelled && !self.isRemoteTarget && self.processProviderRequest == request
                && self.processBook == book && !self.isProcessMutationBusy && self.apiClient === client
            if !valid, self.isCoreUpgradeInFlight {
                // 复审观察 1：整轮被升级在途挡下（含取数挂起期间翻转的竞态窗口，
                // current() 在 fetch 后第一个 await 返回点即拦）时并入待办——与
                // 入口、重载闭包内两处拦截同口径，不再静默放弃整轮。
                self.deferConfigReloadDuringUpgradeTransaction()
            }
            return valid
        }
        do {
            let (summary, proxies) = try await fetch()
            guard current() else { return }
            let source = try await Task.detached { try ProcessSource(yaml) }.value
            guard !source.providerNames.isEmpty else { return }
            var names = Set<String>()
            for name in source.providerNames {
                guard let nodes = summary.providers[name]?.proxies else { throw ProcessIssue.unverified }
                names.formUnion(nodes.map(\.name))
            }
            let staticNames = Set(source.targets.map(\.name))
            names.subtract(staticNames)
            let referenced = Set(book.records.compactMap { entry -> String? in
                guard book.enabled, entry.enabled, entry.target?.kind == .node else { return nil }
                return entry.target?.name
            }).subtracting(staticNames)
            guard referenced.subtracting(names).isDisjoint(with: proxies.proxies.keys) else {
                throw ProcessIssue.unverified
            }
            let context = ProviderProbeContext(path: path, yaml: yaml, referenced: referenced)
            guard let supported = try await self.probeSupportedProviders(
                names: names,
                proxies: proxies,
                context: context,
                validate: validate,
                current: current)
            else { return }
            let catalog = ProcessCatalog(
                path: path,
                version: version,
                available: supported,
                unavailable: names.subtracting(supported.map(\.name)))
            let changed = try await Task.detached {
                let expected = try source.merge(book, dynamic: supported)
                return try expected.rules != ProcessSource(yaml).rules
            }.value
            guard current(), self.currentConfigYAML() == yaml else { return }
            self.processCatalog = catalog
            if self.processSession?.path == path, self.processSession?.source.yaml == yaml,
               self.processSession?.catalog != catalog
            {
                self.processSession?.catalog = catalog
            }
            if !changed { self.processReload.reset() }
            guard changed, book.enabled, book.records.contains(where: \.enabled) else { return }
            // 评审 I1（闭包提取为嵌套函数控制复杂度）：升级互斥这一原因单独
            // 并入待办（设计稿 0.2 表——该重载共用提交点，由升级收尾重算）；
            // 其他 busy 成分保持现状静默跳过。
            func performReload() async -> ConfigApplicationOutcome {
                guard self.processProviderRequest == request, self.processBook == book,
                      self.currentConfigYAML() == yaml
                else { return .skipped }
                if self.isCoreUpgradeInFlight {
                    self.deferConfigReloadDuringUpgradeTransaction()
                    return .skipped
                }
                guard !self.isProcessMutationBusy else { return .skipped }
                do {
                    try await self.putSelectedConfig(configPath: path)
                    return .applied
                } catch {
                    return .failed
                }
            }
            let result = await self.processReload.run(catalog) {
                await performReload()
            }
            if result == .failed { self.processMessage = self.tr("process.failed") }
        } catch {
            guard current() else { return }
            self.processCatalog = nil
            self.processSession?.catalog = nil
        }
    }

    private struct ProviderProbeContext {
        let path: String
        let yaml: String
        let referenced: Set<String>
    }

    /// 逐节点核验账本可引用的 provider 节点；`current` 判否（过期）返回 nil 中止整轮。
    private func probeSupportedProviders(
        names: Set<String>,
        proxies: ProxyGroupsResponse,
        context: ProviderProbeContext,
        validate: (@MainActor (String) async throws -> Void)?,
        current: () -> Bool) async throws -> Set<ProcessTarget>?
    {
        var supported = Set<ProcessTarget>()
        for name in names.sorted() {
            guard current() else { return nil }
            guard !name.isEmpty, !name.contains(","), !name.contains(where: \.isNewline) else { continue }
            let proxy = proxies.proxies[name]
            let listed = proxy?.name == name && proxy?.all.isEmpty == true
            guard listed || context.referenced.contains(name) else { continue }
            let target = ProcessTarget(.node, name)
            let probe = ProcessEntry(key: ProcessKey(.name, "ClashBarProviderCheck"), target: target)
            let candidate = try await Task.detached {
                try ProcessCandidate(
                    path: context.path,
                    source: context.yaml,
                    book: ProcessBook(enabled: true, records: [probe]),
                    dynamic: [target])
            }.value
            defer { candidate.cleanup() }
            guard let file = candidate.file, current() else { return nil }
            do {
                if let validate {
                    try await validate(file.path)
                } else {
                    try await self.processManager.validateConfigAsync(configPath: file.path, workingDirectory: nil)
                }
                guard listed else { throw ProcessIssue.unverified }
                supported.insert(target)
            } catch let MihomoConfigValidationError.failed(_, details)
                where details.contains("proxy [\(name)] not found")
            {
                continue
            }
        }
        return supported
    }
}

@MainActor
final class ProcessReloadCoordinator {
    private(set) var inFlight: Task<ConfigApplicationOutcome, Never>?
    private var catalog: ProcessCatalog?
    private var failures = 0
    private var retryAfter: TimeInterval = 0

    func reset() {
        self.catalog = nil
        self.failures = 0
        self.retryAfter = 0
    }

    func run(
        _ target: ProcessCatalog,
        now: @autoclosure () -> TimeInterval = ProcessInfo.processInfo.systemUptime,
        operation: @escaping @MainActor () async -> ConfigApplicationOutcome) async -> ConfigApplicationOutcome
    {
        guard !Task.isCancelled, self.inFlight == nil else { return .skipped }
        if self.catalog != target { self.reset() }
        guard now() >= self.retryAfter else { return .skipped }
        self.catalog = target
        let task = Task { await operation() }
        self.inFlight = task
        defer { self.inFlight = nil }
        let result = await task.value
        if result == .applied {
            self.reset()
        } else if result != .skipped, self.catalog == target {
            self.failures += 1
            self.retryAfter = now() + (self.failures > 3 ? 300 : Double(1 << self.failures))
            if self.failures > 3 { self.failures = 0 }
        }
        return result
    }
}
