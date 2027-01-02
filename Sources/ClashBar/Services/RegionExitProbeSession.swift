import AppKit
import Darwin
import Foundation
import Network
import ProxyHelperShared
import SystemConfiguration

// v1.5 件L L2.2（CORE_UPGRADE_SPEC r14）：隔离探测会话——用同版本内核的无特权副本
// 在临时目录启动独立探测实例（复用 ServiceDirectSession 的副本复制、临时目录、进程
// 登记与退出清理机制，不复用其 DIRECT 路由或物理网卡强绑）。会话负责：端口分配与
// 换端口重试、配置提交、控制器就绪、组成员读回核对（必须恰为目标）、监听三态验证
// （无凭据 407／错误凭据 403／正确凭据 200），以及成功、取消、失败、退出时的回收与
// 按身份清理残留。纯逻辑（蓝图／端口规划／等价性）见 RegionExitProbeConfig。

// MARK: - 依赖协议

/// r19 D34：探测核出站绑定网卡判定——SCDynamicStore 全局 IPv4 主接口须为以太网／
/// Wi-Fi 硬件口（与 ServiceDirectSession.Network.physical() 同源但更严：不做
/// IPv4→IPv6 回退）。主口是 VPN（utun）等非硬件口时取不到→不绑定（探测核出站可能
/// 被主核 TUN 接管、经主核链二次代理——结论仍归属该节点，但依赖主核就绪，可能把
/// 可用节点判为未知）。每轮探测开始时重新判定，不跨轮缓存。
enum RegionProbeEgressInterfaceResolver {
    static func hardwareDefaultInterfaceName() -> String? {
        guard let store = SCDynamicStoreCreate(
            nil, "ClashBarX region probe egress" as CFString, nil, nil),
            let global = SCDynamicStoreCopyValue(
                store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
            let name = global["PrimaryInterface"] as? String,
            if_nametoindex(name) != 0
        else { return nil }
        let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
        let isHardwarePort = interfaces.contains {
            SCNetworkInterfaceGetBSDName($0) as String? == name
                && [kSCNetworkInterfaceTypeEthernet as String, kSCNetworkInterfaceTypeIEEE80211 as String]
                .contains(SCNetworkInterfaceGetInterfaceType($0) as String?)
        }
        return isHardwarePort ? name : nil
    }
}

/// 探测目录 geodata 供给结果（C1 复验）：复制成功的文件名清单（缺失判定在会话层，
/// 按配置是否引用 geodata 而定）。
struct RegionProbeGeodataSupply: Equatable, Sendable {
    /// 复制进探测目录的 geodata 文件名（源目录实际存在的）。
    var copiedFileNames: [String] = []

    var isEmpty: Bool { self.copiedFileNames.isEmpty }
}

/// 探测内核进程控制：一次实例一个（换端口重试＝销毁重建）。目录、副本与登记由实现负责。
protocol RegionProbeCoreProcessControlling: Sendable {
    /// 复制无特权内核副本、写配置并启动；preflight 为真时先做与运行同 `-d` 的 `-t` 预检；
    /// geodataDirectory 为真时把主核 -d 目录内的 geodata 文件复制进探测目录（缺失跳过）。
    /// 返回 geodata 供给清单（诊断留痕用）。抛错＝启动失败（调用方按未知处置，不影响主核）。
    func launch(
        binary: URL,
        configYAML: String,
        preflight: Bool,
        geodataDirectory: URL?) async throws -> RegionProbeGeodataSupply

    var processIdentifier: Int32? { get }
    var isRunning: Bool { get }

    /// r19 B39②③：运行日志的 warning／error 行（行数封顶；须在 terminate 前读取——
    /// 目录随进程回收）。缺省空（测试替身）。
    func readWarningErrorLogLines() -> [String]

    /// 终止进程、等待退出、摘除登记并删除私有临时目录。
    func terminate() async
}

extension RegionProbeCoreProcessControlling {
    func readWarningErrorLogLines() -> [String] { [] }
}

/// 探测实例控制器客户端（回环＋secret 鉴权）。
protocol RegionProbeControlling: Sendable {
    /// GET /version：就绪探测。
    func version() async throws -> String

    /// GET /proxies/{组} 的 all 数组（组不存在或解析失败抛错）。
    func groupMembers(_ groupName: String) async throws -> [String]?
}

/// 监听三态验证原语：向 127.0.0.1:port 发 HTTP CONNECT 并读状态码；
/// authorization 为 nil 时不带凭据。返回 nil＝连接失败／超时／应答不可解析。
protocol RegionProbeListenerVerifying: Sendable {
    func connectStatusCode(
        port: Int,
        authorization: String?,
        target: String,
        timeout: TimeInterval) async -> Int?
}

/// 端口本地预筛（试绑定）；只是预筛，不是占用证明。
protocol RegionProbePortChecking: Sendable {
    func isLocallyAvailable(_ port: Int) -> Bool
}

// MARK: - 默认实现

/// 本地试绑定预筛（与 ServiceDirectSession.unusedLoopbackPort 同一手法；只探测不占用）。
struct RegionProbeLoopbackPortChecker: RegionProbePortChecking {
    func isLocallyAvailable(_ port: Int) -> Bool {
        guard (1...65535).contains(port) else { return false }
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = UInt16(port).bigEndian
        address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0
            }
        }
    }
}

/// 探测实例控制器客户端（http 回环＋Bearer secret；不带代理字典）。
final class RegionProbeControllerClient: RegionProbeControlling, @unchecked Sendable {
    private let session: URLSession
    private let port: Int
    private let secret: String

    init(port: Int, secret: String) {
        self.port = port
        self.secret = secret
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: 4,
            timeoutIntervalForResource: 8))
        // 控制器是本机回环的基础设施流量：显式禁用系统代理，避免系统代理例外表
        // 不含本机地址时把 Bearer secret 经代理外发（对齐 NetworkMonitorService）。
        configuration.connectionProxyDictionary = [:]
        self.session = URLSession(configuration: configuration)
    }

    func version() async throws -> String {
        struct Payload: Decodable {
            let version: String?
        }
        return try await self.get("/version") { data in
            try JSONDecoder().decode(Payload.self, from: data).version ?? ""
        }
    }

    func groupMembers(_ groupName: String) async throws -> [String]? {
        struct Payload: Decodable {
            let all: [String]?
        }
        let pathSegment = groupName.addingPercentEncoding(
            withAllowedCharacters: Self.pathAllowed) ?? groupName
        return try await self.get("/proxies/\(pathSegment)") { data in
            try JSONDecoder().decode(Payload.self, from: data).all
        }
    }

    private static let pathAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    private func get<T>(_ path: String, parse: (Data) throws -> T) async throws -> T {
        guard let url = URL(string: "http://127.0.0.1:\(self.port)\(path)") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(self.secret)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 4
        let (data, response) = try await self.session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try parse(data)
    }

    deinit {
        self.session.invalidateAndCancel()
    }
}

