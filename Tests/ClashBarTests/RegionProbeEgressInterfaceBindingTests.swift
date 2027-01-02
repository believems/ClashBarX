import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L r19 B39（D34）：探测核出站绑定硬件默认口——判定「IPv4 全局主接口须为
/// 以太网／Wi-Fi 硬件口」；取到网卡名→蓝图携带并在配置顶层写 interface-name；
/// 取不到→不绑定（摘要行显示「未绑定」）。判定可注入（测试覆盖有／无两态，
/// 不依赖运行机网卡）。
final class RegionProbeEgressInterfaceBindingTests: XCTestCase {
    private let fixedCredential = RegionProbeCredential(username: "fixeduser", password: "fixedpass")

    // MARK: - 合成器（有／无两态）

    func testComposerWritesInterfaceNameWhenPresent() {
        let yaml = RegionExitProbeConfigComposer.compose(
            blueprint: Self.blueprint(interfaceName: "en0"),
            environment: nil)
        XCTAssertTrue(
            yaml.contains("interface-name: 'en0'\n"),
            "配置顶层须写 interface-name：\n\(yaml)")
        // 顶层行（列 0 起），不得被缩进到 dns 段内。
        XCTAssertTrue(yaml.split(separator: "\n").contains { $0 == "interface-name: 'en0'" })
    }

    func testComposerOmitsInterfaceNameWhenNil() {
        let yaml = RegionExitProbeConfigComposer.compose(
            blueprint: Self.blueprint(interfaceName: nil),
            environment: nil)
        XCTAssertFalse(yaml.contains("interface-name"), "无网卡名不得写 interface-name：\n\(yaml)")
    }

    // MARK: - 运行器判定注入（有／无两态，不依赖运行机）

    func testRunnerCarriesResolvedInterfaceNameIntoSessionConfig() async {
        let harness = RegionProbeHarness(
            nodeNames: ["NodeA", "NodeB"], fixedCredential: self.fixedCredential)
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { _ in QualifiedStubFetcher() },
            dependencies: harness.dependencies,
            options: Self.options(egressInterface: { "en0" }))
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.egressInterfaceName, "en0")
        let configs = harness.processLog.processes.flatMap(\.launchedConfigs)
        XCTAssertFalse(configs.isEmpty)
        XCTAssertTrue(
            configs.allSatisfy { $0.contains("interface-name: 'en0'") },
            "会话合成的配置须带注入的 interface-name")
    }

    func testRunnerWithoutInterfaceDoesNotBind() async {
        let harness = RegionProbeHarness(
            nodeNames: ["NodeA"], fixedCredential: self.fixedCredential)
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { _ in QualifiedStubFetcher() },
            dependencies: harness.dependencies,
            options: Self.options(egressInterface: { nil }))
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertNil(result.egressInterfaceName, "取不到网卡名＝未绑定")
        let configs = harness.processLog.processes.flatMap(\.launchedConfigs)
        XCTAssertTrue(configs.allSatisfy { !$0.contains("interface-name") })
    }

    func testRunnerResolvesInterfaceOncePerRoundNotPerBatch() async {
        // 两批（65 节点）：解析器只应被调用一次（每轮探测开始时判定，不跨批重复）。
        let counter = CallCounterBox()
        let harness = RegionProbeHarness(
            nodeNames: (0..<65).map { "Node\($0)" },
            fixedCredential: self.fixedCredential,
            deriveControllerFromConfig: true)
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { _ in QualifiedStubFetcher() },
            dependencies: harness.dependencies,
            options: Self.options(egressInterface: {
                counter.increment()
                return "en1"
            }))
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.egressInterfaceName, "en1")
        XCTAssertEqual(harness.processLog.totalLaunchCount, 2, "两批＝两次起核")
        XCTAssertEqual(counter.value, 1, "每轮判定一次，不跨批缓存也不重复解析")
    }

    private static func options(
        egressInterface: @escaping @Sendable () -> String?) -> RegionExitProbeRunOptions
    {
        var options = RegionExitProbeRunOptions()
        options.resolveEgressInterface = egressInterface
        return options
    }

    private static func blueprint(interfaceName: String?) -> RegionExitProbeBlueprint {
        RegionExitProbeBlueprint(
            controllerPort: 18800,
            controllerSecret: "egress-secret",
            providerName: "CBX-RP-snapshot",
            interfaceName: interfaceName,
            nodes: [
                RegionProbeBlueprintNode(
                    nodeName: "SandboxNodeA",
                    nodeJSON: #"{"name":"SandboxNodeA","type":"http","server":"127.0.0.1","port":18080}"#,
                    identity: "sandbox-id-a",
                    groupName: "CBX-RP-G0",
                    listenerName: "CBX-RP-L0",
                    port: 18500,
                    credential: RegionProbeCredential(username: "user", password: "pass")),
            ])
    }
}

/// 全员同国合格的取数器替身（回显与国家查询都给正面应答）。
final class QualifiedStubFetcher: ExitRegionFetching, @unchecked Sendable {
    func fetch(
        _ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse
    {
        let url = request.url?.absoluteString ?? ""
        let body = url.contains("ipinfo.io") ? #"{"country":"US"}"# : "203.0.113.10\n"
        return ExitRegionFetchResponse(
            statusCode: 200,
            body: Data(body.utf8),
            finalURL: request.url ?? URL(string: url)!,
            headers: [:])
    }
}

/// 线程安全计数盒（@Sendable 闭包内计数）。
final class CallCounterBox: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        self.lock.withLock { self.count }
    }

    func increment() {
        self.lock.withLock { self.count += 1 }
    }
}
