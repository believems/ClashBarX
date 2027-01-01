import Foundation

@MainActor
extension AppViewModel {
    private struct ProviderRefreshStatusUpdate {
        let phase: ProviderRefreshPhase
        let trigger: ProviderRefreshTrigger?
        let progressDone: Int
        let progressTotal: Int
        let message: String?
        let generation: Int
    }

    func updateRuleProvider(name: String) async {
        await self.runSingleProviderUpdate(
            actionName: tr("log.action_name.update_rule_provider", name),
            operation: {
                try await self.clientOrThrow().requestNoResponse(.updateRuleProvider(name: name))
            })
    }

    func refreshRuleProviders() async {
        guard !isRuleProvidersRefreshing else { return }
        isRuleProvidersRefreshing = true
        defer { isRuleProvidersRefreshing = false }

        do {
            let summary: ProviderSummary = try await self.clientOrThrow().request(.ruleProviders)
            let names = summary.providers.keys.sorted()
            let result = await self.updateProvidersSequential(
                names: names,
                operation: { name in
                    try await self.clientOrThrow().requestNoResponse(.updateRuleProvider(name: name))
                },
                onError: { name, error in
                    tr("log.providers.rule_update_failed", name, error.localizedDescription)
                })
            // v1.5 件O I-4：任一规则订阅更新成功即可能改变站点路由（失败不触发）。
            if !names.isEmpty, result.failed < names.count {
                self.noteExitRegionRouteInvalidation()
            }
        } catch {
            appendLog(level: "error", message: tr("log.providers.fetch_rule_failed", error.localizedDescription))
        }

        await self.refreshProvidersAndRules()
    }

    func updateProxyProvider(name: String) async {
        guard !providerUpdating.contains(name) else { return }
        providerUpdating.insert(name)
        defer { providerUpdating.remove(name) }

        await self.runSingleProviderUpdate(
            actionName: tr("log.action_name.update_proxy_provider", name),
            refreshProxyGroups: true,
            operation: {
                try await self.clientOrThrow().requestNoResponse(.updateProxyProvider(name: name))
            })
    }

    func refreshAllProxyProviders() async {
        guard !isProxyProvidersRefreshing else { return }
        let names = proxyProvidersDetail.keys
            .filter { !providerUpdating.contains($0) }
            .sorted()
        guard !names.isEmpty else { return }

        isProxyProvidersRefreshing = true
        providerUpdating.formUnion(names)
        defer {
            providerUpdating.subtract(names)
            isProxyProvidersRefreshing = false
        }

        let result = await self.updateProvidersSequential(
            names: names,
            operation: { name in
                defer { self.providerUpdating.remove(name) }
                let client = try self.clientOrThrow()
                try await client.requestNoResponse(.updateProxyProvider(name: name))
                await self.reloadProxyProviderDetail(name: name, client: client)
            },
            onError: { name, error in
                tr("log.providers.proxy_update_failed", name, error.localizedDescription)
            })
        // v1.5 件O I-4：任一代理订阅更新成功即可能改变组内节点与 url-test 选择（失败不触发）。
        if result.failed < names.count {
            self.noteExitRegionRouteInvalidation()
        }

        await self.refreshProvidersAndRules()
    }

    /// Pulls one provider's detail so its row (updated time, node count) reflects the update
    /// immediately, without waiting for the full providers/rules refresh.
    private func reloadProxyProviderDetail(name: String, client: MihomoAPIService) async {
        guard let incoming: ProviderDetail = try? await client.request(.proxyProvider(name: name)),
              proxyProvidersDetail[name] != nil
        else { return }
        proxyProvidersDetail[name] = self.mergedProviderDetailPreservingNodes(
            previous: proxyProvidersDetail[name],
            incoming: incoming)
    }

    private func mergedProviderDetailPreservingNodes(
        previous: ProviderDetail?,
        incoming: ProviderDetail) -> ProviderDetail
    {
        let incomingNodes = incoming.proxies
        if let incomingNodes, !incomingNodes.isEmpty {
            return incoming.with(proxies: incomingNodes)
        }
        if let previousNodes = previous?.proxies, !previousNodes.isEmpty {
            return incoming.with(proxies: previousNodes)
        }
        return incoming.with(proxies: incomingNodes)
    }

    private func shouldIncludeProxyProvider(named key: String, detail: ProviderDetail) -> Bool {
        let resolvedName = detail.name.trimmedNonEmpty ?? key
        if resolvedName.caseInsensitiveCompare("default") == .orderedSame {
            return false
        }

        let vehicleType = detail.vehicleType.trimmedOrEmpty
        return vehicleType.caseInsensitiveCompare("Compatible") != .orderedSame
    }

    func enqueueProviderRefresh(trigger: ProviderRefreshTrigger) {
        self.cancelProviderRefresh(reason: "superseded")
        providerRefreshGeneration += 1
        let generation = providerRefreshGeneration
        providerRefreshTask = Task { [weak self] in
            await self?.runProviderRefreshInBackground(trigger: trigger, generation: generation)
        }
    }

