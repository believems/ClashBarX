import Darwin
import Foundation
import XCTest
@testable import ClashBar

/// 设计稿 §5.2 V3 等价性验证通道（第一阶段）：同一份链接行分别经 App 解码与内核加载，
/// 比对节点名列表——数量相等、逐一相等（含 -01 重名后缀）；另按 V2 口径把 App 解码产物
/// 组成 inline 提供者交内核加载，断言节点数一致。默认跳过；仅
/// `CLASHBARX_REAL_CORE_TESTS=1` 运行。内核取无特权副本（CLASHBARX_TEST_MIHOMO 可覆盖；
/// 默认优先随包版本口径的 v1.19.36 副本），独立临时目录、回环随机端口、假地址
/// example.invalid、规则只有 MATCH,DIRECT，内核不发任何出站流量；结束确认无残留进程。
final class RegionProviderLinkEquivalenceIntegrationTests: XCTestCase {
    /// 内核来源：显式覆盖 → v1.19.36 副本（随包口径）→ v1.19.34 副本。
    private static func kernelURL() -> URL? {
        let override = ProcessInfo.processInfo.environment["CLASHBARX_TEST_MIHOMO"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = [
            (override?.isEmpty == false ? override : nil),
            "/private/tmp/cbx-mihomo-unpriv-36/mihomo",
            "/private/tmp/cbx-mihomo-unpriv/mihomo",
        ].compactMap(\.self)
        for path in candidates {
            let url = URL(fileURLWithPath: path)
            if FileManager.default.isExecutableFile(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    /// 内核版本输出（"Mihomo Meta v1.19.36 …"），用于 E11 旧式带填充变体的版本差异预期（§1.5）。
    private static func kernelVersion(kernel: URL) -> String {
        let process = Process()
        process.executableURL = kernel
        process.arguments = ["-v"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(decoding: data, as: UTF8.self)
    }

    /// v1.19.36 起内核解析带填充 `=` 的旧式整体 base64 ss（设计稿 §1.5）。
    private static func kernelAcceptsPaddedLegacySS(_ versionOutput: String) -> Bool {
        guard let range = versionOutput.range(of: "v1.19.") else { return false }
        let patch = versionOutput[range.upperBound...].prefix { $0.isNumber }
        return (Int(patch) ?? 0) >= 36
    }

    private let ssLine = "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.invalid:8388#US-ss-1"
    private let vmessLine =
        "vmess://eyJ2IjogIjIiLCAicHMiOiAiVVMtdm1lc3MtMSIsICJhZGQiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBvcnQiOiAiNDQzIiwgImlkIjogIjAwMDAwMDAwLTAwMDAtMDAwMC0wMDAwLTAwMDAwMDAwMDAwMCIsICJhaWQiOiAiMCIsICJzY3kiOiAiYXV0byIsICJuZXQiOiAid3MiLCAidHlwZSI6ICJub25lIiwgImhvc3QiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBhdGgiOiAiLyIsICJ0bHMiOiAidGxzIiwgInNuaSI6ICJleGFtcGxlLmludmFsaWQiLCAiYWxwbiI6ICIifQ=="
    private let trojanLine = "trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=tcp#US-trojan-1"
    private let vlessLine =
        "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=tcp#US-vless-1"
    private let hy2Line = "hysteria2://password@example.invalid:443?sni=example.invalid&insecure=1#US-hy2-1"

    private var fiveSchemeText: String {
        [self.ssLine, self.vmessLine, self.trojanLine, self.vlessLine, self.hy2Line].joined(separator: "\n") + "\n"
    }

    /// 等价性夹具（第一阶段）：E1／E2／E14／E15／E11／重名后缀／传输层变体。
    /// E11 在 v1.19.34 上按设计稿 §1.5 收窄为两种变体（内核跳过带填充 `=` 的旧式形态，
    /// 等价性以内核实际加载集为比对基准；随包口径 v1.19.36 上三种变体全比）。
    private func equivalenceFixtures(kernelVersion: String) -> [(name: String, content: String)] {
        let base64Wrapped = Data(self.fiveSchemeText.utf8).base64EncodedString()
        var wrapped76 = ""
        var index = base64Wrapped.startIndex
        while index < base64Wrapped.endIndex {
            let end = base64Wrapped.index(index, offsetBy: 76, limitedBy: base64Wrapped.endIndex)
                ?? base64Wrapped.endIndex
            wrapped76 += base64Wrapped[index..<end] + "\n"
            index = end
        }
        let crlf = self.fiveSchemeText.replacingOccurrences(of: "\n", with: "\r\n")
        let duplicates = [self.ssLine, self.ssLine, self.trojanLine, self.trojanLine, self.hy2Line]
            .joined(separator: "\n") + "\n"
        let transports = [
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=ws&host=ws.example.invalid&path=%2Fws&ed=2048&eh=Sec-WebSocket-Protocol#vl-ws-ed",
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=grpc&serviceName=grpc-svc#vl-grpc",
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=xhttp&path=%2Fxh&host=xh.example.invalid&mode=auto#vl-xhttp",
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=httpupgrade&host=hu.example.invalid&path=%2Fup&ed=1024#vl-hu-ed",
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=reality&pbk=EF0pOQbqF6Upv0i3cX5mLmCTY3y44mXS-rOp6pqzPhA&sid=abcd&fp=chrome&packetEncoding=packet#vl-reality",
            "trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=ws&host=tw.example.invalid&path=%2Ftw&ed=2048#tr-ws-ed",
            "trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=grpc&serviceName=tr-grpc#tr-grpc",
            "hysteria2://password@example.invalid:4443,8443/?sni=example.invalid&insecure=1#hy2-hop",
            "hysteria2://password@example.invalid?obfs=salamander&obfs-password=obfspass&sni=example.invalid&alpn=h3,h2&up=100&down=200#hy2-default-port",
            "hysteria2+realm://token-1@example.invalid:443/realm-77?stun=a.example.invalid&stun=b.example.invalid#hy2-realm",
            "vmess://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=ws&host=vm.example.invalid&path=%2Fvm&packetEncoding=none#vm-aead",
        ].joined(separator: "\n") + "\n"

        let legacyPadded = "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-pad"
        let legacyNoPad = "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg#legacy-nopad"
        let legacyURLSafe = "ss://YWVzLTI1Ni1nY206cGF-c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-urlsafe"
        // v1.19.36（随包口径）三种变体全解析；v1.19.34 实测只解析无填充标准表变体
        // （带填充＝与 URL 安全表均跳过——后者与设计稿 §1.5 记录不符，以本次实测为准），
        // 等价性按内核实际加载集比对。
        let legacyText = Self.kernelAcceptsPaddedLegacySS(kernelVersion)
            ? [legacyPadded, legacyNoPad, legacyURLSafe].joined(separator: "\n") + "\n"
            : legacyNoPad + "\n"

        return [
            ("e1-uri", self.fiveSchemeText),
            ("e2-b64", base64Wrapped + "\n"),
            ("e14-crlf", crlf),
            ("e15-b64-wrapped", wrapped76),
            ("e11-legacy-ss", legacyText),
            ("duplicates", duplicates),
            ("transports", transports),
        ]
    }

    func testLinkDecodeMatchesKernelNodeNames() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        guard let kernel = Self.kernelURL() else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide the unpriv copies)")
        }
        let version = Self.kernelVersion(kernel: kernel)

        for fixture in self.equivalenceFixtures(kernelVersion: version) {
            let appNames = RegionProviderLinkDecoder.decode(fixture.content).nodes
                .compactMap { $0["name"] as? String }
            let kernelNames = try await Self.kernelProviderNodeNames(
                kernel: kernel, content: fixture.content)
            XCTAssertEqual(
                appNames, kernelNames,
                "V3 等价性（\(fixture.name)）：App 解码与内核加载的节点名列表逐一相等（含 -01 后缀）")
        }
    }

    /// V2：App 解码产物组成 inline 提供者，内核 `-t` 通过且实载节点数与解码数一致。
    func testDecodedNodesLoadAsInlineProvider() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBARX_REAL_CORE_TESTS"] == "1" else {
            throw XCTSkip("Set CLASHBARX_REAL_CORE_TESTS=1 to run the real-core sandbox")
        }
        guard let kernel = Self.kernelURL() else {
            throw XCTSkip(
                "No unprivileged mihomo binary (set CLASHBARX_TEST_MIHOMO or provide the unpriv copies)")
        }
        let fixtures = [
            self.fiveSchemeText,
            "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-pad\n"
                + "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg#legacy-nopad\n"
                + "ss://YWVzLTI1Ni1nY206cGF-c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-urlsafe\n",
        ]
        for content in fixtures {
            let nodes = RegionProviderLinkDecoder.decode(content).nodes
            // withoutEscapingSlashes：默认输出会把 / 转义为 \/，go-yaml 双引号转义表
            // 不含 \/（libyaml 才接受），内嵌 YAML 的 payload 必须不转义斜杠。
            let payload = try String(
                decoding: JSONSerialization.data(
                    withJSONObject: nodes, options: [.sortedKeys, .withoutEscapingSlashes]),
                as: UTF8.self)
            let yaml = """
            mode: rule
            log-level: silent
            proxy-providers:
              sub:
                type: inline
                payload: \(payload)
            proxy-groups:
              - name: POOL
                type: select
                use: [sub]
            rules:
              - MATCH,DIRECT
            """
            let names = try await Self.kernelProviderNodeNames(kernel: kernel, content: yaml)
            XCTAssertEqual(
                names.count, nodes.count,
                "V2 可加载性：inline 提供者实载节点数与 App 解码数一致（\(nodes.count) 节点）")
        }
    }

