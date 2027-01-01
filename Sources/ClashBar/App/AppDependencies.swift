import Foundation

@MainActor
struct AppDependencies {
    let processManager: any MihomoControlling
    let coreOrphanCleaner: CoreOrphanCleaner
    let configService: ConfigService
    let systemProxyService: any SystemProxyServicing
    let tunPermissionService: TunPermissionService
    let launchAtLoginService: AppLaunchService
    let workingDirectoryManager: WorkingDirectoryManager
    let networkReachabilityMonitor: NetworkReachabilityMonitor
    let ssidMonitorService: SSIDMonitorService
    let remoteMachineStore: RemoteMachineStore
    let serviceCheckStore: ServiceCheckStore
    let proxyGroupIconCache: ProxyGroupIconCache
    let clashbarLogStore: AppLogStore
    let mihomoLogStore: AppLogStore
    /// v1.5 件L L1：守护隧道探测器（CONNECT + 同连接 TLS + HEAD）。
    var tunnelProber: any TunnelProbing = NWConnectionTunnelProber()

    static var live: AppDependencies {
        let workingDirectoryManager = WorkingDirectoryManager()
        let processManager = MihomoProcessManager(workingDirectoryManager: workingDirectoryManager)
        let configManager = ConfigDirectoryManager(workingDirectoryManager: workingDirectoryManager)
        let configService = ConfigService(
            configManager: configManager,
            configImportService: ConfigImportService())
        let sharedSession = URLSessionFactory.makeEphemeralSession(options: .init(
            timeoutIntervalForRequest: 15,
            timeoutIntervalForResource: 30,
            httpMaximumConnectionsPerHost: 4))
        let clashbarLogStore = AppLogStore(
            logFileURL: workingDirectoryManager.logsDirectoryURL.appendingPathComponent(
                "clashbar.log",
                isDirectory: false))
        let mihomoLogStore = AppLogStore(
            logFileURL: workingDirectoryManager.logsDirectoryURL.appendingPathComponent(
                "mihomo.log",
                isDirectory: false))

        return AppDependencies(
            processManager: processManager,
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: workingDirectoryManager,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: sharedSession,
                storageURL: workingDirectoryManager.stateDirectoryURL.appendingPathComponent(
                    "remote-machines.json",
                    isDirectory: false)),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: workingDirectoryManager.iconDirectoryURL,
                session: sharedSession),
            clashbarLogStore: clashbarLogStore,
            mihomoLogStore: mihomoLogStore)
    }
}