    func cancelProviderRefresh(reason: String) {
        guard providerRefreshTask != nil else { return }
        providerRefreshTask?.cancel()
        providerRefreshTask = nil
        let localizedReason = self.providerRefreshCancelReason(reason)
        self.updateProviderRefreshStatus(
            ProviderRefreshStatusUpdate(
                phase: .cancelled,
                trigger: providerRefreshStatus.trigger,
                progressDone: providerRefreshStatus.progressDone,
                progressTotal: providerRefreshStatus.progressTotal,
                message: tr("app.provider_refresh.cancelled_reason", localizedReason),
                generation: providerRefreshGeneration))
    }

    private func runProviderRefreshInBackground(trigger: ProviderRefreshTrigger, generation: Int) async {
        func checkpoint() -> Bool {
            if Task.isCancelled || generation != providerRefreshGeneration {
                self.updateProviderRefreshStatus(
                    ProviderRefreshStatusUpdate(
                        phase: .cancelled,
                        trigger: trigger,
                        progressDone: providerRefreshStatus.progressDone,
                        progressTotal: providerRefreshStatus.progressTotal,
                        message: tr("app.provider_refresh.cancelled"),
                        generation: generation))
                return false
            }
            return true
        }

        guard checkpoint() else { return }

        func fetchProviderSummary(_ endpoint: Endpoint, onError: (Error) -> String) async -> ProviderSummary {
            do {
                let client = try self.clientOrThrow()
                return try await client.request(endpoint)
            } catch {
                appendLog(level: "error", message: onError(error))
                return ProviderSummary(providers: [:])
            }
        }

        let proxyProviders = await fetchProviderSummary(.proxyProviders) {
            tr("log.providers.fetch_proxy_failed", $0.localizedDescription)
        }
        let ruleProviders = await fetchProviderSummary(.ruleProviders) {
            tr("log.providers.fetch_rule_failed", $0.localizedDescription)
        }

        let proxyNames = proxyProviders.providers.keys.sorted()
        let ruleNames = ruleProviders.providers.keys.sorted()
        let total = proxyNames.count + ruleNames.count
        var done = 0
        var failed = 0
        func publishUpdatingProgress() {
            self.updateProviderRefreshStatus(
                ProviderRefreshStatusUpdate(
                    phase: .updating,
                    trigger: trigger,
                    progressDone: done,
                    progressTotal: total,
                    message: tr("app.provider_refresh.updating", done, total),
                    generation: generation))
        }

        // 批量刷新因取消提前退出前的统一判定（件O P3／重要3）：已完成部分有成功项
        // （done > failed）同样可能改变路由，判路径标注过期；零完成或全失败不触发。
        func invalidateRouteIfPartialProgress() {
            if done > failed {
                self.noteExitRegionRouteInvalidation()
            }
        }

        publishUpdatingProgress()

        guard checkpoint() else {
            invalidateRouteIfPartialProgress()
            return
        }

        let proxyResult = await self.updateProvidersSequential(
            names: proxyNames,
            operation: { name in
                try await self.clientOrThrow().requestNoResponse(.updateProxyProvider(name: name))
            },
            onError: { name, error in
                tr("log.providers.proxy_update_failed", name, error.localizedDescription)
            },
            shouldContinue: checkpoint,
            onStep: {
                done += 1
                publishUpdatingProgress()
            })
        failed += proxyResult.failed
        guard proxyResult.completed else {
            // v1.5 件O P3：批量中途取消时，已完成部分有成功项同样判路径标注过期。
            invalidateRouteIfPartialProgress()
            return
        }
        if !proxyNames.isEmpty {
            await self.refreshProxyGroups()
            guard checkpoint() else {
                invalidateRouteIfPartialProgress()
                return
            }
        }

        let ruleResult = await self.updateProvidersSequential(
            names: ruleNames,
            operation: { name in
                try await self.clientOrThrow().requestNoResponse(.updateRuleProvider(name: name))
            },
            onError: { name, error in
                tr("log.providers.rule_update_failed", name, error.localizedDescription)
            },
            shouldContinue: checkpoint,
            onStep: {
                done += 1
                publishUpdatingProgress()
            })
        failed += ruleResult.failed
        guard ruleResult.completed else {
            invalidateRouteIfPartialProgress()
            return
        }
        if self.isPanelPresented, !proxyNames.isEmpty || !ruleNames.isEmpty {
            await self.refreshProvidersAndRules()
            guard checkpoint() else {
                invalidateRouteIfPartialProgress()
                return
            }
        }

        // v1.5 件O I-4：任一订阅更新成功即可能改变路由／组内节点（全部失败不触发）。
        if total > 0, failed < total {
            self.noteExitRegionRouteInvalidation()
            // 件L L2.3a：订阅／provider 更新完成——地区锁定按「外部输入变化」处置
            // （自动模式重探测；仅手动模式撤销旧准入并提示重测，不静默发请求）。
            self.regionLockNoteExternalInputChanged()
        }

        let resultPhase: ProviderRefreshPhase = failed == 0 ? .succeeded : .failed
        let resultMessage = failed == 0
            ? tr("app.provider_refresh.updated")
            : tr("app.provider_refresh.partial_failed", failed)
        self.updateProviderRefreshStatus(
            ProviderRefreshStatusUpdate(
                phase: resultPhase,
                trigger: trigger,
                progressDone: done,
                progressTotal: total,
                message: resultMessage,
                generation: generation))
        providerRefreshTask = nil
    }