    // MARK: - 内核驱动

    /// 以 file 提供者（或传入的完整 YAML）装载内容，返回内核实载节点名列表。
    private static func kernelProviderNodeNames(kernel: URL, content: String) async throws -> [String] {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-link-equiv-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let isFullYAML = content.hasPrefix("mode:")
        let contentPath: String
        if isFullYAML {
            contentPath = directory.appendingPathComponent("config.yaml").path
            try Data(content.utf8).write(to: URL(fileURLWithPath: contentPath))
        } else {
            let providers = directory.appendingPathComponent("providers")
            try FileManager.default.createDirectory(at: providers, withIntermediateDirectories: true)
            try Data(content.utf8).write(to: providers.appendingPathComponent("sub.yaml"))
        }
        let configURL = directory.appendingPathComponent(isFullYAML ? "config.yaml" : "main.yaml")
        if !isFullYAML {
            let yaml = """
            mode: rule
            log-level: silent
            proxy-providers:
              sub:
                type: file
                path: providers/sub.yaml
            proxy-groups:
              - name: POOL
                type: select
                use: [sub]
            rules:
              - MATCH,DIRECT
            """
            try Data(yaml.utf8).write(to: configURL)
        }

        let test = Process()
        test.executableURL = kernel
        test.arguments = ["-t", "-f", configURL.path, "-d", directory.path]
        test.standardOutput = FileHandle.nullDevice
        test.standardError = FileHandle.nullDevice
        try test.run()
        var testStatus: Int32 = 0
        _ = waitpid(test.processIdentifier, &testStatus, 0)
        XCTAssertEqual(
            (testStatus >> 8) & 0xFF, 0, "mihomo -t should accept the provider config")

        let port = try LoopbackTestSupport.freeLoopbackPorts(from: 18700, count: 1)[0]
        let process = Process()
        process.executableURL = kernel
        process.arguments = [
            "-d", directory.path, "-f", configURL.path, "-ext-ctl", "127.0.0.1:\(port)",
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        // waitUntilExit 在子进程快速退出的竞态下可能永不返回（Foundation 退出通知
        // 依赖内部派发源）；与既有集成测试同法用 waitpid 轮询收割。
        defer {
            let pid = process.processIdentifier
            if process.isRunning {
                process.terminate()
            }
            if kill(pid, 0) == 0 {
                kill(pid, SIGKILL)
            }
        }

        let names: [String] = try await withThrowingTaskGroup(of: [String]?.self) { group in
            group.addTask {
                for _ in 0..<200 {
                    try? await Task.sleep(for: .milliseconds(100))
                    guard !Task.isCancelled else { return nil }
                    if let data = try? await Self.fetch(url: "http://127.0.0.1:\(port)/providers/proxies/sub"),
                       let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                       let proxies = json["proxies"] as? [[String: Any]]
                    {
                        return proxies.compactMap { $0["name"] as? String }
                    }
                }
                return nil
            }
            let first = try await group.next() ?? nil
            group.cancelAll()
            return first ?? []
        }
        if process.isRunning {
            process.terminate()
        }
        await Self.waitForExit(pid: process.processIdentifier)
        return names
    }

    /// waitpid WNOHANG 轮询等待子进程退出并收割（避免 Foundation waitUntilExit 的
    /// 退出通知竞态；与 RegionExitProbeIntegrationTests 同法）。
    private static func waitForExit(pid: Int32, timeout: TimeInterval = 15) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            var status: Int32 = 0
            let reaped = waitpid(pid, &status, WNOHANG)
            if reaped == pid || (reaped == -1 && errno == ECHILD) { return }
            if kill(pid, 0) != 0, errno == ESRCH { return }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private static func fetch(url: String) async throws -> Data {
        guard let target = URL(string: url) else { throw URLError(.badURL) }
        var request = URLRequest(url: target)
        request.timeoutInterval = 2
        let (data, _) = try await URLSession(configuration: .ephemeral).data(for: request)
        return data
    }
}
