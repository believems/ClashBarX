import Foundation

@MainActor
extension AppViewModel {
    /// 出口与 AI 地区检测入口（R9：仅用户点击触发，不做后台定时探测）。
    /// 端口口径与「本地代理端口显示」一致：混合端口 → 端口设置；无端口整项未知。
    /// 件O M5：检测可中断——取消后不发布残缺报告、停掉短时订阅并复位状态。
    func runExitRegionCheck() async {
        switch ExitRegionCheckEntry.resolveAction(
            hasLocalPort: self.mixedProxyPort != nil,
            isRemoteTarget: self.isRemoteTarget)
        {
        case .unavailableRemoteTarget:
            // 检测的是本机出口；视图层已禁用按钮，此处为双保险。早退同样收尾复位。
            self.finishExitRegionCheck()
            return
        case .unavailableNoLocalPort:
            self.exitRegionReport = ExitRegionCheckReport.allUnknown()
            self.exitRegionNotice = self.tr("ui.exit_region.no_port")
            self.finishExitRegionCheck()
            return
        case .run:
            // 只有「无端口」子分支清句柄（双保险路径）；检测进行中的再入由
            // startExitRegionCheckTask 的同步置位拦截，这里绝不能清运行中的活句柄。
            guard let port = self.mixedProxyPort else {
                self.finishExitRegionCheck()
                return
            }
            self.exitRegionNotice = nil
            // 开始时清提示、取消时恢复（P7）：中途停止不应丢掉「建议重新检测」。
            let previousRouteStale = self.exitRegionRouteStale
            self.exitRegionRouteStale = false

            let tailer = self.makeExitRegionLogTailer()
            tailer?.start()
            // 收尾保证路径：无论正常结束、失败还是取消，都停订阅、复位状态与任务句柄。
            defer {
                tailer?.stop()
                self.finishExitRegionCheck()
            }

            var report = await ExitRegionCheckService.run(
                fetcher: self.exitRegionFetcherFactory(port),
                customSites: self.exitCheckSiteStore.siteURLStrings,
                siteProber: self.exitCheckSiteProber,
                proxyPort: port,
                skipHosts: self.rejectedExitCheckHosts,
                routeCrossChecker: self.makeExitRegionRouteCrossChecker())

            // 匹配行投递早于请求收尾（实测 0.2–4.3ms），收尾前留一小段驻留再停订阅。
            // 无订阅通道时同样执行关联（已请求记录归「未知」、跳过记录归「已拒绝」）。
            if tailer != nil {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
            let lines = tailer?.stop() ?? []
            report.routePaths = ExitRouteCorrelator.resolve(records: report.requestRecords, lines: lines)

            if Task.isCancelled {
                // 取消：保留上一次报告，不发布残缺结果；恢复检测前的过期提示。
                self.exitRegionNotice = self.tr("ui.exit_region.stopped")
                self.exitRegionRouteStale = previousRouteStale
                return
            }

            self.updateRejectedExitCheckHosts(from: report)
            self.logExitRegionRouteDisagreementsIfNeeded(from: report)

            self.exitRegionReport = report
            self.evaluateRegionLockNotifyOnly(after: report) // v1.5 件L L2.3c1：仅提醒评估（只比较主动检测结果）
            // 日志只记事件：不写跳转地址（Gemini 跳转地址可能携带出口 IP）。
            self.appendLog(level: "info", message: self.tr("log.exit_region.checked"))
            // v1.5 件L L2.3d：件E 手动出口检测完成后主核取证（:341；无取证入口时静默）。
            self.regionLockVerifyEffectiveExit(reason: .manualExitCheck)
        }
    }

    /// 检测请求入口（件O O3：首次点击先过隐私确认，确认后才发请求）。
    func requestExitRegionCheck() {
        guard !self.exitCheckSiteStore.isPrivacyAcknowledged else {
            self.startExitRegionCheckTask()
            return
        }
        self.isExitRegionPrivacySheetVisible = true
    }

    /// 隐私说明确认：记 `clashbar.exitcheck.privacy_acknowledged` 后立即开始检测。
    func confirmExitRegionPrivacyAndRunCheck() {
        self.exitCheckSiteStore.acknowledgePrivacy()
        self.isExitRegionPrivacySheetVisible = false
        self.startExitRegionCheckTask()
    }

    func cancelExitRegionPrivacyPrompt() {
        self.isExitRegionPrivacySheetVisible = false
    }

    /// 停止进行中的检测（M5）：取消传播到取数与自持连接探测；收尾由 runExitRegionCheck
    /// 的 defer 保证（停订阅、复位状态、不发布残缺报告）。
    func cancelExitRegionCheck() {
        self.exitRegionCheckTask?.cancel()
    }

    /// 检测收尾（早退分支与 defer 共用）：复位「检测中」标记与任务句柄。
    /// 入口同步置位的标记必须在所有退出路径复位，否则按钮永久卡在「停止」、
    /// 入口再入被同步置位永久拦截。
    private func finishExitRegionCheck() {
        self.isExitRegionChecking = false
        self.exitRegionCheckTask = nil
    }

    /// 入口同步置位（点击→置位之间无 await）：双击检测时第二次点击在置位后到达，
    /// 既不会再起一个任务，也不会清掉运行中检测的活句柄；置位与任务体解耦，
    /// 收尾由 runExitRegionCheck 的各退出路径统一复位。
    private func startExitRegionCheckTask() {
        guard !self.isExitRegionChecking else { return }
        self.isExitRegionChecking = true
        self.exitRegionCheckTask = Task { await self.runExitRegionCheck() }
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

    /// 复制检测结果文本（出口信息、三项 AI 状态与检测时间；被地区锁定阻断的行
    /// 与面板同文案）。
    func copyExitRegionReport() {
        guard let report = self.exitRegionReport else { return }
        let text = report.copyableText(
            t: { self.tr($0) },
            timestamp: ValueFormatter.dateTime(report.checkedAt),
            regionLockedHosts: self.exitRegionRegionLockedHosts(for: report))
        self.copyTextToPasteboard(text)
        self.appendLog(level: "info", message: self.tr("log.exit_region.copied"))
    }

    /// AI 出口行是否显示「已被地区锁定阻断」（仅未知行归因）：地区锁定生效且
    /// 拒绝产物（锁定分组只剩 REJECT）或该站点请求被锁定拒绝。
    func isExitRegionAIBlockedByRegionLock(status: AIRegionStatus, host: String?) -> Bool {
        guard case .unknown = status,
              let policy = self.regionLockPolicy, policy.enabled, !policy.group.isEmpty,
              !self.isRemoteTarget
        else { return false }
        if self.regionLockState.phase == .blocked { return true }
        guard let host else { return false }
        return self.exitRegionReport?.routePaths[host] == .rejected
    }

    /// 本次报告中被地区锁定阻断的 AI 站点主机集合（复制文本与面板共用判定）。
    func exitRegionRegionLockedHosts(for report: ExitRegionCheckReport) -> Set<String> {
        let pairs: [(host: String?, status: AIRegionStatus)] = [
            (ExitRegionCheckConfig.chatgptHost, report.chatgpt),
            (ExitRegionCheckConfig.claudeHost, report.claude),
            (ExitRegionCheckConfig.geminiHost, report.gemini),
        ]
        var hosts: Set<String> = []
        for pair in pairs where self.isExitRegionAIBlockedByRegionLock(status: pair.status, host: pair.host) {
            if let host = pair.host { hosts.insert(host) }
        }
        return hosts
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
    /// nil——路径识别按无匹配行口径归「未知」，检测本身照常进行）。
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
