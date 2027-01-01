import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O O1：内核日志匹配行解析、出口归类与请求关联（V2-10 实测样本原文驱动）。
final class KernelRouteLogTests: XCTestCase {
    // MARK: - 匹配行解析

    /// 三种出口的行格式（V2-10 实测原样，见 /tmp/cbx-v2-10/evidence/ws_log_info.jsonl）。
    func testParsesDirectLineFromEvidence() {
        let line = KernelRouteMatchLine.parse(
            "[TCP] 127.0.0.1:56616 --> echo-direct.test:18010 match Domain(echo-direct.test) using DIRECT")
        XCTAssertEqual(line?.sourceAddress, "127.0.0.1")
        XCTAssertEqual(line?.sourcePort, 56616)
        XCTAssertEqual(line?.targetHost, "echo-direct.test")
        XCTAssertEqual(line?.targetPort, 18010)
        XCTAssertEqual(line?.ruleType, "Domain")
        XCTAssertEqual(line?.rulePayload, "echo-direct.test")
        XCTAssertEqual(line?.exit, "DIRECT")
    }

    func testParsesProxiedLineWithGroupAndNode() {
        let line = KernelRouteMatchLine.parse(
            "[TCP] 127.0.0.1:56675 --> echo-proxy.test:18010 match Match using PROXY[MockNode]")
        XCTAssertEqual(line?.sourcePort, 56675)
        XCTAssertEqual(line?.targetHost, "echo-proxy.test")
        XCTAssertEqual(line?.ruleType, "Match")
        XCTAssertEqual(line?.rulePayload, nil)
        XCTAssertEqual(line?.exit, "PROXY[MockNode]")
    }

    func testParsesRejectedLine() {
        let line = KernelRouteMatchLine.parse(
            "[TCP] 127.0.0.1:56864 --> echo-reject.test:18010 match Domain(echo-reject.test) using REJECT")
        XCTAssertEqual(line?.sourcePort, 56864)
        XCTAssertEqual(line?.targetHost, "echo-reject.test")
        XCTAssertEqual(line?.exit, "REJECT")
    }

    /// 出口名含空格（组名／节点名可含空格），`using` 后取到行尾。
    func testParsesExitNamesContainingSpaces() {
        let line = KernelRouteMatchLine.parse(
            "[TCP] 127.0.0.1:60001 --> example.com:443 match Match using 我的 代理组[节点 一]")
        XCTAssertEqual(line?.exit, "我的 代理组[节点 一]")
        XCTAssertEqual(ExitRouteKind.classify(using: line?.exit ?? ""), .proxied(group: "我的 代理组", node: "节点 一"))
    }

    /// 中文组名与节点名、纯组名出口。
    func testParsesChineseGroupExit() {
        XCTAssertEqual(
            ExitRouteKind.classify(using: "国外媒体[香港 01]"),
            .proxied(group: "国外媒体", node: "香港 01"))
        XCTAssertEqual(
            ExitRouteKind.classify(using: "国外媒体"),
            .proxied(group: "国外媒体", node: nil))
    }

    /// 非 [TCP] 行、缺 using、残行一律解析失败（不猜测）。
    func testRejectsNonTCPOrMalformedLines() {
        XCTAssertNil(KernelRouteMatchLine.parse("[UDP] 127.0.0.1:1 --> example.com:443 match Match using DIRECT"))
        XCTAssertNil(KernelRouteMatchLine.parse("Start initial configuration in progress"))
        XCTAssertNil(KernelRouteMatchLine.parse("[TCP] 127.0.0.1:1 --> example.com:443"))
        XCTAssertNil(KernelRouteMatchLine.parse(""))
    }

    // MARK: - 出口归类

    func testClassifiesKnownExits() {
        XCTAssertEqual(ExitRouteKind.classify(using: "DIRECT"), .direct)
        XCTAssertEqual(ExitRouteKind.classify(using: "REJECT"), .rejected)
        XCTAssertEqual(ExitRouteKind.classify(using: "REJECT-DROP"), .rejected)
        XCTAssertEqual(ExitRouteKind.classify(using: "PROXY[MockNode]"), .proxied(group: "PROXY", node: "MockNode"))
        XCTAssertEqual(ExitRouteKind.classify(using: "PROXY"), .proxied(group: "PROXY", node: nil))
    }

