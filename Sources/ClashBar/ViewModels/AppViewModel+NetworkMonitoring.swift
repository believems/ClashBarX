import Foundation

@MainActor
extension AppViewModel {
    func enforceNetworkManagedCorePolicyIfNeeded() {
        if self.networkReachabilityStatus == .offline {
            self.scheduleAutoStopForNetworkLossIfNeeded()
        }
    }

    func updateNetworkReachabilityMonitoringState() {
        self.startNetworkReachabilityMonitoringIfNeeded()
        self.enforceNetworkManagedCorePolicyIfNeeded()
    }

    private func startNetworkReachabilityMonitoringIfNeeded() {
        guard !self.isNetworkReachabilityMonitoring else { return }
        self.isNetworkReachabilityMonitoring = true

        self.networkReachabilityMonitor.start { [weak self] status in
            Task { @MainActor in
                self?.handleNetworkReachabilityStatus(status)
            }
        }
    }

    /// 件L3（上游 Sitoi/ClashBar PR #134 适配）：重建监视器取新鲜可达状态。
    /// 已在监控则带原 handler 重建（睡眠后 NWPathMonitor 可能不再派发事件，
    /// 状态停在陈旧 offline，重连循环静默等待）；未在监控则按既有入口启动。
    /// 评审 I-1：纯远程模式本地监视链按设计挂起（件D A7 suspendLocalMonitoring），
    /// 唤醒与看门狗均不得拉起；切回本地由 startLocalSession→performDeferredInitialization 恢复。
    /// 评审 M-1：看门狗路径（respectMonitorThrottle）距上次拉起不足节流间隔时跳过——
    /// 监视器重建对流量恢复无直接帮助；唤醒路径不节流，每次都取新鲜状态。
    func reactivateNetworkReachabilityMonitoringIfStale(respectMonitorThrottle: Bool = false) {
        guard !self.isRemoteOnly else { return }
        if respectMonitorThrottle, self.isNetworkMonitorReactivationThrottled() {
            return
        }
        guard self.isNetworkReachabilityMonitoring else {
            self.updateNetworkReachabilityMonitoringState()
            self.lastNetworkMonitorReactivationAt = self.streamCoordinator.now()
            return
        }
        self.networkReachabilityMonitor.restartIfNeeded()
        self.lastNetworkMonitorReactivationAt = self.streamCoordinator.now()
    }

    private func isNetworkMonitorReactivationThrottled() -> Bool {
        guard let lastReactivationAt = self.lastNetworkMonitorReactivationAt else { return false }
        return self.streamCoordinator.now().timeIntervalSince(lastReactivationAt)
            < self.networkMonitorReactivationThrottleInterval
    }

    /// 系统唤醒（含 DarkWake）路径：重建监视器取新鲜状态，按当前可达结果
    /// 重放网络托管内核策略、重算数据采集策略，并把睡眠前挂起的流量快照立即刷出。
    func handleSystemDidWake() {
        self.reactivateNetworkReachabilityMonitoringIfStale()
        self.enforceNetworkManagedCorePolicyIfNeeded()
        self.updateDataAcquisitionPolicy()
        self.flushPendingTrafficSnapshotIfNeeded(immediately: true)
    }

    func stopNetworkReachabilityMonitoring() {
        self.networkAutoStopTask?.cancel()
        self.networkAutoStopTask = nil
        self.networkAutoStartTask?.cancel()
        self.networkAutoStartTask = nil

        if self.isNetworkReachabilityMonitoring {
            self.networkReachabilityMonitor.stop()
            self.isNetworkReachabilityMonitoring = false
        }

        self.networkReachabilityStatus = .unknown
        self.shouldResumeCoreAfterNetworkRecovery = false
    }

    private func handleNetworkReachabilityStatus(_ status: NetworkReachabilityStatus) {
        let previous = self.networkReachabilityStatus
        self.networkReachabilityStatus = status

        guard previous != status else { return }

        switch status {
        case .unknown:
            break
        case .offline:
            self.scheduleAutoStopForNetworkLossIfNeeded()
        case .online:
            self.scheduleAutoStartForNetworkRecoveryIfNeeded()
        }
    }

    private func scheduleAutoStopForNetworkLossIfNeeded() {
        guard !self.isRemoteTarget else { return }
        self.networkAutoStartTask?.cancel()
        self.networkAutoStartTask = nil

        self.networkAutoStopTask?.cancel()
        self.networkAutoStopTask = Task { [weak self] in
            guard let self else { return }
            var didLog = false

            self.cancelPolling()

            for _ in 0..<120 {
                if Task.isCancelled {
                    return
                }
                guard self.networkReachabilityStatus == .offline, self.isRuntimeRunning else { return }

                self.shouldResumeCoreAfterNetworkRecovery = true
                if self.isCoreActionProcessing {
                    do {
                        try await Task.sleep(nanoseconds: 250_000_000)
                    } catch {
                        return
                    }
                    continue
                }

                if !didLog {
                    didLog = true
                    self.appendLog(
                        level: "warning", message: self.tr("log.network.offline_auto_stop"))
                }
                await self.stopCore(trigger: .networkLoss)

                do {
                    try await Task.sleep(nanoseconds: 250_000_000)
                } catch {
                    return
                }
            }
        }
    }

