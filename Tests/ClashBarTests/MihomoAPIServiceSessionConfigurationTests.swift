import Foundation
import XCTest
@testable import ClashBar

/// I-4 同族修正：与内核控制器的通信是本机回环的基础设施流量——三个控制器会话
/// （control／longRunning／webSocket）一律禁用系统代理，不依赖例外表包含本机地址。
final class MihomoAPIServiceSessionConfigurationTests: XCTestCase {
    func testControllerSessionsDoNotUseSystemProxy() {
        let service = MihomoAPIService(controller: "127.0.0.1:9090", secret: "secret")
        let sessions: [(String, URLSession)] = [
            ("control", service.controlSession),
            ("longRunning", service.longRunningSession),
            ("webSocket", service.webSocketSession),
        ]
        for (name, session) in sessions {
            let dictionary = session.configuration.connectionProxyDictionary
            XCTAssertTrue(dictionary?.isEmpty ?? false, "\(name) 会话不得携带任何代理设置")
        }
    }

    /// 调用方注入的会话原样使用（自带配置不被覆盖）。
    func testInjectedSessionIsUsedVerbatim() {
        let session = URLSession(configuration: URLSessionConfiguration.ephemeral)
        let service = MihomoAPIService(controller: "127.0.0.1:9090", secret: "secret", session: session)
        XCTAssertTrue(service.controlSession === session)
    }
}