    /// 未知出口形态（空串、只有括号等）不判已拒绝／直连，按经代理路径外的兜底处理。
    func testClassifiesDegenerateExitAsUnknown() {
        XCTAssertEqual(ExitRouteKind.classify(using: ""), .unknown)
        XCTAssertEqual(ExitRouteKind.classify(using: "  "), .unknown)
        XCTAssertEqual(ExitRouteKind.classify(using: "[OnlyNode]"), .unknown)
    }

    // MARK: - 源端口关联

    private func timedLine(
        _ payload: String,
        at seconds: TimeInterval,
        port: Int = 0,
        host: String = "example.com") -> TimestampedKernelRouteLine
    {
        TimestampedKernelRouteLine(
            receivedAt: Date(timeIntervalSince1970: seconds),
            line: KernelRouteMatchLine(
                sourceAddress: "127.0.0.1",
                sourcePort: port,
                targetHost: host,
                targetPort: 443,
                ruleType: "Match",
                rulePayload: nil,
                exit: payload))
    }

    private func record(
        key: String = "example.com",
        host: String = "example.com",
        start: TimeInterval,
        end: TimeInterval,
        port: Int? = nil) -> ExitCheckRequestRecord
    {
        ExitCheckRequestRecord(
            siteKey: key,
            host: host,
            startedAt: Date(timeIntervalSince1970: start),
            endedAt: Date(timeIntervalSince1970: end),
            sourcePort: port)
    }

    /// 源端口精确关联：端口＋主机命中即归类，同主机多条并发请求各自区分。
    func testCorrelatesBySourcePort() {
        let lines = [
            self.timedLine("DIRECT", at: 100.0, port: 51000, host: "a.test"),
            self.timedLine("REJECT", at: 100.1, port: 51001, host: "b.test"),
            self.timedLine("PROXY[MockNode]", at: 100.2, port: 51002, host: "c.test"),
        ]
        let resolved = ExitRouteCorrelator.resolve(
            records: [
                self.record(key: "a.test", host: "a.test", start: 99.9, end: 100.5, port: 51000),
                self.record(key: "b.test", host: "b.test", start: 99.9, end: 100.5, port: 51001),
                self.record(key: "c.test", host: "c.test", start: 99.9, end: 100.5, port: 51002),
            ],
            lines: lines)
        XCTAssertEqual(resolved["a.test"], .direct)
        XCTAssertEqual(resolved["b.test"], .rejected)
        XCTAssertEqual(resolved["c.test"], .proxied(group: "PROXY", node: "MockNode"))
    }