/// 三态验证的 NWConnection 实现：TCP 连 127.0.0.1:port → 发 CONNECT（可选
/// Proxy-Authorization）→ 读响应首行并解析状态码；带看门狗，连接失败／超时返回 nil。
struct NWConnectionProxyHandshakeProber: RegionProbeListenerVerifying {
    func connectStatusCode(
        port: Int,
        authorization: String?,
        target: String,
        timeout: TimeInterval) async -> Int?
    {
        await withCheckedContinuation { (continuation: CheckedContinuation<Int?, Never>) in
            guard let endpointPort = NWEndpoint.Port(rawValue: UInt16(clamping: port)) else {
                continuation.resume(returning: nil)
                return
            }
            let state = ProxyHandshakeState(continuation: continuation)
            let queue = DispatchQueue(label: "com.clashbarx.region-probe-handshake")
            let parameters = NWParameters(tls: nil, tcp: NWProtocolTCP.Options())
            let connection = NWConnection(
                to: .hostPort(host: NWEndpoint.Host("127.0.0.1"), port: endpointPort),
                using: parameters)
            connection.stateUpdateHandler = { connectionState in
                switch connectionState {
                case .ready:
                    state.bind(connection)
                    state.sendHandshake(
                        connection: connection,
                        target: target,
                        authorization: authorization)
                case .failed, .cancelled:
                    state.complete(nil)
                case .waiting, .preparing, .setup:
                    break
                @unknown default:
                    break
                }
            }
            let watchdog = DispatchWorkItem {
                state.complete(nil)
                connection.cancel()
            }
            state.setWatchdog(watchdog)
            queue.asyncAfter(deadline: .now() + Double(max(1, timeout)), execute: watchdog)
            connection.start(queue: queue)
        }
    }
}

/// 握手状态盒：串行队列回调与 async 等待方之间的同步点。
private final class ProxyHandshakeState: @unchecked Sendable {
    private let lock = NSLock()
    private let continuation: CheckedContinuation<Int?, Never>
    private var watchdog: DispatchWorkItem?
    private weak var connection: NWConnection?
    private var buffer = Data()
    private var finished = false

    init(continuation: CheckedContinuation<Int?, Never>) {
        self.continuation = continuation
    }

    func setWatchdog(_ workItem: DispatchWorkItem) {
        self.lock.lock()
        self.watchdog = workItem
        self.lock.unlock()
    }

    func bind(_ connection: NWConnection) {
        self.lock.lock()
        self.connection = connection
        self.lock.unlock()
    }

    func sendHandshake(connection: NWConnection, target: String, authorization: String?) {
        var request = "CONNECT \(target) HTTP/1.1\r\nHost: \(target)\r\n"
        if let authorization {
            request += "Proxy-Authorization: \(authorization)\r\n"
        }
        request += "\r\n"
        connection.send(
            content: request.data(using: .utf8),
            contentContext: .defaultMessage,
            isComplete: true,
            completion: .contentProcessed { [weak self] _ in
                self?.startReceiving(connection: connection)
            })
    }

    private func startReceiving(connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                let text = self.lock.withLock { () -> String? in
                    self.buffer.append(data)
                    return String(bytes: self.buffer, encoding: .utf8)
                }
                // 首行未凑齐（含多字节字符被截断）时继续收。
                if let text {
                    switch Self.parseFirstLine(text) {
                    case let .code(code):
                        self.complete(code)
                        return
                    case .invalid:
                        self.complete(nil)
                        return
                    case .needMore:
                        break
                    }
                }
            }
            if error != nil || isComplete {
                self.complete(nil)
                return
            }
            self.startReceiving(connection: connection)
        }
    }

    private enum LineOutcome {
        case needMore
        case code(Int)
        case invalid
    }

    private static func parseFirstLine(_ text: String) -> LineOutcome {
        guard let terminator = text.range(of: "\r\n") else {
            return text.count > 8192 ? .invalid : .needMore
        }
        let line = String(text[..<terminator.lowerBound])
        let parts = line.split(separator: " ")
        guard parts.count >= 2, let code = Int(parts[1]), (100...599).contains(code) else {
            return .invalid
        }
        return .code(code)
    }

    func complete(_ code: Int?) {
        self.lock.lock()
        guard !self.finished else {
            self.lock.unlock()
            return
        }
        self.finished = true
        self.watchdog?.cancel()
        let continuation = self.continuation
        let connection = self.connection
        self.lock.unlock()
        connection?.cancel()
        continuation.resume(returning: code)
    }
}

// MARK: - 无特权内核进程

/// 探测内核进程错误。
enum RegionProbeCoreProcessError: Error, Equatable {
    /// 预检失败；携带内核 -t 输出中的 `level=error msg=...` 行（末尾若干行，不含凭据）。
    case preflightFailed(coreErrorLines: [String])
    case preflightTimedOut
    case launchFailed
    case copyCarriesPrivilegeBits
}

/// 节点核验启动类失败与合成适配的可诊断上下文（l4-probe-dns）：预检失败的内核错误行、
/// 合成配置剔除的按域策略 rule-set: 键数与缺失的 geodata 文件——节点结果仍按
/// unknown(startupFailed) 归账，诊断只随会话／运行结果外发供编排层留痕，不进账本。
struct RegionProbeStartupDiagnostics: Equatable, Sendable {
    /// mihomo -t 输出中的 `level=error msg=...` 行（末尾若干行；不含凭据）。
    var preflightCoreErrorLines: [String] = []
    /// 合成探测配置时剔除的按域策略 rule-set: 键数量。
    var droppedRuleSetPolicyKeyCount = 0
    /// 配置引用 geosite 而主核目录未供给的 geodata 文件名（C1：探测内核会自行下载或预检失败）。
    var missingGeodataFileNames: [String] = []

    var isEmpty: Bool {
        self.preflightCoreErrorLines.isEmpty && self.droppedRuleSetPolicyKeyCount == 0
            && self.missingGeodataFileNames.isEmpty
    }

