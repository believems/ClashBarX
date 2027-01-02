import Foundation
import XCTest
import Yams
@testable import ClashBar

/// 探测快照 nodeJSON 的 YAML 可嵌套性（复验 C1）：JSONSerialization 默认把 `/` 转义为
/// `\/`，而 go-yaml（mihomo 依赖）的双引号转义表不含 `\/`（libyaml 才接受），内嵌
/// inline payload 的节点字段值含 `/` 时内核会整体加载失败——输出必须不转义斜杠。
final class RegionLockProbeGlueTests: XCTestCase {
    func testNodeJSONKeepsSlashesUnescapedAndRoundTripsThroughYams() throws {
        let payload: [String: Any] = [
            "name": "node-a/b",
            "type": "trojan",
            "server": "example.invalid",
            "port": 443,
            "password": "p/q:r",
            "ws-opts": [
                "path": "/ws",
                "headers": ["Host": "example.invalid"],
            ],
        ]

        let json = try XCTUnwrap(RegionLockProbeTargetCollector.nodeJSON(payload))
        XCTAssertFalse(
            json.contains("\\/"),
            "nodeJSON 输出不得含 \\/ 转义（go-yaml 双引号转义表不接受，内核 -t 会报 unknown escape）")
        XCTAssertTrue(json.contains("\"/ws\""), "ws path 原样保留斜杠")

        // JSON 是 YAML 子集：经 Yams（libyaml）回读字段值一致。
        let roundTrip = try XCTUnwrap(Yams.load(yaml: json) as? [String: Any])
        XCTAssertEqual(roundTrip["name"] as? String, "node-a/b")
        XCTAssertEqual(roundTrip["password"] as? String, "p/q:r")
        let wsOpts = try XCTUnwrap(roundTrip["ws-opts"] as? [String: Any])
        XCTAssertEqual(wsOpts["path"] as? String, "/ws")
    }
}
