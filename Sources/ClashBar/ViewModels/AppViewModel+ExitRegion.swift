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

            let fetcher = Self.makeExitRegionFetcher(port: port)
            let report = await ExitRegionCheckService.run(fetcher: fetcher)

            self.exitRegionReport = report
            self.isExitRegionChecking = false
            // 日志只记事件：不写跳转地址（Gemini 跳转地址可能携带出口 IP）。
            self.appendLog(level: "info", message: self.tr("log.exit_region.checked"))
        }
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

    /// 经本地混合代理端口发请求的检测网络层（HTTP 与 HTTPS 均走 127.0.0.1:port）。
    private nonisolated static func makeExitRegionFetcher(port: Int) -> any ExitRegionFetching {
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