    /// 去重签名（M1 复验）：内核错误行剥离 time="..." 前缀后按序拼接——同一错误重复
    /// 失败的时间戳不同仍视为同一内容；剔除键数与缺失 geodata 一并计入。
    var logDeduplicationSignature: String {
        self.preflightCoreErrorLines.map { Self.strippingTimePrefix($0) }
            .joined(separator: "\u{1F}")
            + "#\(self.droppedRuleSetPolicyKeyCount)"
            + "#\(self.missingGeodataFileNames.joined(separator: "\u{1F}"))"
    }

    /// 剥离内核错误行的 time="..." 前缀及其后空白（时间戳不参与「同一内容」判定）。
    private static func strippingTimePrefix(_ line: String) -> String {
        guard line.hasPrefix("time=\""),
              let closingQuote = line.dropFirst(6).firstIndex(of: "\"")
        else { return line }
        return String(line[line.index(after: closingQuote)...])
            .trimmingCharacters(in: .whitespaces)
    }
}

/// 无特权内核副本进程：私有临时目录（clashbar-region-probe-*）、副本复制（chmod 700，
/// 拒绝 setuid／sgid 位）、配置与身份文件落盘、进程登记（与 ServiceDirectSession 共用
/// liveSessionProcessIdentifiers 注册表）、退出观察与清理。每次 launch 一个实例；
/// 换端口重试由会话销毁重建。
final class RegionProbeCoreProcess: RegionProbeCoreProcessControlling, @unchecked Sendable {
    static let directoryPrefix = "clashbar-region-probe-"
    static let identityFileName = "probe-identity.json"

    private let lock = NSLock()
    private let launchQueue = DispatchQueue(
        label: "com.clashbarx.region-probe-core.launch", qos: .userInitiated)
    private let fileManager = FileManager.default
    /// 私有临时目录的父目录（生产＝系统临时目录；测试可注入独立子目录，M-4）。
    private let parentDirectory: URL
    private nonisolated(unsafe) var process: Process?
    private nonisolated(unsafe) var directory: URL?
    private nonisolated(unsafe) var logHandle: FileHandle?
    private nonisolated(unsafe) var terminationObserver: NSObjectProtocol?

    var processIdentifier: Int32? {
        self.lock.withLock { self.process?.processIdentifier }
    }

    var isRunning: Bool {
        self.lock.withLock { self.process?.isRunning ?? false }
    }

    /// B39②③：core.log 的 level=warning／level=error 行（末尾封顶，防异常刷屏）。
    func readWarningErrorLogLines() -> [String] {
        let directory = self.lock.withLock { self.directory }
        guard let directory else { return [] }
        return Self.warningErrorLines(fromLogAt: directory.appendingPathComponent("core.log"))
    }

