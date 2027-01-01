import AppKit
import Foundation
import XCTest
@testable import ClashBar

@MainActor
final class WorkingDirectoryRestrictionLoggingTests: XCTestCase {
    func testBootstrapLogsWhenWorkingDirectoryIsSymbolicLink() throws {
        // 根目录为符号链接（目标 0755）时：error 报告权限未收紧、warning 报告跳过链接目录。
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        let linkTarget = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-target-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: home)
            try? FileManager.default.removeItem(at: linkTarget)
        }

        let directories = WorkingDirectoryManager(homeDirectory: home)
        try FileManager.default.createDirectory(at: linkTarget, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: linkTarget.path)
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent(".config", isDirectory: true),
            withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: directories.rootDirectoryURL, withDestinationURL: linkTarget)

        let model = self.makeModel(directories: directories)

        model.bootstrapDirectoriesAndLogs()

        let rootPath = directories.rootDirectoryURL.path
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "error"
                    && $0.message == model.tr("log.working_directory.permissions_not_restricted", rootPath)
            })
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "warning"
                    && $0.message == model.tr("log.working_directory.restriction_skipped_symlink", rootPath)
            })
    }

    private func makeModel(directories: WorkingDirectoryManager) -> AppViewModel {
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: RunningStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return model
    }
}
