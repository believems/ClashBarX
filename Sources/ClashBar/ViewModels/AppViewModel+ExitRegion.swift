import Foundation

@MainActor
extension AppViewModel {
    /// 出口与 AI 地区检测入口（R9：仅用户点击触发，不做后台定时探测）。
    /// 端口口径与「本地代理端口显示」一致：混合端口 → 端口设置；无端口整项未知。
    func runExitRegionCheck() async {
        switch ExitRegionCheckEntry.resolveAction(
            hasLocalPort: self.mixedProxyPort != nil,
            isRemoteTarget: self.isRemoteTarget)
        {
        case .unavailableRemoteTarget:
            // 检测的是本机出口；视图层已禁用按钮，此处为双保险。
            return
        case .unavailableNoLocalPort:
            self.exitRegionReport = ExitRegionCheckReport.allUnknown()
            self.exitRegionNotice = self.tr("ui.exit_region.no_port")
            return
        case .run:
            guard let port = self.mixedProxyPort, !self.isExitRegionChecking else { return }
            self.isExitRegionChecking = true
            self.exitRegionNotice = nil
            self.exitRegionRouteStale = false

            let fetcher = self.exitRegionFetcherFactory(port)
            let tailer = self.makeExitRegionLogTailer()
            tailer?.start()

            var report = await ExitRegionCheckService.run(
                fetcher: fetcher,
                customSites: self.exitCheckSiteStore.siteURLStrings,
                siteProber: self.exitCheckSiteProber,
                proxyPort: port,
                skipHosts: self.rejectedExitCheckHosts,
                routeCrossChecker: self.makeExitRegionRouteCrossChecker())

            // 匹配行投递早于请求收尾（实测 0.2–4.3ms），收尾前留一小段驻留再停订阅。
            if let tailer {
                try? await Task.sleep(nanoseconds: 200_000_000)
                let lines = tailer.stop()
                report.routePaths = ExitRouteCorrelator.resolve(records: report.requestRecords, lines: lines)
            }

            self.updateRejectedExitCheckHosts(from: report)
            self.logExitRegionRouteDisagreementsIfNeeded(from: report)
            self.exitRegionCheckBaseline = (
                configSubmitSequence: self.configSubmitSequence,
                selectionSessionGeneration: self.proxySelectionSessionGeneration)

            self.exitRegionReport = report
            self.isExitRegionChecking = false
            // 日志只记事件：不写跳转地址（Gemini 跳转地址可能携带出口 IP）。
            self.appendLog(level: "info", message: self.tr("log.exit_region.checked"))
        }
    }

    /// 检测请求入口（件O O3：首次点击先过隐私确认，确认后才发请求）。
    func requestExitRegionCheck() {
        guard !self.exitCheckSiteStore.isPrivacyAcknowledged else {
            Task { await self.runExitRegionCheck() }
            return
        }
        self.isExitRegionPrivacySheetVisible = true
    }

    /// 隐私说明确认：记 `clashbar.exitcheck.privacy_acknowledged` 后立即开始检测。
    func confirmExitRegionPrivacyAndRunCheck() {
        self.exitCheckSiteStore.acknowledgePrivacy()
        self.isExitRegionPrivacySheetVisible = false
        Task { await self.runExitRegionCheck() }
    }

    func cancelExitRegionPrivacyPrompt() {
        self.isExitRegionPrivacySheetVisible = false
    }

    /// 隐私说明列出的站点域名（内置＋自定义，去重保序）。
    var exitRegionPrivacyPromptDomains: [String] {
        var seen: Set<String> = []
        var domains: [String] = []
        for host in ExitRegionCheckConfig.builtInQueryHosts + self.exitCheckSiteCustomHosts
            where seen.insert(host).inserted
        {
            domains.append(host)
        }
        return domains
    }

    /// 自定义站点的主机列表（隐私说明与结果展示共用）。
    var exitCheckSiteCustomHosts: [String] {
        self.exitCheckSiteStore.siteURLStrings.compactMap { URL(string: $0)?.host }
    }

    /// 复制检测结果文本（出口信息、三项 AI 状态与检测时间）。
    func copyExitRegionReport() {
        guard let report = self.exitRegionReport else { return }
        let text = report.copyableText(
            t: { self.tr($0) },
            timestamp: ValueFormatter.dateTime(report.checkedAt))
        self.copyTextToPasteboard(text)
        self.appendLog(level: "info", message: self.tr("log.exit_region.copied"))
    }