    private static func warningErrorLines(fromLogAt url: URL) -> [String] {
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8)
        else { return [] }
        return text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0) }
            .filter { $0.contains("level=warning") || $0.contains("level=error") }
            .suffix(Self.runtimeWarningErrorLineLimit)
    }

    /// 运行期日志保留行数上限。
    private static let runtimeWarningErrorLineLimit = 200

    init(parentDirectory: URL = FileManager.default.temporaryDirectory) {
        self.parentDirectory = parentDirectory
    }

    func launch(
        binary: URL,
        configYAML: String,
        preflight: Bool,
        geodataDirectory: URL?) async throws -> RegionProbeGeodataSupply
    {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<
            RegionProbeGeodataSupply,
            Error,
        >) in
            self.launchQueue.async {
                do {
                    let supply = try self.performLaunch(
                        binary: binary,
                        configYAML: configYAML,
                        preflight: preflight,
                        geodataDirectory: geodataDirectory)
                    continuation.resume(returning: supply)
                } catch {
                    self.teardown(removingDirectory: true)
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func performLaunch(
        binary: URL,
        configYAML: String,
        preflight: Bool,
        geodataDirectory: URL?) throws -> RegionProbeGeodataSupply
    {
        let directory = self.parentDirectory
            .appendingPathComponent("\(Self.directoryPrefix)\(UUID().uuidString)")
        try self.fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        // 目录在创建后立即登记：任何失败路径都按登记目录回收（teardown）。
        self.lock.lock()
        self.directory = directory
        self.lock.unlock()
        let configURL = directory.appendingPathComponent("config.yaml")
        try configYAML.data(using: .utf8)?.write(to: configURL, options: .atomic)

        // 复制无特权副本（ServiceDirectSession 的复制机制：chmod 700）；setuid/sgid 位拒绝。
        let copy = try ServiceDirectSession.copyUnprivilegedBinary(binary, into: directory)
        let attributes = try self.fileManager.attributesOfItem(atPath: copy.path)
        let permissions = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0
        guard permissions & 0o6000 == 0, permissions & 0o777 == 0o700 else {
            throw RegionProbeCoreProcessError.copyCarriesPrivilegeBits
        }

        // C1（复验）：主核 -d 目录内的 geodata 复制进探测目录（按域策略可能引用 geosite:，
        // 目录缺 geodata 时内核会直连下载——设计意图外的外联流量且预检可能失败）。
        let geodataSupply = Self.copyGeodataFiles(from: geodataDirectory, into: directory)

        if preflight {
            try Self.runPreflightTest(copy: copy, configPath: configURL.path, directoryPath: directory.path)
        }

        let logURL = directory.appendingPathComponent("core.log")
        self.fileManager.createFile(atPath: logURL.path, contents: nil)
        let logHandle = try FileHandle(forWritingTo: logURL)
        let process = Process()
        process.executableURL = copy
        process.arguments = ["-d", directory.path, "-f", configURL.path]
        process.standardOutput = logHandle
        process.standardError = logHandle
        // 不继承环境代理设置；独立 HOME 隔离运行目录（同 ServiceDirectSession）。
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": directory.path]
        do {
            try process.run()
        } catch {
            try? logHandle.close()
            throw RegionProbeCoreProcessError.launchFailed
        }

        self.lock.lock()
        self.process = process
        self.directory = directory
        self.logHandle = logHandle
        self.lock.unlock()

        ServiceDirectSession.trackLiveSession(pid: process.processIdentifier)
        let identity = IdentityFile(pid: process.processIdentifier)
        if let data = try? JSONEncoder().encode(identity) {
            try? data.write(to: directory.appendingPathComponent(Self.identityFileName), options: .atomic)
        }
        self.terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: nil)
        { [weak self] _ in
            guard let self else { return }
            if self.isRunning { kill(self.process?.processIdentifier ?? 0, SIGKILL) }
            self.teardown(removingDirectory: true)
        }
        return geodataSupply
    }

    /// geodata 文件判定（C1 复验）：主核 -d 目录内名字以 geo 开头（大小写不敏感）或
    /// .mmdb 结尾的文件（GeoSite.dat／GeoIP.dat／geoip.metadb／GeoLite2-*.mmdb／
    /// country.mmdb／ASN.mmdb 全覆盖）；其余文件不复制。
    private static func isGeodataFileName(_ name: String) -> Bool {
        let lowercased = name.lowercased()
        return lowercased.hasPrefix("geo") || lowercased.hasSuffix(".mmdb")
    }

    /// 主核 -d 目录 → 探测目录的 geodata 复制：源目录缺文件即跳过（缺失判定由会话层
    /// 按配置是否引用 geodata 记诊断）；复制失败不阻断启动。
    private static func copyGeodataFiles(from source: URL?, into directory: URL) -> RegionProbeGeodataSupply {
        guard let source,
              let names = try? FileManager.default.contentsOfDirectory(atPath: source.path)
        else { return RegionProbeGeodataSupply() }
        var supply = RegionProbeGeodataSupply()
        for name in names where self.isGeodataFileName(name) {
            let destination = directory.appendingPathComponent(name)
            if (try? FileManager.default.copyItem(
                at: source.appendingPathComponent(name), to: destination)) != nil
            {
                supply.copiedFileNames.append(name)
            }
        }
        return supply
    }

    private struct IdentityFile: Codable {
        let pid: Int32
    }

    private static func runPreflightTest(copy: URL, configPath: String, directoryPath: String) throws {
        // -t 预检必须与实际运行使用同一 -d（r11：不同 -d 会假阳性／假阴性）。
        // l4-probe-dns：输出落目录内 preflight.log 而非 /dev/null（旧实现丢弃输出，真实
        // 拒绝原因无处可查，界面只看到「已被地区锁定阻断」）——失败时保留内核
        // level=error 行进诊断；写文件不占管道缓冲，无读端死锁风险。
        let process = Process()
        process.executableURL = copy
        process.currentDirectoryURL = URL(fileURLWithPath: directoryPath)
        process.arguments = ["-t", "-f", configPath, "-d", directoryPath]
        let logURL = URL(fileURLWithPath: directoryPath).appendingPathComponent("preflight.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let logHandle = try? FileHandle(forWritingTo: logURL)
        process.standardOutput = logHandle ?? FileHandle.nullDevice
        process.standardError = logHandle ?? FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            try? logHandle?.close()
            throw RegionProbeCoreProcessError.launchFailed
        }
        let didExit = Self.waitforExit(process, timeout: 30)
        if !didExit {
            process.terminate()
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            _ = Self.waitforExit(process, timeout: 1)
            try? logHandle?.close()
            throw RegionProbeCoreProcessError.preflightTimedOut
        }
        try? logHandle?.close()
        guard process.terminationStatus == 0 else {
            throw RegionProbeCoreProcessError.preflightFailed(
                coreErrorLines: Self.coreErrorLines(fromLogAt: logURL))
        }
    }

    /// 预检日志里的内核 `level=error msg=...` 行（末尾若干行、逐行封顶）：只保留错误行，
    /// 不含凭据（配置内只有假地址与本机路径，凭据不进内核错误输出）。
    private static func coreErrorLines(fromLogAt url: URL) -> [String] {
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8)
        else { return [] }
        return text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { $0.contains("level=error") }
            .suffix(Self.preflightCoreErrorLineLimit)
            .map { line in
                line.count > Self.preflightCoreErrorLineCharacterLimit
                    ? String(line.prefix(Self.preflightCoreErrorLineCharacterLimit))
                    : line
            }
    }

    /// 预检诊断保留的错误行数与单行长度上限（防异常形态下刷屏）。
    private static let preflightCoreErrorLineLimit = 8
    private static let preflightCoreErrorLineCharacterLimit = 500

    private static func waitforExit(_ process: Process, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }
        return !process.isRunning
    }

    func terminate() async {
        let process = self.lock.withLock { self.process }
        guard let process else { return }
        if process.isRunning { process.terminate() }
        await ServiceProbeProcess.waitForExit(process)
        self.teardown(removingDirectory: true)
    }

    private func teardown(removingDirectory: Bool) {
        self.lock.lock()
        let process = self.process
        let directory = self.directory
        let logHandle = self.logHandle
        let observer = self.terminationObserver
        self.process = nil
        self.directory = nil
        self.logHandle = nil
        self.terminationObserver = nil
        self.lock.unlock()

        if let observer { NotificationCenter.default.removeObserver(observer) }
        if let process, process.processIdentifier > 0 {
            ServiceDirectSession.untrackLiveSession(pid: process.processIdentifier)
        }
        try? logHandle?.close()
        if removingDirectory, let directory {
            try? self.fileManager.removeItem(at: directory)
        }
    }

    deinit {
        if let process = self.process, process.isRunning {
            kill(process.processIdentifier, SIGKILL)
        }
        if let process = self.process, process.processIdentifier > 0 {
            ServiceDirectSession.untrackLiveSession(pid: process.processIdentifier)
        }
        try? self.logHandle?.close()
        if let directory = self.directory {
            try? self.fileManager.removeItem(at: directory)
        }
        if let terminationObserver {
            NotificationCenter.default.removeObserver(terminationObserver)
        }
    }
}

// MARK: - 会话编排

/// 会话选项。
struct RegionProbeSessionOptions: Sendable {
    /// 端口窗口（基址 17920＝设计稿 L2.2.3；任务书正文曾写 17950，以设计稿为准）。
    var portWindow = RegionProbePortWindow.standard
    /// 起核或重载后的验证轮数上限（端口被抢换端口重试）。
    var maxVerificationRounds = 3
    /// 控制器就绪超时。
    var controllerReadyTimeout: TimeInterval = 15
    /// 单次 CONNECT 验证超时。
    var connectTimeout: TimeInterval = 5
    /// 正确凭据 CONNECT 的目标（生产＝IPv4 回显服务；回环沙箱＝本地模拟上游）。
    var connectTarget = "ipv4.icanhazip.com:443"
    /// 起核前 `-t` 预检（与运行同 `-d`）。
    var preflightConfigTest = true
    /// 主核 -d 目录（geodata 供给源；nil＝无源，跳过复制）。
    var geodataDirectory: URL?
    /// r19 D34：探测核出站绑定的网卡名（nil＝不绑定；由运行器按轮判定注入）。
    var egressInterfaceName: String?
}