    /// 源端口关联要求主机一致：端口命中但目标主机不同（串口复用噪声）不采纳。
    func testSourcePortCorrelationRequiresMatchingHost() {
        let lines = [self.timedLine("DIRECT", at: 100.0, port: 51000, host: "other.example.com")]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 99.9, end: 100.5, port: 51000)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .unknown)
    }

    /// 无匹配行（窗口内无该端口／主机的行）判「未知」，不猜测。
    func testNoMatchingLineYieldsUnknown() {
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 99.9, end: 100.5, port: 51000)],
            lines: [])
        XCTAssertEqual(resolved["example.com"], .unknown)

        let lateLine = [self.timedLine("DIRECT", at: 200.0, port: 51000)]
        XCTAssertEqual(
            ExitRouteCorrelator
                .resolve(records: [self.record(start: 99.9, end: 100.5)], lines: lateLine)["example.com"],
            .unknown)
    }

    // MARK: - 主机＋时间窗关联

    /// 无源端口时按主机＋时间窗关联：窗口内恰一行（或多行同出口）即归类。
    func testCorrelatesByHostAndTimeWindow() {
        let lines = [self.timedLine("DIRECT", at: 100.02)]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 100.0, end: 100.6)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .direct)
    }

    /// 同主机多行且出口一致：仍可判定（同证不冲突）。
    func testHostWindowAllowsConsistentMultipleLines() {
        let lines = [
            self.timedLine("DIRECT", at: 100.02),
            self.timedLine("DIRECT", at: 100.3),
        ]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 100.0, end: 100.6)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .direct)
    }

    /// 同主机多行且出口不一致（环境噪声或无法区分）判「未知」，不猜测。
    func testHostWindowDisagreeingLinesYieldUnknown() {
        let lines = [
            self.timedLine("DIRECT", at: 100.02),
            self.timedLine("PROXY[MockNode]", at: 100.3),
        ]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 100.0, end: 100.6)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .unknown)
    }

    /// 窗口外（请求开始前、结束后很久）的行不参与主机关联。
    func testHostWindowExcludesLinesOutsideWindow() {
        let lines = [
            self.timedLine("DIRECT", at: 99.0),
            self.timedLine("DIRECT", at: 105.0),
        ]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 100.0, end: 100.6)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .unknown)
    }

    /// 未发起请求的记录（startedAt＝nil，即此前判「已拒绝」被跳过的站点）直接归「已拒绝」。
    func testSkippedRecordsResolveToRejected() {
        let skipped = ExitCheckRequestRecord(
            siteKey: "example.com", host: "example.com", startedAt: nil, endedAt: nil, sourcePort: nil)
        let resolved = ExitRouteCorrelator.resolve(records: [skipped], lines: [])
        XCTAssertEqual(resolved["example.com"], .rejected)
    }

    /// 主机匹配大小写不敏感（URL 与日志行的大小写差异不应导致关联失败）。
    func testHostMatchingIsCaseInsensitive() {
        let lines = [self.timedLine("DIRECT", at: 100.02, host: "Example.COM")]
        let resolved = ExitRouteCorrelator.resolve(
            records: [self.record(start: 100.0, end: 100.6)],
            lines: lines)
        XCTAssertEqual(resolved["example.com"], .direct)
    }

    /// IPv6 字面量目标（M4）：内核日志行 `[::1]:443` 形态解析出的主机与 URL.host（不带
    /// 方括号）一致，自定义 IPv6 站点可按主机＋时间窗（或源端口）关联。
    func testCorrelatesIPv6LiteralTargetHost() throws {
        let line = try XCTUnwrap(
            KernelRouteMatchLine.parse("[TCP] 127.0.0.1:51000 --> [::1]:443 match Match using DIRECT"))
        XCTAssertEqual(line.targetHost, "::1")
        XCTAssertEqual(line.targetPort, 443)

        let lines = [TimestampedKernelRouteLine(
            receivedAt: Date(timeIntervalSince1970: 100),
            line: line)]
        let record = ExitCheckRequestRecord(
            siteKey: "https://[::1]/ip",
            host: "::1",
            startedAt: Date(timeIntervalSince1970: 99.9),
            endedAt: Date(timeIntervalSince1970: 100.5),
            sourcePort: 51000)
        XCTAssertEqual(
            ExitRouteCorrelator.resolve(records: [record], lines: lines)["https://[::1]/ip"],
            .direct)
    }

    // MARK: - 连接记录交叉印证（辅助证据）

    /// chains 与日志路径不一致时报告分歧（以日志为准由调用方处理）。
    func testCrossEvidenceDisagreementDetection() {
        XCTAssertTrue(ExitRouteAgreement.disagrees(chains: ["MockNode", "PROXY"], kind: .direct))
        XCTAssertTrue(ExitRouteAgreement.disagrees(chains: ["REJECT"], kind: .proxied(group: "PROXY", node: nil)))
        XCTAssertTrue(ExitRouteAgreement.disagrees(
            chains: ["NodeA", "GroupA"],
            kind: .proxied(group: "GroupA", node: "NodeB")))
        XCTAssertTrue(ExitRouteAgreement.disagrees(chains: ["REJECT"], kind: .direct))

        XCTAssertFalse(ExitRouteAgreement.disagrees(chains: ["DIRECT"], kind: .direct))
        XCTAssertFalse(ExitRouteAgreement.disagrees(chains: ["REJECT"], kind: .rejected))
        XCTAssertFalse(ExitRouteAgreement.disagrees(
            chains: ["MockNode", "PROXY"],
            kind: .proxied(group: "PROXY", node: "MockNode")))
        XCTAssertFalse(ExitRouteAgreement.disagrees(chains: ["PROXY"], kind: .proxied(group: "PROXY", node: nil)))
        // 无 chains 证据不算分歧（短命请求在 /connections 基本不可见）。
        XCTAssertFalse(ExitRouteAgreement.disagrees(chains: [], kind: .direct))
    }
}
