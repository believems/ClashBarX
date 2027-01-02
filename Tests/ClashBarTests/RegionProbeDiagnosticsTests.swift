import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L r19 B39 可诊断性：①未知原因细分（connectionFailed／noResponse 分界＋
/// URLError 码映射表）；②探测核拨号错误行解析与按组名反查；③脱敏保留最近一轮
/// 探测核日志（0600、全实测即删、不含 IP／域名／凭据）；④每轮摘要行。
final class RegionProbeDiagnosticsTests: XCTestCase {
    private let fixedCredential = RegionProbeCredential(username: "fixeduser", password: "fixedpass")

    // MARK: - ① URLError 码映射表（逐项）

    func testURLErrorCodeMappingTable() {
        let cases: [(URLError.Code, RegionProbeUnknownReason, String?)] = [
            (.timedOut, .timedOut, nil),
            (.cancelled, .cancelled, nil),
            (.cannotConnectToHost, .connectionFailed, "cannotConnectToHost"),
            (.cannotFindHost, .connectionFailed, "cannotFindHost"),
            (.networkConnectionLost, .connectionFailed, "networkConnectionLost"),
            (.dnsLookupFailed, .connectionFailed, "dnsLookupFailed"),
            (.secureConnectionFailed, .connectionFailed, "secureConnectionFailed"),
            (.serverCertificateUntrusted, .connectionFailed, "serverCertificateUntrusted"),
            (.serverCertificateHasBadDate, .connectionFailed, "serverCertificateInvalid"),
            (.serverCertificateHasUnknownRoot, .connectionFailed, "serverCertificateInvalid"),
            (.serverCertificateNotYetValid, .connectionFailed, "serverCertificateInvalid"),
            (.notConnectedToInternet, .connectionFailed, "URLError\(-1009)"),
        ]
        for (code, expectedReason, expectedToken) in cases {
            XCTAssertEqual(
                RegionProbeTransportFailureClassifier.reason(for: code),
                expectedReason,
                "URLError \(code) 的未知原因归类")
            XCTAssertEqual(
                RegionProbeTransportFailureClassifier.detailToken(for: code),
                expectedToken,
                "URLError \(code) 的细分短码")
        }
    }

    func testProberClassifiesConnectionFailureURLErrorWithDetail() async {
        let entry = RegionProbeNodeEntry(
            nodeName: "NodeA",
            identity: "id-a",
            groupName: "CBX-RP-G0",
            listenerName: "CBX-RP-L0",
            port: 18500,
            credential: self.fixedCredential)
        let prober = RegionNodeProber(
            entry: entry,
            expectedCountry: "US",
            ipv6Enabled: false,
            fetcher: URLErrorStubFetcher(error: URLError(.cannotConnectToHost)),
            rateBudget: RegionProbeRateBudget(),
            requestTimeout: 1)
        let outcome = await prober.probe()
        XCTAssertEqual(outcome.status, .unknown)
        XCTAssertEqual(outcome.ipv4Evidence?.state, .unknown(.connectionFailed))
        XCTAssertEqual(outcome.unknownReasonDetail, "cannotConnectToHost", "细分只存 URLError 码短名，不存地址")
        XCTAssertNil(outcome.ipv6Evidence)
    }

    func testProberClassifiesDNSLookupFailureAsConnectionFailed() async {
        let entry = RegionProbeNodeEntry(
            nodeName: "NodeA",
            identity: "id-a",
            groupName: "CBX-RP-G0",
            listenerName: "CBX-RP-L0",
            port: 18500,
            credential: self.fixedCredential)
        let prober = RegionNodeProber(
            entry: entry,
            expectedCountry: "US",
            ipv6Enabled: false,
            fetcher: URLErrorStubFetcher(error: URLError(.dnsLookupFailed)),
            rateBudget: RegionProbeRateBudget(),
            requestTimeout: 1)
        let outcome = await prober.probe()
        XCTAssertEqual(outcome.ipv4Evidence?.state, .unknown(.connectionFailed))
        XCTAssertEqual(outcome.unknownReasonDetail, "dnsLookupFailed")
    }