/// 会话依赖集合（生产 `live`；测试逐项替身）。
struct RegionProbeSessionDependencies: Sendable {
    let makeProcess: @Sendable () -> any RegionProbeCoreProcessControlling
    let makeController: @Sendable (_ port: Int, _ secret: String) -> any RegionProbeControlling
    let listenerVerifier: any RegionProbeListenerVerifying
    let portChecker: any RegionProbePortChecking
    let credentialGenerator: any RegionProbeCredentialGenerating
    /// 等价性比对（nil＝相等比较）；参数为（实际嵌入环境，主核摘要）。
    let equivalenceJudge: (@Sendable (RegionProbeEnvironmentSummary, RegionProbeEnvironmentSummary) -> Bool)?
    let allocateControllerPort: @Sendable () throws -> Int

    static let live = RegionProbeSessionDependencies(
        makeProcess: { RegionProbeCoreProcess() },
        makeController: { port, secret in RegionProbeControllerClient(port: port, secret: secret) },
        listenerVerifier: NWConnectionProxyHandshakeProber(),
        portChecker: RegionProbeLoopbackPortChecker(),
        credentialGenerator: RegionProbeRandomCredentialGenerator(),
        equivalenceJudge: nil,
        allocateControllerPort: { try ServiceDirectSession.unusedLoopbackPort() })
}

/// 已就绪节点的探测入口：经（127.0.0.1:port＋凭据）发出的请求只经该节点。
struct RegionProbeNodeEntry: Equatable, Sendable {
    let nodeName: String
    let identity: String
    let groupName: String
    let listenerName: String
    let port: Int
    let credential: RegionProbeCredential
}

/// 起核后单节点状态。
enum RegionProbeNodeStartupState: Equatable, Sendable {
    /// 组读回恰为目标且监听三态验证通过。
    case ready(RegionProbeNodeEntry)
    /// 组读回不等于目标（重名／成员异常——重名不猜）。
    case indeterminable
    /// 端口耗尽／冲突未决／启动失败等。
    case unknown(RegionProbeUnknownReason)
}

/// 单节点会话报告（含原始目标，供调度层带 identity 记账）。
struct RegionProbeSessionNodeReport: Equatable, Sendable {
    let node: RegionProbeTargetNode
    let state: RegionProbeNodeStartupState
}

/// 隔离探测会话：一批节点共用一个无特权内核实例。start 依序：预校验 → 端口规划 →
/// 配置提交 → 起核（`-t` 预检）→ 控制器就绪 → 组成员读回（必须恰为目标，否则不可判定）
/// → 监听三态验证（端口被抢则换端口重试，轮数上限后判未知）。启动失败不抛出而是按
/// 未知报告（不影响主核）；仅取消向上抛。close 在成功、取消、失败、退出时回收进程、
/// 端口与临时文件。
final class RegionExitProbeSession: @unchecked Sendable {
    let nodeReports: [RegionProbeSessionNodeReport]
    /// 拨号环境与主核等价是否可证；不可证时核验层一律判未知，不替换生产路径。
    let isDialEnvironmentEquivalent: Bool
    /// 本会话控制器（供后续纠偏取证复用；仅回环）。
    let controller: any RegionProbeControlling
    /// identity → 实际端口（端口提示回写账本）。
    let portHints: [String: Int]
    /// 启动类失败与合成适配的诊断上下文（供编排层留痕，不进账本）。
    let startupDiagnostics: RegionProbeStartupDiagnostics

    private let lock = NSLock()
    private nonisolated(unsafe) var currentProcess: (any RegionProbeCoreProcessControlling)?

    init(
        nodeReports: [RegionProbeSessionNodeReport],
        isDialEnvironmentEquivalent: Bool,
        controller: any RegionProbeControlling,
        currentProcess: (any RegionProbeCoreProcessControlling)?,
        startupDiagnostics: RegionProbeStartupDiagnostics = RegionProbeStartupDiagnostics())
    {
        self.nodeReports = nodeReports
        self.isDialEnvironmentEquivalent = isDialEnvironmentEquivalent
        self.controller = controller
        self.currentProcess = currentProcess
        self.startupDiagnostics = startupDiagnostics
        var hints: [String: Int] = [:]
        for report in nodeReports {
            if case let .ready(entry) = report.state {
                hints[report.node.identity] = entry.port
            }
        }
        self.portHints = hints
    }

    /// 就绪节点入口（稳定顺序）。
    var entries: [RegionProbeNodeEntry] {
        self.nodeReports.compactMap { report -> RegionProbeNodeEntry? in
            if case let .ready(entry) = report.state { return entry }
            return nil
        }
    }

    var processIdentifier: Int32? {
        self.lock.withLock { self.currentProcess?.processIdentifier }
    }

    func close() async {
        let process = self.lock.withLock { self.currentProcess }
        await process?.terminate()
    }

    /// B39②③：读取当前探测核运行日志的 warning／error 行（须在 close 前调用——
    /// close 会终止进程并删除临时目录）。
    func collectProbeCoreLogLines() -> [String] {
        let process = self.lock.withLock { self.currentProcess }
        return process?.readWarningErrorLogLines() ?? []
    }

    /// 错误凭据的固定头（三态验证用：任何无效凭据都应 403）。
    static let wrongAuthorizationHeader = "Basic \(Data("cbx-probe-wrong:wrong".utf8).base64EncodedString())"

