import Foundation
import XCTest
@testable import ClashBar

/// 系统网络库行为验证（默认运行，无环境门控）：生产取数器依赖系统网络栈把请求上
/// 预置的 Proxy-Authorization 转发到代理 CONNECT 请求行（凭据只发本机探测监听的
/// 传输前提）。该行为随每次全量测试运行，系统行为变化时即时暴露。TLS 后续失败
/// 不影响断言——记录发生在代理收到 CONNECT 请求头时（回环中继拒绝非回环目标）。
final class RegionExitProbeConnectHeaderSystemTests: XCTestCase {
    func testHTTPSConnectPathCarriesProxyAuthorization() async throws {
        let port = try LoopbackTestSupport.freeLoopbackPorts(from: 18800, count: 1)[0]
        let proxy = try MockLoopbackHTTPProxy(port: port)
        defer { proxy.stop() }
        try await LoopbackTestSupport.waitForTCP(port: port)
        try LoopbackTestSupport.assertBindsLoopbackOnly(port: port)
        let entry = RegionProbeNodeEntry(
            nodeName: "SandboxNodeHTTPS",
            identity: "sandbox-id-https",
            groupName: "CBX-RP-G0",
            listenerName: "CBX-RP-L0",
            port: port,
            credential: RegionProbeCredential(username: "https-user", password: "https-pass"))
        let fetcher = RegionExitProbeRunner.makeLiveFetcherFactory(requestTimeout: 8)(entry)
        var request = try URLRequest(url: XCTUnwrap(URL(string: "https://sandbox.invalid/")))
        request.setValue(
            entry.credential.proxyAuthorizationHeader,
            forHTTPHeaderField: "Proxy-Authorization")
        // 失败是预期的（回环中继拒绝非回环目标，TLS 不发生）；只关心 CONNECT 头记录。
        _ = try? await fetcher.fetch(request, redirectLimit: 2)
        let head = await proxy.recorder.awaitFirstHead(timeout: 30)
        XCTAssertNotNil(head, "mock proxy should record the CONNECT request head")
        if let head {
            XCTAssertTrue(head.contains("CONNECT sandbox.invalid:443"), "recorded: \(head)")
            XCTAssertTrue(
                head.contains("Proxy-Authorization: Basic "),
                "CONNECT 通道必须携带 Proxy-Authorization（系统行为实测）, recorded: \(head)")
        }
    }
}