    func testEmptyResponseBodyRemainsNoResponse() async {
        // 空响应体＝noResponse（仅此一义）；连接类错误不再是 noResponse。
        let entry = RegionProbeNodeEntry(
            nodeName: "NodeA",
            identity: "id-a",
            groupName: "CBX-RP-G0",
            listenerName: "CBX-RP-L0",
            port: 18500,
            credential: self.fixedCredential)
        let prober = RegionNodeProber(
            entry: entry,
            expectedCountry: "US",
            ipv6Enabled: false,
            fetcher: EmptyBodyStubFetcher(),
            rateBudget: RegionProbeRateBudget(),
            requestTimeout: 1)
        let outcome = await prober.probe()
        XCTAssertEqual(outcome.ipv4Evidence?.state, .unknown(.noResponse))
        XCTAssertNil(outcome.unknownReasonDetail)
    }

    // MARK: - ② 拨号错误行解析

    func testDialErrorLineParserExtractsGroupAndCategory() {
        let lines = [
            #"time="2027-01-02 17:31:06.1" level=warning msg="[TCP] dial CBX-RP-G0 127.0.0.1:52344 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: dial tcp 192.0.2.1:443: connect: connection refused""#,
            #"time="2027-01-02 17:31:07.2" level=warning msg="[TCP] dial CBX-RP-G1 127.0.0.1:52345 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: dial tcp 192.0.2.2:443: i/o timeout""#,
            #"time="2027-01-02 17:31:08.3" level=warning msg="[TCP] dial CBX-RP-G2 127.0.0.1:52346 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: dns resolve failed: interface not found""#,
            #"time="2027-01-02 17:31:09.4" level=warning msg="[TCP] dial CBX-RP-G3 127.0.0.1:52347 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: tls: handshake failure""#,
            #"time="2027-01-02 17:31:10.5" level=info msg="[TCP] dial CBX-RP-G4 127.0.0.1:52348 --> probe-node.example.invalid:443""#,
            #"time="2027-01-02 17:31:11.6" level=warning msg="unrelated warning line""#,
        ]
        let findings = RegionProbeDialErrorLineParser.findings(in: lines)
        XCTAssertEqual(
            findings,
            [
                RegionProbeDialErrorLineParser.Finding(groupName: "CBX-RP-G0", category: .refused),
                RegionProbeDialErrorLineParser.Finding(groupName: "CBX-RP-G1", category: .timeout),
                RegionProbeDialErrorLineParser.Finding(groupName: "CBX-RP-G2", category: .resolveFailed),
                RegionProbeDialErrorLineParser.Finding(groupName: "CBX-RP-G3", category: .tls),
            ])
    }