    /// 启动一个探测会话。启动类失败（预检不过、进程起不来、控制器不就绪、控制器端口
    /// 分配失败）一律以节点级未知（startupFailed）返回，不抛出；仅任务取消向上抛。
    static func start(
        nodes: [RegionProbeTargetNode],
        binary: URL,
        mainEnvironment: RegionProbeEnvironmentSummary?,
        dependencies: RegionProbeSessionDependencies = .live,
        options: RegionProbeSessionOptions = RegionProbeSessionOptions()) async throws -> RegionExitProbeSession
    {
        let equivalence = RegionProbeEquivalence.assess(
            main: mainEnvironment,
            judge: dependencies.equivalenceJudge)

        // 预校验（纯逻辑）：空名、内置策略名、批内重名 → 不可判定（重名不猜：
        // filter 按名字匹配，同名节点无法区分，全部同名目标一并判不可判定）。
        let builtinNames: Set = ["DIRECT", "REJECT", "REJECT-DROP", "PASS", "GLOBAL", "COMPATIBLE"]
        var nameCounts: [String: Int] = [:]
        for node in nodes {
            nameCounts[node.name, default: 0] += 1
        }
        var plannable: [RegionProbeTargetNode] = []
        var states: [String: RegionProbeNodeStartupState] = [:]
        for node in nodes {
            let name = node.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty || builtinNames.contains(node.name) || (nameCounts[node.name] ?? 0) > 1 {
                states[node.name] = .indeterminable
            } else {
                plannable.append(node)
            }
        }

        let names = RegionProbeNameAllocator.allocate(nodeNames: plannable.map(\.name))
        var groupByNode: [String: String] = [:]
        var listenerByNode: [String: String] = [:]
        for (index, node) in plannable.enumerated() {
            groupByNode[node.name] = names.groups[index]
            listenerByNode[node.name] = names.listeners[index]
        }
        // 会话随机凭据与组名在重试轮间保持稳定，仅端口变化。
        var credentials: [String: RegionProbeCredential] = [:]
        for node in plannable {
            credentials[node.name] = dependencies.credentialGenerator.makeListenerCredential()
        }
        let controllerSecret = dependencies.credentialGenerator.makeControllerSecret()

        guard !plannable.isEmpty else {
            return RegionExitProbeSession(
                nodeReports: Self.orderedReports(nodes: nodes, states: states),
                isDialEnvironmentEquivalent: equivalence.isProven,
                controller: dependencies.makeController(0, controllerSecret),
                currentProcess: nil)
        }

        let scope = RegionProbeStartScope(
            nodes: nodes,
            plannable: plannable,
            states: states,
            binary: binary,
            environment: equivalence.embedded,
            isEquivalenceProven: equivalence.isProven,
            controller: dependencies.makeController(0, controllerSecret),
            controllerPort: 0,
            controllerSecret: controllerSecret,
            names: names,
            groupByNode: groupByNode,
            listenerByNode: listenerByNode,
            credentials: credentials,
            dependencies: dependencies,
            options: options)

        do {
            for round in 0..<max(1, options.maxVerificationRounds) {
                try Task.checkCancellation()
                let needsRetry = try await Self.runVerificationRound(scope: scope, round: round)
                if !needsRetry { break }
            }
        } catch {
            // 取消（或任何异常）向上抛前回收已起进程：无特权内核不随任务终止，
            // 不清理即泄漏进程与监听（I-7 逐节点取消检查揭出）。
            if let process = scope.currentProcess {
                await process.terminate()
                scope.currentProcess = nil
            }
            throw error
        }

        // 轮数耗尽仍未定局 → 端口冲突未知。
        for node in scope.plannable where scope.retryNames.contains(node.name) {
            scope.states[node.name] = .unknown(.portConflict)
        }

        return RegionExitProbeSession(
            nodeReports: Self.orderedReports(nodes: nodes, states: scope.states),
            isDialEnvironmentEquivalent: equivalence.isProven,
            controller: scope.controller,
            currentProcess: scope.currentProcess,
            startupDiagnostics: scope.startupDiagnostics)
    }

    /// 会话启动作用域：固定输入＋轮间状态（只在单次 start 任务内顺序访问）。
    private final class RegionProbeStartScope: @unchecked Sendable {
        let nodes: [RegionProbeTargetNode]
        let plannable: [RegionProbeTargetNode]
        let binary: URL
        let environment: RegionProbeEnvironmentSummary?
        /// 拨号环境与主核等价是否可证（不可证时三态验证跳过 correctAuth，I-2）。
        let isEquivalenceProven: Bool
        /// 当前轮控制器（随控制器端口逐轮重建，M-7）。
        var controller: any RegionProbeControlling
        var controllerPort: Int
        let controllerSecret: String
        let names: RegionProbeNameAllocator.Names
        let groupByNode: [String: String]
        let listenerByNode: [String: String]
        let credentials: [String: RegionProbeCredential]
        let dependencies: RegionProbeSessionDependencies
        let options: RegionProbeSessionOptions
        var states: [String: RegionProbeNodeStartupState]
        var portAssignments: [String: Int] = [:]
        var retryNames: Set<String> = []
        var cursor: Int
        var currentProcess: (any RegionProbeCoreProcessControlling)?
        /// 启动类失败与合成适配的诊断（轮间累积；末次合成的剔除键数＋预检错误行）。
        var startupDiagnostics = RegionProbeStartupDiagnostics()

        init(
            nodes: [RegionProbeTargetNode],
            plannable: [RegionProbeTargetNode],
            states: [String: RegionProbeNodeStartupState],
            binary: URL,
            environment: RegionProbeEnvironmentSummary?,
            isEquivalenceProven: Bool,
            controller: any RegionProbeControlling,
            controllerPort: Int,
            controllerSecret: String,
            names: RegionProbeNameAllocator.Names,
            groupByNode: [String: String],
            listenerByNode: [String: String],
            credentials: [String: RegionProbeCredential],
            dependencies: RegionProbeSessionDependencies,
            options: RegionProbeSessionOptions)
        {
            self.nodes = nodes
            self.plannable = plannable
            self.states = states
            self.binary = binary
            self.environment = environment
            self.isEquivalenceProven = isEquivalenceProven
            self.controller = controller
            self.controllerPort = controllerPort
            self.controllerSecret = controllerSecret
            self.names = names
            self.groupByNode = groupByNode
            self.listenerByNode = listenerByNode
            self.credentials = credentials
            self.dependencies = dependencies
            self.options = options
            self.cursor = options.portWindow.base
        }

        var configuredNodes: [RegionProbeTargetNode] {
            self.plannable.filter { self.portAssignments[$0.name] != nil }
        }

        /// 启动失败＝最后一轮进程不可用：清掉全部已配置节点的既有状态（含上一轮
        /// .ready——进程已终止，端口可能被他人抢占，陈旧条目不得外发凭据），
        /// 会话 entries 随之为空。
        func finalizeStartupFailure(_ nodes: [RegionProbeTargetNode]) {
            for node in nodes {
                // 已判 .indeterminable（重名／成员异常）保留更精确的原因（Min-2）。
                if let state = self.states[node.name], case .indeterminable = state { continue }
                self.states[node.name] = .unknown(.startupFailed)
            }
        }
    }