    /// 件O O1：路由或选择变化后不作任何后台重查，只提示「建议重新检测」并清空
    /// 「已拒绝」跳过清单（新配置下拒绝状态不再可信）。复用既有代次信号，不新造轮询。
    func noteExitRegionRouteInvalidation() {
        self.rejectedExitCheckHosts.removeAll()
        guard self.exitRegionReport != nil else { return }
        self.exitRegionRouteStale = true
    }

    /// 「查看连接页」入口（件O O1：被拒绝站点可跳去连接页核实，不新开窗口）。
    func showConnectionsTabFromExitRegion() {
        self.activeMenuTab = .connections
    }

    // MARK: - 短时日志订阅与交叉印证

    /// 检测期间的短时 `/logs?level=info` 订阅（独立于日志页订阅；控制器不可用时返回
    /// nil——路径识别全部归「未知」，检测本身照常进行）。
    private func makeExitRegionLogTailer() -> ExitRegionLogTailer? {
        if let override = self.exitRegionLogTailerOverride { return override() }
        guard let client = self.apiClient else { return nil }
        return ExitRegionLogTailer(
            makeStream: {
                let task = try client.makeWebSocketTask(for: .logs(level: "info"))
                return ExitRegionWebSocketLogStream(task: task)
            },
            onError: { [weak self] error in
                self?.appendLog(
                    level: "info",
                    message: self?.tr("log.exit_region.log_stream_failed", error.localizedDescription) ?? "")
            })
    }

    /// 自持连接存续期间的 /connections 交叉印证通道：命中同源端口条目时取 chains。
    /// 控制器不可用时恒返回 nil（无辅助证据，不影响主证据通道）。
    private func makeExitRegionRouteCrossChecker() -> (@Sendable (TunnelProbeEvidence) async -> [String]?) {
        guard let client = self.apiClient else { return { _ in nil } }
        return { evidence in
            do {
                let snapshot: ConnectionRoutesSnapshot = try await client.request(.connections(interval: nil))
                let keys = TunnelConnectionCorrelationKeys(evidence: evidence)
                return TunnelConnectionCorrelator.match(routes: snapshot.connections, keys: keys)?.chains
            } catch {
                return nil
            }
        }
    }

    /// 被拒绝站点不再重复请求：并入跳过清单（主机键）。
    private func updateRejectedExitCheckHosts(from report: ExitRegionCheckReport) {
        for (siteKey, kind) in report.routePaths where kind == .rejected {
            if let record = report.requestRecords.first(where: { $0.siteKey == siteKey }) {
                self.rejectedExitCheckHosts.insert(record.host)
            }
        }
    }

    /// 连接记录与日志路径不一致时记调试日志（以日志为准，O1 辅助证据）。
    private func logExitRegionRouteDisagreementsIfNeeded(from report: ExitRegionCheckReport) {
        for (siteKey, chains) in report.routeChainsEvidence {
            guard let kind = report.routePaths[siteKey],
                  ExitRouteAgreement.disagrees(chains: chains, kind: kind)
            else { continue }
            let host = report.requestRecords.first(where: { $0.siteKey == siteKey })?.host ?? siteKey
            self.appendLog(level: "info", message: self.tr("log.exit_region.route_disagreed", host))
        }
    }

    /// 经本地混合代理端口发请求的检测网络层（HTTP 与 HTTPS 均走 127.0.0.1:port）。
    nonisolated static func makeExitRegionFetcher(port: Int) -> any ExitRegionFetching {
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: 12,
            timeoutIntervalForResource: 18))
        configuration.connectionProxyDictionary = [
            kCFNetworkProxiesHTTPEnable: true,
            kCFNetworkProxiesHTTPProxy: "127.0.0.1",
            kCFNetworkProxiesHTTPPort: port,
            kCFNetworkProxiesHTTPSEnable: true,
            kCFNetworkProxiesHTTPSProxy: "127.0.0.1",
            kCFNetworkProxiesHTTPSPort: port,
        ]
        return URLSessionExitRegionFetcher(configuration: configuration)
    }
}