    func testRunnerAttachesDialErrorDetailToUnknownOutcomes() async {
        // 会话日志（替身进程注入）→ 按组名反查节点 → 未知节点落 dial 细分（覆盖 URLError 短码）。
        let harness = RegionProbeHarness(nodeNames: ["NodeA"], fixedCredential: self.fixedCredential)
        harness.processLog.warningErrorLogLines = [
            #"time="2027-01-02 17:31:06.1" level=warning msg="[TCP] dial CBX-RP-G0 127.0.0.1:52344 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: dial tcp 192.0.2.1:443: connect: connection refused""#,
        ]
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { _ in URLErrorStubFetcher(error: URLError(.networkConnectionLost)) },
            dependencies: harness.dependencies)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 1)
        XCTAssertEqual(result.outcomes[0].status, .unknown)
        XCTAssertEqual(
            result.outcomes[0].unknownReasonDetail, "dial:refused",
            "探测核拨号错误类别应覆盖应用侧 URLError 短码（core 侧更具体）")
        XCTAssertEqual(result.outcomes[0].unknownReasonRawValue, RegionProbeUnknownReason.connectionFailed.rawValue)
        XCTAssertEqual(
            result.probeCoreLogLines.count, 1,
            "warning/error 行随运行结果外发（供落盘脱敏）")
    }

    // MARK: - ③ 脱敏与落盘

    func testSanitizerReplacesAddressesDomainsAndCredentials() {
        let lines = [
            #"time="2027-01-02 17:31:06.1" level=warning msg="[TCP] dial CBX-RP-G0 127.0.0.1:52344 --> probe-node.example.invalid:443 error: probe-node.example.invalid connect error: dial tcp 192.0.2.1:443: connect: connection refused""#,
            #"time="2027-01-02 17:31:07.2" level=warning msg="[TCP] dial CBX-RP-G1 [2001:db8::1]:53 --> probe-node.example.invalid:443 connect error: dns resolve failed: lookup probe-node.example.invalid: no such host""#,
            #"time="2027-01-02 17:31:08.3" level=error msg="fetch https://user:secret@example.invalid/data failed (Bearer dG9rZW50b2tlbg==) tls: failed""#,
        ]
        let sanitized = RegionProbeLogSanitizer.sanitize(lines)
        let joined = sanitized.joined(separator: "\n")
        // 不含 IP 字面量／域名／凭据。
        XCTAssertFalse(joined.contains("127.0.0.1"))
        XCTAssertFalse(joined.contains("192.0.2.1"))
        XCTAssertFalse(joined.contains("2001:db8"))
        XCTAssertFalse(joined.contains("example.invalid"))
        XCTAssertFalse(joined.contains("secret"))
        XCTAssertFalse(joined.contains("dG9rZW50b2tlbg=="))
        // 保留错误类别与组名序号。
        XCTAssertTrue(sanitized[0].contains("CBX-RP-G0"))
        XCTAssertTrue(sanitized[0].contains("connection refused"))
        XCTAssertTrue(sanitized[2].contains("tls"))
        XCTAssertTrue(joined.contains("<address>"))
        XCTAssertTrue(joined.contains("<credentials>"))
    }

    func testSanitizerReplacesCompressedIPv6Literals() {
        let lines = [
            #"time="2027-01-02 17:31:06.1" level=warning msg="[TCP] dial CBX-RP-G5 127.0.0.1:52350 --> 2001:db8::1:443 error: connect error: dial tcp 2001:db8::1:443: connect: connection refused""#,
            #"time="2027-01-02 17:31:07.2" level=warning msg="dns resolve failed: lookup ::1 i/o timeout (link-local fe80::1%en0)""#,
            #"time="2027-01-02 17:31:08.3" level=error msg="connect localhost:443 error: dial tcp 127.0.0.1:443: connect: connection refused""#,
        ]
        let sanitized = RegionProbeLogSanitizer.sanitize(lines)
        let joined = sanitized.joined(separator: "\n")
        // 压缩形 IPv6 一律替换为占位符（含 `::` 的十六进制冒号串、zone 与尾端口）。
        XCTAssertFalse(joined.contains("2001:db8::1"), "压缩形 IPv6 不得残留")
        XCTAssertFalse(joined.contains("::1"), "压缩形 IPv6 不得残留")
        XCTAssertFalse(joined.contains("fe80::1"), "含 zone 的链路本地地址不得残留")
        XCTAssertTrue(joined.contains("<address>"))
        // 不误伤普通日志词（无 `::` 的词不受影响）。
        XCTAssertTrue(joined.contains("level=warning"))
        XCTAssertTrue(joined.contains("level=error"))
        XCTAssertTrue(joined.contains("time="))
        XCTAssertTrue(joined.contains("error:"))
        XCTAssertTrue(sanitized[0].contains("CBX-RP-G5"))
        XCTAssertTrue(sanitized[0].contains("connection refused"))
        // 单标签主机名不在覆盖范围（Go 日志对 IPv6 目的采用方括号形态，压缩形裸串
        // 由本规则兜底；单标签按域名规则不命中——无点）。
        XCTAssertTrue(sanitized[2].contains("localhost:443"))
    }

    func testPersistProbeCoreLogWritesSanitizedFileWithOwnerOnlyPermissions() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("cbx-probe-log-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let unknownOutcome = RegionNodeProbeOutcome(
            nodeName: "NodeA",
            identity: "id-a",
            status: .unknown,
            ipv4Only: true,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(.connectionFailed)),
            ipv6Evidence: nil,
            sampledAt: Date(),
            port: 18500)
        let qualifiedOutcome = RegionNodeProbeOutcome(
            nodeName: "NodeB",
            identity: "id-b",
            status: .qualified,
            ipv4Only: true,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: nil,
            sampledAt: Date(),
            port: 18501)
        let lines = [
            #"level=warning msg="[TCP] dial CBX-RP-G0 127.0.0.1:52344 --> probe-node.example.invalid:443 error: connect: connection refused""#,
        ]

        // 存在未知节点：写脱敏行，权限 0600。
        AppViewModel.regionLockPersistProbeCoreLog(
            outcomes: [unknownOutcome, qualifiedOutcome],
            lines: lines,
            to: directory)
        let url = directory.appendingPathComponent("region-probe-last.log")
        let written = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(written.contains("connection refused"))
        XCTAssertFalse(written.contains("127.0.0.1"))
        XCTAssertFalse(written.contains("probe-node.example.invalid"))
        let permissions = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions]
            as? NSNumber
        XCTAssertEqual(permissions?.int16Value ?? 0, 0o600, "仅属主可读写")

        // 全实测：即删。
        AppViewModel.regionLockPersistProbeCoreLog(
            outcomes: [qualifiedOutcome],
            lines: lines,
            to: directory)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path), "全实测即删")
    }

    // MARK: - ④ 摘要行

    func testUnknownBreakdownGroupsByReasonAndDetail() {
        let outcomes = [
            Self.outcome(name: "A", status: .unknown, reason: .connectionFailed, detail: "dial:refused"),
            Self.outcome(name: "B", status: .unknown, reason: .connectionFailed, detail: "dial:refused"),
            Self.outcome(name: "C", status: .unknown, reason: .timedOut, detail: nil),
            Self.outcome(name: "D", status: .qualified, reason: nil, detail: nil),
        ]
        XCTAssertEqual(
            AppViewModel.regionLockProbeUnknownBreakdown(outcomes),
            "connectionFailed[dial:refused]×2、timedOut×1")
    }

    func testProbeSummaryMessageCarriesInterfaceNodesAndRetryOrdinal() {
        let outcomes = [
            Self.outcome(name: "A", status: .qualified, reason: nil, detail: nil),
            Self.outcome(name: "B", status: .unknown, reason: .connectionFailed, detail: "dial:refused"),
        ]
        let message = AppViewModel.regionLockProbeSummaryMessage(
            interfaceName: "en0",
            outcomes: outcomes,
            duration: 12.34,
            retryOrdinal: 2,
            t: { key, args in
                XCTAssertEqual(key, "log.region_lock.probe_summary")
                return String(format: "网卡=%@ 节点=%d 合格=%d 不合格=%d 未知=%d(%@) 耗时=%.1f 重试=%d/5", arguments: args)
            })
        XCTAssertEqual(message, "网卡=en0 节点=2 合格=1 不合格=0 未知=1(connectionFailed[dial:refused]×1) 耗时=12.3 重试=2/5")

        let unbound = AppViewModel.regionLockProbeSummaryMessage(
            interfaceName: nil,
            outcomes: [],
            duration: 1,
            retryOrdinal: 0,
            t: { _, _ in "unbound" })
        XCTAssertEqual(unbound, "unbound")
    }

    // MARK: - 账本细分字段

    func testAdmissionRecordDecodesWithoutUnknownReasonDetail() throws {
        // 旧账本（无 unknownReasonDetail 字段）解码为 nil（向后兼容）。
        let json = """
        {"schemaVersion":1,"identity":"id-a","country":"US","status":"qualified",
        "ipv4Only":true,"sampledAt":"2027-01-02T10:00:00Z","validUntil":"2027-01-02T16:00:00Z"}
        """
        let record = try JSONDecoder().decodeWithISO8601Dates(RegionAdmissionRecord.self, from: Data(json.utf8))
        XCTAssertEqual(record.identity, "id-a")
        XCTAssertNil(record.unknownReasonDetail)
    }

    func testAdmissionEntryRoundTripsUnknownReasonDetail() throws {
        let entry = RegionAdmissionEntry(
            identity: "id-b",
            country: nil,
            status: .unknown,
            ipv4Only: false,
            sampledAt: Date(),
            validUntil: nil,
            portHint: 18500,
            policyFingerprint: "fp",
            unknownReason: RegionProbeUnknownReason.connectionFailed.rawValue,
            unknownReasonDetail: "dial:resolveFailed")
        XCTAssertEqual(entry.unknownReasonDetail, "dial:resolveFailed")
        // 记账入参字段与记录字段一致（落账侧透传）。
        let record = RegionAdmissionRecord(
            schemaVersion: RegionAdmissionRecord.currentSchemaVersion,
            identity: entry.identity,
            country: entry.country,
            status: entry.status,
            ipv4Only: entry.ipv4Only,
            sampledAt: entry.sampledAt,
            validUntil: entry.validUntil,
            portHint: entry.portHint,
            policyFingerprint: entry.policyFingerprint,
            unknownReason: entry.unknownReason,
            unknownReasonDetail: entry.unknownReasonDetail)
        let data = try JSONEncoder().encodeWithISO8601Dates(record)
        let decoded = try JSONDecoder().decodeWithISO8601Dates(RegionAdmissionRecord.self, from: data)
        XCTAssertEqual(decoded.unknownReasonDetail, "dial:resolveFailed")
    }

    // MARK: - 夹具

    private static func outcome(
        name: String,
        status: RegionAdmissionStatus,
        reason: RegionProbeUnknownReason?,
        detail: String?) -> RegionNodeProbeOutcome
    {
        RegionNodeProbeOutcome(
            nodeName: name,
            identity: "id-\(name)",
            status: status,
            ipv4Only: true,
            ipv4Evidence: reason.map { RegionNodeFamilyEvidence(family: .ipv4, state: .unknown($0)) }
                ?? (status == .qualified
                    ? RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US"))
                    : nil),
            ipv6Evidence: nil,
            sampledAt: Date(),
            port: 18500,
            unknownReasonDetail: detail)
    }
}

/// 固定抛 URLError 的取数器替身。
final class URLErrorStubFetcher: ExitRegionFetching, @unchecked Sendable {
    private let error: URLError

    init(error: URLError) {
        self.error = error
    }

    func fetch(
        _ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse
    {
        throw self.error
    }
}

/// 200＋空响应体的取数器替身（noResponse 只表示空响应体）。
final class EmptyBodyStubFetcher: ExitRegionFetching, @unchecked Sendable {
    func fetch(
        _ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse
    {
        ExitRegionFetchResponse(
            statusCode: 200,
            body: Data("\n".utf8),
            finalURL: request.url ?? URL(string: "https://ipv4.icanhazip.com")!,
            headers: [:])
    }
}

extension JSONDecoder {
    fileprivate func decodeWithISO8601Dates<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        self.dateDecodingStrategy = .iso8601
        return try self.decode(type, from: data)
    }
}

extension JSONEncoder {
    fileprivate func encodeWithISO8601Dates(_ value: some Encodable) throws -> Data {
        self.dateEncodingStrategy = .iso8601
        return try self.encode(value)
    }
}