    /// 一轮验证：端口规划 → 配置提交 → 起核 → 控制器就绪 → 组成员读回 → 监听三态验证。
    /// 返回是否需要下一轮（端口被抢者换端口重试）；启动类失败按 startupFailed 定局。
    private static func runVerificationRound(
        scope: RegionProbeStartScope,
        round: Int) async throws -> Bool
    {
        // 控制器端口并入每轮重试：端口被占导致控制器不就绪时，下一轮换端口重建
        // （端口被占时内核不退出，M-7／评审）。
        do {
            scope.controllerPort = try scope.dependencies.allocateControllerPort()
            scope.controller = scope.dependencies.makeController(scope.controllerPort, scope.controllerSecret)
        } catch {
            scope.finalizeStartupFailure(scope.configuredNodes)
            return false
        }
        self.planRoundPorts(scope: scope, round: round)
        scope.retryNames = []
        let configuredNodes = scope.configuredNodes
        guard !configuredNodes.isEmpty else { return false }

        let blueprint = RegionExitProbeBlueprint(
            controllerPort: scope.controllerPort,
            controllerSecret: scope.controllerSecret,
            providerName: scope.names.provider,
            interfaceName: scope.options.egressInterfaceName,
            nodes: configuredNodes.map { node in
                RegionProbeBlueprintNode(
                    nodeName: node.name,
                    nodeJSON: node.nodeJSON,
                    identity: node.identity,
                    groupName: scope.groupByNode[node.name] ?? "",
                    listenerName: scope.listenerByNode[node.name] ?? "",
                    port: scope.portAssignments[node.name] ?? 0,
                    credential: scope.credentials[node.name] ?? RegionProbeCredential(username: "", password: ""))
            })
        let configComposition = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: blueprint,
            environment: scope.environment)
        scope.startupDiagnostics.droppedRuleSetPolicyKeyCount = configComposition.droppedRuleSetPolicyKeyCount

        // 换端口重试＝销毁重建进程：重启会撤掉全部监听，因此每轮配置包含**全部**拿到过
        // 端口的节点（已验证者保留端口并逐轮复验，仅被抢端口者换端口），最终状态以
        // 最后一轮仍在运行的进程为准。
        if let previous = scope.currentProcess {
            await previous.terminate()
            scope.currentProcess = nil
        }
        let process = scope.dependencies.makeProcess()
        do {
            let geodataSupply = try await process.launch(
                binary: scope.binary,
                configYAML: configComposition.yaml,
                preflight: scope.options.preflightConfigTest,
                geodataDirectory: scope.options.geodataDirectory)
            // C1（复验）：配置引用 geosite 而未获 GeoSite.dat 供给（主核 -d 目录缺失或
            // 无源）→ 诊断留痕（探测内核会自行下载，产生计划外外联流量且预检可能失败）。
            if configComposition.referencesGeodata,
               !geodataSupply.copiedFileNames.contains(where: { $0.lowercased() == "geosite.dat" })
            {
                scope.startupDiagnostics.missingGeodataFileNames = ["GeoSite.dat"]
            }
            scope.currentProcess = process
        } catch is CancellationError {
            await process.terminate()
            throw CancellationError()
        } catch {
            await process.terminate()
            // l4-probe-dns：预检失败的内核错误行进诊断（节点级仍按 startupFailed 归未知，
            // 不改账本口径），供编排层留痕 WARNING。
            if case let RegionProbeCoreProcessError.preflightFailed(coreErrorLines) = error {
                scope.startupDiagnostics.preflightCoreErrorLines = coreErrorLines
            }
            scope.finalizeStartupFailure(configuredNodes)
            return false
        }

        // 控制器就绪（端口被占时内核不退出、重载仍 204——就绪不等于监听生效，0.6）。
        do {
            try await Self.waitControllerReady(
                controller: scope.controller,
                timeout: scope.options.controllerReadyTimeout)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // 控制器不就绪（端口被占时内核不退出、重载仍 204）：轮数未耗尽 → 换控制器
            // 端口重试（与上方注释一致，Min-1）；已是最后一轮 → 按启动失败定局。
            if round + 1 < max(1, scope.options.maxVerificationRounds) {
                return true
            }
            scope.finalizeStartupFailure(configuredNodes)
            return false
        }

        try await self.readBackMembers(scope: scope, nodes: configuredNodes)
        try await self.verifyRoundListeners(scope: scope, nodes: configuredNodes)
        return !scope.retryNames.isEmpty
    }

    /// 端口规划：首轮全部节点（提示仅作尝试顺序）；重试轮只给被抢端口者换端口
    /// （提示已消耗，从游标续扫；已分配端口全部让开）。
    private static func planRoundPorts(scope: RegionProbeStartScope, round: Int) {
        let planInputs: [RegionProbeTargetNode] = round == 0
            ? scope.plannable
            : scope.plannable.compactMap { node in
                scope.retryNames.contains(node.name) && scope.portAssignments[node.name] != nil
                    ? RegionProbeTargetNode(name: node.name, nodeJSON: node.nodeJSON, identity: node.identity)
                    : nil
            }
        guard !planInputs.isEmpty else { return }
        let assignment = RegionProbePortPlanner.plan(
            nodes: planInputs,
            window: scope.options.portWindow,
            cursor: scope.cursor,
            taken: Set([scope.controllerPort] + Array(scope.portAssignments.values)),
            isLocallyAvailable: { scope.dependencies.portChecker.isLocallyAvailable($0) })
        scope.cursor = assignment.cursor
        for name in assignment.exhaustedNodes where scope.states[name] == nil {
            scope.states[name] = .unknown(.portExhausted)
        }
        for (name, port) in assignment.ports {
            scope.portAssignments[name] = port
        }
    }

    /// 组成员读回：必须恰为目标，否则该节点不可判定（重名不猜，重试无益）。
    /// 不可判定是终局；读回通过则清状态，交给本轮三态验证重判。
    private static func readBackMembers(
        scope: RegionProbeStartScope,
        nodes: [RegionProbeTargetNode]) async throws
    {
        for node in nodes {
            try Task.checkCancellation()
            if let state = scope.states[node.name], case .indeterminable = state { continue }
            let members = try? await scope.controller.groupMembers(scope.groupByNode[node.name] ?? "")
            scope.states[node.name] = members == [node.name] ? nil : .indeterminable
        }
    }

    /// 监听三态验证：无凭据 407、错凭据 403、正确凭据可建立 CONNECT（每次起核或重载后
    /// 都要做；端口被抢换端口重试）。
    private static func verifyRoundListeners(
        scope: RegionProbeStartScope,
        nodes: [RegionProbeTargetNode]) async throws
    {
        for node in nodes {
            try Task.checkCancellation()
            if let state = scope.states[node.name], case .indeterminable = state { continue }
            let port = scope.portAssignments[node.name] ?? 0
            let credential = scope.credentials[node.name] ?? RegionProbeCredential(username: "", password: "")
            let noAuth = await scope.dependencies.listenerVerifier.connectStatusCode(
                port: port,
                authorization: nil,
                target: scope.options.connectTarget,
                timeout: scope.options.connectTimeout)
            let wrongAuth = await scope.dependencies.listenerVerifier.connectStatusCode(
                port: port,
                authorization: Self.wrongAuthorizationHeader,
                target: scope.options.connectTarget,
                timeout: scope.options.connectTimeout)
            if !scope.isEquivalenceProven {
                // 等价性不可证（I-2）：跳过 correctAuth（那一步会经节点向 connectTarget
                // 建隧道，而结果已定为未知）；407／403 归属检查保留，归属成立即记
                // environmentUnequivalent，由核验层归未知。
                if noAuth == 407, wrongAuth == 403 {
                    scope.states[node.name] = .unknown(.environmentUnequivalent)
                } else {
                    scope.retryNames.insert(node.name)
                }
                continue
            }
            let correctAuth = await scope.dependencies.listenerVerifier.connectStatusCode(
                port: port,
                authorization: credential.proxyAuthorizationHeader,
                target: scope.options.connectTarget,
                timeout: scope.options.connectTimeout)
            switch RegionProbeListenerVerificationJudge.judge(
                noAuth: noAuth,
                wrongAuth: wrongAuth,
                correctAuth: correctAuth)
            {
            case .verified, .upstreamUnreachable:
                // 归属成立即可探测（上游不可达由核验层归未知）。
                scope.states[node.name] = .ready(RegionProbeNodeEntry(
                    nodeName: node.name,
                    identity: node.identity,
                    groupName: scope.groupByNode[node.name] ?? "",
                    listenerName: scope.listenerByNode[node.name] ?? "",
                    port: port,
                    credential: credential))
            case .notOwned:
                scope.retryNames.insert(node.name)
            }
        }
    }

    private static func orderedReports(
        nodes: [RegionProbeTargetNode],
        states: [String: RegionProbeNodeStartupState]) -> [RegionProbeSessionNodeReport]
    {
        nodes.map { node in
            RegionProbeSessionNodeReport(
                node: node,
                state: states[node.name] ?? .unknown(.startupFailed))
        }
    }

    private static func waitControllerReady(
        controller: any RegionProbeControlling,
        timeout: TimeInterval) async throws
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await (try? controller.version()) != nil { return }
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(150))
        }
        throw URLError(.timedOut)
    }
}