    private func updateProviderRefreshStatus(_ update: ProviderRefreshStatusUpdate) {
        guard update.generation == providerRefreshGeneration else { return }
        providerRefreshStatus = ProviderRefreshStatus(
            phase: update.phase,
            trigger: update.trigger,
            progressDone: update.progressDone,
            progressTotal: update.progressTotal,
            message: update.message,
            updatedAt: Date())
    }

    func refreshProvidersAndRules() async {
        await runRefresh {
            let client = try self.clientOrThrow()
            async let proxyProvidersTask: ProviderSummary = client.request(.proxyProviders)
            async let ruleProvidersTask: ProviderSummary = client.request(.ruleProviders)
            async let rulesTask: RulesSummary = client.request(.rules)

            let (proxyProviders, ruleProviders, rules) = try await (
                proxyProvidersTask,
                ruleProvidersTask,
                rulesTask)

            // 件C 互斥（升级期间作废旧代轮询）：响应到达时客户端已被重建（升级停核/
            // 切换重建 apiClient）即丢弃，不把旧内核代次的数据合并进状态——与
            // refreshMediumFrequency 的同款守卫同口径（静默丢弃，不弹提示）。
            guard client === self.apiClient, !Task.isCancelled else { throw CancellationError() }

            let filteredProxyProviders = proxyProviders.providers.filter { key, detail in
                self.shouldIncludeProxyProvider(named: key, detail: detail)
            }

            let previousProxyProviders = self.proxyProvidersDetail
            var nextProxyProviders: [String: ProviderDetail] = [:]
            nextProxyProviders.reserveCapacity(filteredProxyProviders.count)
            for (name, detail) in filteredProxyProviders {
                nextProxyProviders[name] = self.mergedProviderDetailPreservingNodes(
                    previous: previousProxyProviders[name],
                    incoming: detail)
            }

            self.proxyProvidersDetail = nextProxyProviders
            self.ruleProviders = ruleProviders.providers
            self.ruleItems = rules.rules

            self.providerProxyCount = filteredProxyProviders.count
            self.providerRuleCount = ruleProviders.providers.count
            self.rulesCount = rules.totalCount

            let currentNames = Set(filteredProxyProviders.keys)
            self.providerUpdating = self.providerUpdating.intersection(currentNames)
        }
    }

    private func updateProvidersSequential(
        names: [String],
        operation: (String) async throws -> Void,
        onError: (String, Error) -> String,
        shouldContinue: (() -> Bool)? = nil,
        onStep: (() -> Void)? = nil) async -> (completed: Bool, failed: Int)
    {
        var failed = 0
        for name in names {
            if let shouldContinue, !shouldContinue() {
                return (completed: false, failed: failed)
            }

            do {
                try await operation(name)
            } catch {
                failed += 1
                appendLog(level: "error", message: onError(name, error))
            }
            onStep?()
        }
        return (completed: true, failed: failed)
    }

    private func providerRefreshCancelReason(_ reason: String) -> String {
        switch reason {
        case "stop requested":
            tr("app.provider_refresh.reason.stop_requested")
        case "restart requested":
            tr("app.provider_refresh.reason.restart_requested")
        case "quit requested":
            tr("app.provider_refresh.reason.quit_requested")
        case "config switch requested":
            tr("app.provider_refresh.reason.config_switch_requested")
        case "superseded":
            tr("app.provider_refresh.reason.superseded")
        default:
            reason
        }
    }

    private func runSingleProviderUpdate(
        actionName: String,
        refreshProxyGroups: Bool = false,
        operation: @escaping () async throws -> Void) async
    {
        // 只以订阅更新请求（PUT）本身判定成败：后续刷新抛错只影响刷新侧状态与
        // 日志，不把成功的更新误判为失败。
        let updated = await runNoResponseAction(actionName) {
            try await operation()
        }
        if refreshProxyGroups, updated {
            await self.refreshProxyGroups()
        }
        if updated {
            await self.refreshProvidersAndRules()
            // v1.5 件O I-4：订阅内容更新成功即可能改变站点路由／组内节点，出口检测
            // 路径标注过期（失败不触发）。
            self.noteExitRegionRouteInvalidation()
        }
    }
}