    /// v1.4.0 件C（上游 bcb7fe25 移植）：网络恢复三段式——
    /// ①探测直连可达（指数退避）→②核内 proxyDelay(DIRECT) 验证→③providers+全组测速，
    /// 3 批重试后直连复验再放行 partial_recovery；启动失败 ≥5 次清恢复意图，永不无限重试。
    func scheduleAutoStartForNetworkRecoveryIfNeeded() {
        guard !self.isRemoteTarget else { return }
        self.networkAutoStopTask?.cancel()
        self.networkAutoStopTask = nil

        self.networkAutoStartTask?.cancel()
        self.networkAutoStartTask = Task { [weak self] in
            guard let self else { return }
            var retrySeconds = 1
            var startAttempts = 0
            var failedBatches = 0
            while self.canResumeAfterNetworkLoss {
                guard await self.waitForInternetBeforeRecovery() else { return }

                if !self.isRuntimeRunning {
                    self.appendLog(level: "info", message: self.tr("log.network.online_auto_start"))
                    await self.startCore(trigger: .networkRecovery)
                    guard self.canResumeAfterNetworkLoss else { return }
                }

                if self.isRuntimeRunning {
                    guard let client = try? self.clientOrThrow() else { return }
                    let connected = await self.verifyCoreConnectivity(client)
                    guard self.canResumeAfterNetworkLoss else { return }
                    guard client === self.apiClient, !self.isCoreActionProcessing else { continue }
                    if !connected {
                        failedBatches = 0
                        if retrySeconds == 1 {
                            self.appendLog(level: "warning", message: self.tr("log.network.waiting_for_core"))
                        }
                        try? await Task.sleep(for: .seconds(retrySeconds))
                        retrySeconds = min(30, retrySeconds * 2)
                        continue
                    }

                    let refreshProviders = failedBatches == 0 || self.providerRefreshStatus.phase == .failed
                    guard let latency = await self.refreshRecoveredCore(client, refreshProviders: refreshProviders)
                    else { continue }
                    if latency == .allTimedOut || self.providerRefreshStatus.phase == .failed {
                        failedBatches += 1
                        if failedBatches < 3 {
                            try? await Task.sleep(for: .seconds(1 << failedBatches))
                            continue
                        }
                        // A broken subscription must not cause endless restarts on a healthy link.
                        guard await self.verifyCoreConnectivity(client) else {
                            failedBatches = 0
                            continue
                        }
                        guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return }
                        self.appendLog(level: "warning", message: self.tr("log.network.partial_recovery"))
                    }
                    guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return }
                    self.shouldResumeCoreAfterNetworkRecovery = false
                    return
                }

                // Bound actual launch failures independently of time spent waiting for a route.
                startAttempts += 1
                guard startAttempts < 5 else {
                    self.shouldResumeCoreAfterNetworkRecovery = false
                    return
                }
                try? await Task.sleep(for: .seconds(1 << startAttempts))
            }
        }
    }

    private func waitForInternetBeforeRecovery() async -> Bool {
        var seconds = 1
        while self.canResumeAfterNetworkLoss {
            if await NetworkRecoveryProbe.canReachInternet() {
                while self.canResumeAfterNetworkLoss, self.isCoreActionProcessing {
                    try? await Task.sleep(for: .milliseconds(250))
                }
                return self.canResumeAfterNetworkLoss
            }
            guard self.canResumeAfterNetworkLoss else { return false }
            if seconds == 1 {
                self.appendLog(level: "warning", message: self.tr("log.network.waiting_for_internet"))
            }
            try? await Task.sleep(for: .seconds(seconds))
            seconds = min(30, seconds * 2)
        }
        return false
    }

    private func refreshRecoveredCore(_ client: MihomoAPIService, refreshProviders: Bool) async -> LatencyResult? {
        if refreshProviders {
            self.startPolling()
            await self.restoreCoreFeaturesAfterStartupIfNeeded()
            guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return nil }
            self.enqueueProviderRefresh(trigger: .start)
            await self.providerRefreshTask?.value
            guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return nil }
            await self.refreshProxyGroups()
        }
        guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return nil }
        let result = await self.refreshAllGroupLatencies()
        guard self.canResumeAfterNetworkLoss, client === self.apiClient else { return nil }
        return result
    }

    private func verifyCoreConnectivity(_ client: MihomoAPIService) async -> Bool {
        for endpoint in NetworkRecoveryProbe.endpoints {
            guard self.canResumeAfterNetworkLoss, client === self.apiClient, self.canUseController else { return false }
            do {
                let delay: DelayMeasurement = try await client.request(
                    .proxyDelay(name: "DIRECT", url: endpoint, timeout: 3000))
                if let value = delay.value, value > 0 { return true }
            } catch APIError.statusCode(404, _) {
                // Older controllers without the delay endpoint still need a fresh post-start check.
                return await NetworkRecoveryProbe.canReachInternet()
            } catch {
                continue
            }
        }
        return false
    }

    private var canResumeAfterNetworkLoss: Bool {
        !Task.isCancelled && !self.isRemoteTarget && self.networkReachabilityStatus == .online
            && self.shouldResumeCoreAfterNetworkRecovery
    }
}