// MARK: - 残留清理

/// 残留清理（按身份）：扫描临时目录下 `clashbar-region-probe-*` 目录，读身份文件里的
/// 进程标识；存活且可执行文件位于该目录内 → 直接终止（无特权副本，无需授权）；已死亡
/// → 删目录；无身份文件的陈旧目录 → 删；仍在册且存活的会话（liveSessionProcessIdentifiers）
/// 跳过。
enum RegionProbeOrphanCleaner {
    struct Outcome: Equatable, Sendable {
        var removedDirectories: [String] = []
        var terminatedProcessIdentifiers: [Int32] = []
    }

    /// 一次扫描的输入。
    struct Scan: Sendable {
        let directory: URL
        /// 在册且存活的会话进程（liveSessionProcessIdentifiers）跳过。
        let protectedPids: Set<Int32>
        let processSnapshot: @Sendable (Int32) -> CoreProcessInfo?
        let isProcessRunning: @Sendable (Int32) -> Bool
        var now: Date = .init()
        /// 无身份文件目录的陈旧阈值（避免误删正在写入的新目录）。
        var unidentifiedDirectoryAge: TimeInterval = 3600
    }

    static func clean(_ scan: Scan) async -> Outcome {
        await Task.detached(priority: .utility) {
            Self.performClean(scan)
        }.value
    }

    static func cleanOrphans() async -> Outcome {
        await self.clean(Scan(
            directory: FileManager.default.temporaryDirectory,
            protectedPids: ServiceDirectSession.liveSessionProcessIdentifiers(),
            processSnapshot: { CoreProcessIdentity.snapshot(pid: $0) },
            isProcessRunning: { CoreProcessIdentity.isRunning(pid: $0) }))
    }

    private static func performClean(_ scan: Scan) -> Outcome {
        let directory = scan.directory
        let protectedPids = scan.protectedPids
        let processSnapshot = scan.processSnapshot
        let isProcessRunning = scan.isProcessRunning
        let now = scan.now
        let fileManager = FileManager.default
        guard
            let contents = try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.creationDateKey, .isDirectoryKey])
        else { return Outcome() }
        var outcome = Outcome()
        for url in contents where url.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                continue
            }
            let identityURL = url.appendingPathComponent(RegionProbeCoreProcess.identityFileName)
            guard
                let data = try? Data(contentsOf: identityURL),
                let identity = try? JSONDecoder().decode(RegionProbeCoreProcessIdentity.self, from: data),
                identity.pid > 0
            else {
                // 无身份文件：起核前中断的目录，陈旧才清（避免误删正在写入的新目录）。
                if let created = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate,
                   now.timeIntervalSince(created) > scan.unidentifiedDirectoryAge
                {
                    try? fileManager.removeItem(at: url)
                    outcome.removedDirectories.append(url.lastPathComponent)
                }
                continue
            }
            let pid = identity.pid
            if isProcessRunning(pid) {
                if protectedPids.contains(pid) { continue }
                guard let snapshot = processSnapshot(pid),
                      let executablePath = snapshot.executablePath,
                      Self.isExecutable(executablePath, inside: url)
                else { continue } // pid 复用：不是我们的进程，不动。
                // 快照核验与 kill 之间 pid 可能被回收复用：再取一次快照比对启动时间
                // 与可执行路径，不一致则跳过（M-1／评审）。
                guard let recheck = processSnapshot(pid),
                      recheck.startTime == snapshot.startTime,
                      CoreProcessIdentity.normalizedPath(recheck.executablePath)
                      == CoreProcessIdentity.normalizedPath(snapshot.executablePath)
                else { continue }
                CoreProcessIdentity.terminate(pid: pid, gracePeriod: 2)
                outcome.terminatedProcessIdentifiers.append(pid)
            }
            try? fileManager.removeItem(at: url)
            outcome.removedDirectories.append(url.lastPathComponent)
        }
        return outcome
    }

    private struct RegionProbeCoreProcessIdentity: Codable {
        let pid: Int32
    }

    private static func isExecutable(_ executablePath: String, inside directory: URL) -> Bool {
        let resolvedExecutable = URL(fileURLWithPath: executablePath)
            .resolvingSymlinksInPath().standardizedFileURL.path
        let resolvedDirectory = directory.resolvingSymlinksInPath().standardizedFileURL.path
        return resolvedExecutable.hasPrefix(resolvedDirectory + "/")
    }
}
