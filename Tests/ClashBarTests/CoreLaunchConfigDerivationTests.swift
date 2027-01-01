import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// CoreLaunchConfig 组装链派生约定回归：各环节基于上游产物派生时值复制、
/// 只改本环节负责的字段，上游标志原样跟随。此前的逐字段抄写在前置代理注入环节
/// 漏掉 isProcessOverridden，导致企业代理注入开启时进程覆写规则的启动后
/// 读回核验（件H fail-closed）被整体跳过。
@MainActor
final class CoreLaunchConfigDerivationTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    @discardableResult
    private func makeEnvironment() throws -> URL {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        return home
    }

    private func makeModel() -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.corpproxy.enabled"] = true
        arguments["clashbar.corpproxy.host"] = "proxy.example.com"
        arguments["clashbar.corpproxy.port"] = 8080
        arguments["clashbar.corpproxy.username"] = ""
        arguments["clashbar.corpproxy.password"] = ""
        defaults.setVolatileDomain(arguments, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: IdleTestCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: self.directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: self.directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: self.directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        return model
    }

    // MARK: - 前置代理注入环节（缺陷修复点）

    private let injectableYAML = """
    proxies:
      - name: node
        type: ss
        server: node.example.com
        port: 8383
    rules:
      - MATCH,DIRECT
    """

    func testCorpProxyDerivationKeepsAllUpstreamFields() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()

        let source = home.appendingPathComponent("source.yaml")
        try XCTUnwrap(self.injectableYAML.data(using: .utf8)).write(to: source, options: .atomic)
        let workingDirectory = home.appendingPathComponent("wd")
        let overrideContent = RuleOverrideContent(prependRules: ["MATCH,REJECT"])
        let launch = CoreLaunchConfig(
            path: source.path,
            workingDirectory: workingDirectory,
            overrideContent: overrideContent,
            isMergePipelined: true,
            isProcessOverridden: true,
            isCapabilityAdapted: true)

        let derived = model.applyCorpProxyToLaunch(launch)

        XCTAssertTrue(derived.isCorpInjected, "注入生效")
        XCTAssertNotEqual(derived.path, launch.path, "path 换成注入版文件")
        XCTAssertEqual(
            URL(fileURLWithPath: derived.path).deletingLastPathComponent().lastPathComponent,
            "corp",
            "注入产物落在 state/corp/ 下")
        XCTAssertEqual(derived.workingDirectory, workingDirectory)
        XCTAssertEqual(derived.overrideContent, overrideContent)
        XCTAssertTrue(derived.isMergePipelined)
        XCTAssertTrue(derived.isProcessOverridden, "进程覆写标志不得丢（读回核验的前置条件）")
        XCTAssertTrue(derived.isCapabilityAdapted)
        let injected = try String(contentsOfFile: derived.path, encoding: .utf8)
        XCTAssertTrue(injected.contains(CorpProxyInjector.proxyName), "产物确为注入版")
    }

    // MARK: - 组装链组合（企业代理注入叠加进程覆写）

    func testCorpInjectionWithProcessOverridesKeepsReadbackGuardFlag() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()

        let config = home.appendingPathComponent("config.yaml")
        try XCTUnwrap(self.injectableYAML.data(using: .utf8)).write(to: config, options: .atomic)
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)

        let launch = try model.prepareCoreLaunchConfig(configPath: config.path)

        XCTAssertTrue(launch.isProcessOverridden, "进程覆写合成产物")
        XCTAssertTrue(launch.isCorpInjected, "注入版叠加其上（isProcessOverridden 丢失会让读回核验被跳过）")
        XCTAssertEqual(
            URL(fileURLWithPath: launch.path).deletingLastPathComponent().lastPathComponent,
            "corp",
            "链尾产物是注入版")
        XCTAssertTrue(
            URL(fileURLWithPath: launch.path).lastPathComponent.contains("runtime-process-"),
            "注入对象是进程覆写产物")
        let product = try String(contentsOfFile: launch.path, encoding: .utf8)
        XCTAssertTrue(product.contains("PROCESS-NAME,Safari"), "进程覆写规则在产物中")
        XCTAssertTrue(product.contains(CorpProxyInjector.proxyName), "企业代理节点在产物中")
    }
}

private final class IdleTestCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .stopped }
    var isRunning: Bool { false }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}
