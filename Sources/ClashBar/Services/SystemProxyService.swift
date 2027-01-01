import AppKit
import Foundation
import ProxyHelperShared
import Security
import SystemConfiguration

enum SystemProxyStatus: Equatable {
    case disabled
    case active
    case overridden
    case unknown

    var needsAttention: Bool { self == .overridden || self == .unknown }
}

struct SystemProxyTarget: Codable, Equatable, Sendable {
    let host: String
    let ports: SystemProxyPorts
}

/// v1.5 件M M1：系统代理所有权凭据——既有登记目标记录的扩展形态（host＋端口
/// 之外增加取得时间与配置稳定 ID，unconfirmed＝写入结果未经确认但读回仍是本库
/// 目标）。不含例外列表以外的任何用户数据。
struct SystemProxyOwnershipRecord: Codable, Equatable, Sendable {
    var target: SystemProxyTarget
    var acquiredAt: Date
    var configStableID: String
    var unconfirmed: Bool
}

/// A read-only snapshot; observing proxy changes never launches the privileged helper.
struct SystemProxySnapshot: Equatable, Sendable {
    struct Configuration: Equatable, Sendable {
        struct Endpoint: Equatable, Sendable {
            let host: String
            let port: Int

            var display: String { self.host.contains(":") ? "[\(self.host)]:\(self.port)" : "\(self.host):\(self.port)"
            }
        }

        let http: Endpoint?
        let https: Endpoint?
        let socks: Endpoint?
        let automatic: Bool

        init(dictionary: [String: Any]) {
            func endpoint(_ enabled: CFString, _ host: CFString, _ port: CFString) -> Endpoint? {
                guard (dictionary[enabled as String] as? NSNumber)?.boolValue == true else { return nil }
                return Endpoint(
                    host: dictionary[host as String] as? String ?? "",
                    port: (dictionary[port as String] as? NSNumber)?.intValue ?? 0)
            }
            self.http = endpoint(kSCPropNetProxiesHTTPEnable, kSCPropNetProxiesHTTPProxy, kSCPropNetProxiesHTTPPort)
            self.https = endpoint(kSCPropNetProxiesHTTPSEnable, kSCPropNetProxiesHTTPSProxy, kSCPropNetProxiesHTTPSPort)
            self.socks = endpoint(kSCPropNetProxiesSOCKSEnable, kSCPropNetProxiesSOCKSProxy, kSCPropNetProxiesSOCKSPort)
            self.automatic = [kSCPropNetProxiesProxyAutoConfigEnable, kSCPropNetProxiesProxyAutoDiscoveryEnable]
                .contains { (dictionary[$0 as String] as? NSNumber)?.boolValue == true }
        }

        var isEnabled: Bool { self.automatic || self.http != nil || self.https != nil || self.socks != nil }

        func matches(_ target: SystemProxyTarget) -> Bool {
            !self.automatic && self.matchesManualEntries(target)
        }

        /// 手工代理项与目标一致（PAC 叠加不影响判定：本库条目仍完好时不算被覆盖）。
        func matchesManualEntries(_ target: SystemProxyTarget) -> Bool {
            func normalized(_ host: String) -> String {
                let host = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if host == "localhost" { return "127.0.0.1" }
                return host == "[::1]" ? "::1" : host
            }
            func matches(_ endpoint: Endpoint?, _ port: Int?) -> Bool {
                guard let port else { return endpoint == nil }
                guard let endpoint else { return false }
                return endpoint.port == port && normalized(endpoint.host) == normalized(target.host)
            }
            return matches(self.http, target.ports.httpPort)
                && matches(self.https, target.ports.httpsPort) && matches(self.socks, target.ports.socksPort)
        }
    }

    let configurations: [Configuration]

    var isEnabled: Bool { self.configurations.contains(where: \.isEnabled) }
    var hasAutomaticProxy: Bool { self.configurations.contains(where: \.automatic) }
    var activeDisplays: [String] {
        Array(Set(self.configurations.flatMap { [$0.http, $0.https, $0.socks].compactMap { $0?.display } })).sorted()
    }

    /// 所有配置的手工代理项都与目标一致（状态显示口径：本库条目完好，PAC 叠加
    /// 不算被覆盖）。
    func matchesManualEntries(_ target: SystemProxyTarget) -> Bool {
        !self.configurations.isEmpty && self.configurations.allSatisfy { $0.matchesManualEntries(target) }
    }

    /// 任一配置与目标完全一致（清理判定的任一匹配口径：Helper 有备份时按服务
    /// 选择性还原，只动与登记目标一致的服务——个别服务被 PAC／VPN／他方改动
    /// 时，全量口径会误判整体不匹配而漏清自家残留）。
    func matchesAny(_ target: SystemProxyTarget) -> Bool {
        !self.configurations.isEmpty && self.configurations.contains { $0.matches(target) }
    }

    static func read() throws -> SystemProxySnapshot {
        guard let preferences = SCPreferencesCreate(nil, "ClashBar proxy status" as CFString, nil),
              let currentSet = SCNetworkSetCopyCurrent(preferences),
              let services = SCNetworkSetCopyServices(currentSet) as? [SCNetworkService]
        else { throw SystemProxyServiceError.configurationUnavailable }

        var configurations = services.filter { SCNetworkServiceGetEnabled($0) }
            .compactMap { service -> Configuration? in
                guard let proxy = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies)
                else { return nil }
                return Configuration(dictionary: SCNetworkProtocolGetConfiguration(proxy) as? [String: Any] ?? [:])
            }
        guard !configurations.isEmpty else { throw SystemProxyServiceError.configurationUnavailable }
        // Also check the effective configuration, including transient changes by VPNs/tools.
        if let store = SCDynamicStoreCreate(nil, "ClashBar proxy status" as CFString, nil, nil),
           ["IPv4", "IPv6"].contains(where: {
               (SCDynamicStoreCopyValue(
                   store,
                   "State:/Network/Global/\($0)" as CFString) as? [String: Any])?["PrimaryService"] != nil
           }),
           let effective = SCDynamicStoreCopyProxies(store) as? [String: Any]
        {
            configurations.append(Configuration(dictionary: effective))
        }
        return SystemProxySnapshot(configurations: configurations)
    }
}

@MainActor
final class SystemProxyMonitor {
    private var store: SCDynamicStore?
    private var wakeObserver: (any NSObjectProtocol)?
    private var onChange: (() -> Void)?

    func start(onChange: @escaping () -> Void) {
        self.stop()
        self.onChange = onChange
        var context = SCDynamicStoreContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil)
        self.store = SCDynamicStoreCreate(
            nil,
            "ClashBar proxy monitor" as CFString,
            { _, _, info in
                guard let info else { return }
                MainActor.assumeIsolated {
                    Unmanaged<SystemProxyMonitor>.fromOpaque(info).takeUnretainedValue().onChange?()
                }
            },
            &context)
        if let store {
            let keys = ["State:/Network/Global/Proxies", "State:/Network/Global/IPv4", "State:/Network/Global/IPv6"]
            let patterns = [
                "Setup:/Network/Service/.*/Proxies",
                "State:/Network/Service/.*/Proxies",
                "Setup:/Network/Global/.*",
            ]
            SCDynamicStoreSetNotificationKeys(store, keys as CFArray, patterns as CFArray)
            SCDynamicStoreSetDispatchQueue(store, .main)
        }
        self.wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.onChange?() } }
    }

    func stop() {
        if let store { SCDynamicStoreSetDispatchQueue(store, nil) }
        self.store = nil
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        self.wakeObserver = nil
        self.onChange = nil
    }

    isolated deinit { self.stop() }
}

enum SystemProxyHelperFailureReason: String, Equatable, Sendable {
    case helperNotRegistered
    case helperNeedsUpdate
    case helperStartTimedOut
    case helperConnectionFailed
    case helperOperationFailed
    case appNotInApplications
    case helperNotBundled
    case helperAuthorizationCancelled
    case helperInstallFailed
    case unknown
}

struct SystemProxyHelperHealthSnapshot: Equatable, Sendable {
    let helperInstalled: Bool
    let processRunning: Bool
    let installedVersion: Int?
    let expectedVersion: Int
    let failureReason: SystemProxyHelperFailureReason?
    let rawMessage: String?
}

enum SystemProxyServiceError: LocalizedError {
    case configurationUnavailable
    case invalidHost
    case invalidPort
    case helperNotBundled
    case helperRequiresInstallToApplications
    case helperNotRegistered
    case helperNeedsReinstall
    case helperNeedsUpdate(installed: Int, expected: Int)
    case helperStartTimedOut
    case helperAuthorizationCancelled
    case helperInstallFailed(String)
    case helperConnectionFailed(String)
    case helperOperationFailed(String)

    var errorDescription: String? {
        switch self {
        case .configurationUnavailable:
            "Unable to read the current macOS proxy configuration."
        case .invalidHost:
            "Invalid proxy host."
        case .invalidPort:
            "Invalid proxy port."
        case .helperNotBundled:
            "Privileged helper not found in app bundle. Please rebuild and run the packaged app."
        case .helperRequiresInstallToApplications:
            "Privileged helper can only be installed from /Applications. " +
                "Move ClashBar.app to /Applications and reopen it."
        case .helperNotRegistered:
            "Privileged helper is not installed."
        case .helperNeedsReinstall:
            "Privileged helper is installed but in an invalid state (version file missing or " +
                "download provenance not cleared). Toggle system proxy to reinstall it."
        case let .helperNeedsUpdate(installed, expected):
            "Privileged helper version is outdated (installed v\(installed), expected v\(expected))."
        case .helperStartTimedOut:
            "Privileged helper did not start. " +
                "Allow it in System Settings > General > Login Items if macOS asks, then try again."
        case .helperAuthorizationCancelled:
            "Administrator authorization was cancelled."
        case let .helperInstallFailed(message):
            "Failed to install privileged helper: \(message)"
        case let .helperConnectionFailed(message):
            "Failed to connect privileged helper: \(message)"
        case let .helperOperationFailed(message):
            "Privileged helper operation failed: \(message)"
        }
    }
}

private final class ContinuationBox<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?

    init(_ continuation: CheckedContinuation<Value, Error>) {
        self.continuation = continuation
    }

    func resume(with result: Result<Value, Error>) {
        self.lock.lock()
        guard let continuation else {
            self.lock.unlock()
            return
        }
        self.continuation = nil
        self.lock.unlock()

        switch result {
        case let .success(value):
            continuation.resume(returning: value)
        case let .failure(error):
            continuation.resume(throwing: error)
        }
    }
}

/// 件N：一次 Helper 安装事务的终态。授权前的环境校验与用户取消仍走 throw，
/// 这三态只描述脚本事务本身，供上层分别提示。
enum HelperInstallOutcome: Equatable, Sendable {
    case confirmed
    case rolledBack(reason: String)
    case rollbackFailed(reason: String, backupDirectory: String)
}

/// 件N：安装脚本写出的状态文件（首行＝状态词，次行＝回滚失败时的备份目录）。
enum HelperInstallScriptStatus: Equatable, Sendable {
    case confirmed
    case aborted
    case rolledBack
    case rollbackFailed(backupDirectory: String)

    init?(contentsOf path: String) {
        guard let raw = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        let lines = raw.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let word = lines.first else { return nil }
        let detail = lines.count > 1 ? String(lines[1]) : ""
        switch word {
        case HelperInstallScriptOutcome.confirmed.rawValue:
            self = .confirmed
        case HelperInstallScriptOutcome.aborted.rawValue:
            self = .aborted
        case HelperInstallScriptOutcome.rolledBack.rawValue:
            self = .rolledBack
        case HelperInstallScriptOutcome.rollbackFailed.rawValue:
            self = .rollbackFailed(backupDirectory: detail)
        default:
            return nil
        }
    }
}

protocol SystemProxyServicing: Sendable {
    func readSnapshot() throws -> SystemProxySnapshot
    func apply(enabled: Bool, host: String, ports: SystemProxyPorts) async throws
    func isEnabled() async throws -> Bool
    func readActiveDisplay() async throws -> String?
    func readExceptionsList() async throws -> [String]
    func setExceptionsList(_ exceptions: [String]) async throws
    func installOrUpdateHelper() async throws -> HelperInstallOutcome
    func readHelperHealthSnapshot() async -> SystemProxyHelperHealthSnapshot
    func isConfigured(host: String, ports: SystemProxyPorts) async throws -> Bool
    func clearBlocking(timeout: TimeInterval) -> Bool
}

struct SystemProxyService: SystemProxyServicing {
    private let helperResponseTimeoutNanoseconds: UInt64 = 4_000_000_000
    private let helperLaunchRetryDelayNanoseconds: UInt64 = 250_000_000
    private let helperLaunchRetryAttempts = 4

    func readSnapshot() throws -> SystemProxySnapshot { try SystemProxySnapshot.read() }

    func apply(enabled: Bool, host: String, ports: SystemProxyPorts) async throws {
        try self.validateHost(host)
        try await self.ensureHelperReadyForUse()

        if enabled {
            let resolvedPorts = try self.validateAndResolvePorts(ports, requiresEnabledPort: true)
            try await self.invokeMutation { helper, completion in
                helper.setSystemProxy(
                    host: host,
                    httpPort: resolvedPorts.httpPort,
                    httpsPort: resolvedPorts.httpsPort,
                    socksPort: resolvedPorts.socksPort,
                    completion: completion)
            }
        } else {
            try await self.invokeMutation { helper, completion in
                helper.clearSystemProxy(completion: completion)
            }
        }
    }

    func isEnabled() async throws -> Bool {
        try await self.ensureHelperReadyForUse()
        return try await self.invokeStateQuery()
    }

    func readActiveDisplay() async throws -> String? {
        try await self.ensureHelperReadyForUse()
        guard let target = try await self.invokeActiveTargetQuery() else {
            return nil
        }
        return self.formatProxyDisplay(host: target.host, port: target.port)
    }

    func readExceptionsList() async throws -> [String] {
        try await self.ensureHelperReadyForUse()
        return try await self.invokeExceptionsQuery()
    }

    func setExceptionsList(_ exceptions: [String]) async throws {
        try await self.ensureHelperReadyForUse()
        let serialized = self.serializeExceptions(exceptions)
        try await self.invokeMutation { helper, completion in
            helper.setSystemProxyExceptions(serializedExceptions: serialized, completion: completion)
        }
    }

    /// 件N：事务化安装（与孤儿清理共用 ConfirmedHelperInstaller，提交确认两路同权）。
    /// 三态结果供上层分别提示；环境校验与授权取消仍按错误抛出。
    func installOrUpdateHelper() async throws -> HelperInstallOutcome {
        try self.validateHelperEnvironment()
        let installer = ConfirmedHelperInstaller(
            probe: { await self.isNewHelperResponsive() },
            authorizationPrompt: nil)
        let outcome = try await installer.install()
        guard case .confirmed = outcome else { return outcome }
        guard ProxyHelperInstaller.installedHelperIsCurrent() else {
            throw SystemProxyServiceError.helperInstallFailed("Helper version was not recorded.")
        }
        return .confirmed
    }

    /// 件N：对新 Helper 的应答核对——沿用既有 XPC ping＋按需拉起等待路径。
    private func isNewHelperResponsive() async -> Bool {
        do {
            return try await self.triggerHelperDemandLaunchAndWait()
        } catch {
            return false
        }
    }

    /// 件N：生成提交确认握手材料——应用私有临时目录（仅本人可写）＋每次安装独立的随机数。
    static func makeHelperInstallConfirmation() throws -> HelperInstallConfirmation {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClashBarHelperConfirm-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        return HelperInstallConfirmation(
            markerPath: directory.appendingPathComponent("pending-marker").path,
            receiptPath: directory.appendingPathComponent("receipt").path,
            statusPath: directory.appendingPathComponent("status").path,
            nonce: UUID().uuidString)
    }

    /// 件N：脚本失败后按状态文件区分「已回滚／回滚失败」；未写状态或预检中止
    /// （旧件原封不动）按普通错误上抛。
    static func outcomeForFailedInstall(error: Error, statusPath: String) -> HelperInstallOutcome? {
        guard let status = HelperInstallScriptStatus(contentsOf: statusPath) else { return nil }
        switch status {
        case .confirmed, .aborted:
            return nil
        case .rolledBack:
            return .rolledBack(reason: Self.installFailureMessage(for: error))
        case let .rollbackFailed(backupDirectory):
            return .rollbackFailed(
                reason: Self.installFailureMessage(for: error),
                backupDirectory: backupDirectory)
        }
    }

    /// 评审 I5：脚本报成功但核对未通过（不应答／核对超时）——按状态文件判终局；
    /// 状态不可读或与「脚本成功」矛盾（confirmed／aborted／未知词）则抛错。
    static func outcomeForUnverifiedInstall(statusPath: String) throws -> HelperInstallOutcome {
        if let outcome = outcomeForFailedInstall(
            error: SystemProxyServiceError.helperInstallFailed(unverifiedHelperMessage),
            statusPath: statusPath)
        {
            return outcome
        }
        throw SystemProxyServiceError.helperInstallFailed(Self.unverifiedHelperMessage)
    }

    static let unverifiedHelperMessage = "New helper did not acknowledge within the verification window."

    static func installFailureMessage(for error: Error) -> String {
        if case let SystemProxyServiceError.helperInstallFailed(message) = error {
            return message
        }
        return error.localizedDescription
    }

    func readHelperHealthSnapshot() async -> SystemProxyHelperHealthSnapshot {
        let processRunning = (try? self.isHelperProcessRunning()) ?? false
        let installedVersion = ProxyHelperInstaller.installedHelperVersion()
        guard ProxyHelperInstaller.installedHelperIsCurrent() else {
            var error: Error
            if let installedVersion,
               installedVersion != ProxyHelperConstants.helperVersion
            {
                error = SystemProxyServiceError.helperNeedsUpdate(
                    installed: installedVersion,
                    expected: ProxyHelperConstants.helperVersion)
            } else if FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath),
                      FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
            {
                error = SystemProxyServiceError.helperNeedsReinstall
            } else {
                error = SystemProxyServiceError.helperNotRegistered
                do {
                    try self.validateHelperEnvironment()
                } catch let environmentError {
                    error = environmentError
                }
            }
            return self.healthSnapshot(
                helperInstalled: false,
                processRunning: processRunning,
                installedVersion: installedVersion,
                error: error)
        }

        // v1.4.0 件G G3：XPC ping 实测代替进程存在判定——launchd 按需拉起且真实通信才算健康。
        do {
            try await self.invokeHelperPing()
            return self.healthSnapshot(
                helperInstalled: true,
                processRunning: true,
                installedVersion: installedVersion,
                error: nil)
        } catch {
            return self.healthSnapshot(
                helperInstalled: true,
                processRunning: false,
                installedVersion: installedVersion,
                error: error)
        }
    }

    func isConfigured(host: String, ports: SystemProxyPorts) async throws -> Bool {
        try self.validateHost(host)
        let resolvedPorts = try self.validateAndResolvePorts(ports, requiresEnabledPort: true)
        // v1.4.0 件G G3：仅在恢复已开启代理时调用，允许与显式开关同权的修复。
        try await self.ensureHelperReadyForUse(installIfNeeded: true)
        return try await self.invokeBooleanQuery { helper, completion in
            helper.isSystemProxyConfigured(
                host: host,
                httpPort: resolvedPorts.httpPort,
                httpsPort: resolvedPorts.httpsPort,
                socksPort: resolvedPorts.socksPort,
                completion: completion)
        }
    }

    private func validateHost(_ host: String) throws {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty else {
            throw SystemProxyServiceError.invalidHost
        }
    }

    private func validateAndResolvePorts(
        _ ports: SystemProxyPorts,
        requiresEnabledPort: Bool) throws -> (httpPort: Int, httpsPort: Int, socksPort: Int)
    {
        let httpPort = try self.normalizePort(ports.httpPort)
        let httpsPort = try self.normalizePort(ports.httpsPort)
        let socksPort = try self.normalizePort(ports.socksPort)

        if requiresEnabledPort, httpPort == 0, httpsPort == 0, socksPort == 0 {
            throw SystemProxyServiceError.invalidPort
        }

        return (httpPort: httpPort, httpsPort: httpsPort, socksPort: socksPort)
    }

    private func normalizePort(_ value: Int?) throws -> Int {
        guard let value else { return 0 }
        guard (1...65535).contains(value) else {
            throw SystemProxyServiceError.invalidPort
        }
        return value
    }

    private func validateHelperEnvironment() throws {
        guard ProxyHelperInstaller.helperSourceAvailable() else {
            throw SystemProxyServiceError.helperNotBundled
        }
        guard self.isRunningFromApplicationsDirectory() || self.isDevelopmentBuild() else {
            throw SystemProxyServiceError.helperRequiresInstallToApplications
        }
        try self.validateHelperSigningRequirements()
    }

    private func ensureHelperReadyForUse(installIfNeeded: Bool = false) async throws {
        guard !ProxyHelperInstaller.installedHelperIsCurrent() else { return }
        // v1.4.0 件G G3：恢复路径与显式开关同权自愈——重装一次后再验；失败才按判定拆分上报。
        if installIfNeeded {
            switch try await self.installOrUpdateHelper() {
            case .confirmed:
                break
            case let .rolledBack(reason):
                throw SystemProxyServiceError.helperInstallFailed(
                    "Install failed and the previous helper was restored: \(reason)")
            case let .rollbackFailed(reason, backupDirectory) where backupDirectory.isEmpty:
                // 无备份（首装）时不存在备份目录，不报路径。
                throw SystemProxyServiceError.helperInstallFailed(
                    "Install failed and rollback did not complete "
                        + "(no backup was taken; new files may remain): \(reason)")
            case let .rollbackFailed(reason, backupDirectory):
                throw SystemProxyServiceError.helperInstallFailed(
                    "Install failed and rollback did not complete (backup at \(backupDirectory)): \(reason)")
            }
            guard ProxyHelperInstaller.installedHelperIsCurrent() else {
                throw SystemProxyServiceError.helperInstallFailed("Helper version was not recorded.")
            }
            return
        }
        // 判定拆分：文件在但 version 缺失/校验不满足＝「需重装」，文件都不在才是「未安装」，
        // 避免把可重装态误报成未安装（客户 2026-12-26 实证）。
        if let installedVersion = ProxyHelperInstaller.installedHelperVersion(),
           installedVersion != ProxyHelperConstants.helperVersion
        {
            throw SystemProxyServiceError.helperNeedsUpdate(
                installed: installedVersion,
                expected: ProxyHelperConstants.helperVersion)
        }
        let filesPresent = FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath)
            && FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
        if filesPresent {
            throw SystemProxyServiceError.helperNeedsReinstall
        }
        throw SystemProxyServiceError.helperNotRegistered
    }

    private func healthSnapshot(
        helperInstalled: Bool,
        processRunning: Bool,
        installedVersion: Int?,
        error: Error?) -> SystemProxyHelperHealthSnapshot
    {
        SystemProxyHelperHealthSnapshot(
            helperInstalled: helperInstalled,
            processRunning: processRunning,
            installedVersion: installedVersion,
            expectedVersion: ProxyHelperConstants.helperVersion,
            failureReason: error.map { self.helperFailureReason(for: $0) },
            rawMessage: error.map { self.helperFailureMessage($0) })
    }

    private func helperFailureReason(for error: Error) -> SystemProxyHelperFailureReason {
        guard let serviceError = error as? SystemProxyServiceError else {
            return .unknown
        }

        switch serviceError {
        case .configurationUnavailable:
            return .unknown
        case .helperNotBundled:
            return .helperNotBundled
        case .helperRequiresInstallToApplications:
            return .appNotInApplications
        case .helperNotRegistered:
            return .helperNotRegistered
        case .helperNeedsReinstall:
            return .helperNeedsUpdate
        case .helperNeedsUpdate:
            return .helperNeedsUpdate
        case .helperStartTimedOut:
            return .helperStartTimedOut
        case .helperAuthorizationCancelled:
            return .helperAuthorizationCancelled
        case .helperInstallFailed:
            return .helperInstallFailed
        case .helperConnectionFailed:
            return .helperConnectionFailed
        case .helperOperationFailed:
            return .helperOperationFailed
        case .invalidHost, .invalidPort:
            return .unknown
        }
    }

    private func isRunningFromApplicationsDirectory() -> Bool {
        let bundlePath = Bundle.main.bundleURL
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
        return bundlePath.hasPrefix("/Applications/") && bundlePath.hasSuffix(".app")
    }

    private func isDevelopmentBuild() -> Bool {
        ProxyHelperInstaller.developmentHelperSourceAvailable()
    }

    private func triggerHelperDemandLaunchAndWait() async throws -> Bool {
        do {
            try await self.invokeHelperPing()
        } catch {
            guard self.isHelperConnectionFailure(error) else {
                throw error
            }
        }

        for attempt in 0..<self.helperLaunchRetryAttempts {
            if try self.isHelperProcessRunning() {
                return true
            }
            if attempt < self.helperLaunchRetryAttempts - 1 {
                try await Task.sleep(nanoseconds: self.helperLaunchRetryDelayNanoseconds)
            }
        }

        return false
    }

    private func invokeHelperPing() async throws {
        try await self.invokeHelperOnce { helper, completion in
            helper.ping { success, message in
                // 件N 提交确认（评审补条 3）：回包经 HelperPing 比对 helperVersion，
                // 存活但版本不符同样按失败处理（与孤儿清理探针同一口径）。
                let acknowledged = HelperPing.acknowledgesCurrentVersion(success: success, message: message)
                completion(Self.mapHelperResult(success: acknowledged, message: message, value: ()))
            }
        }
    }

    private static func mapHelperResult<Value>(
        success: Bool,
        message: String?,
        value: @autoclosure () -> Value) -> Result<Value, Error>
    {
        if success {
            return .success(value())
        }
        return .failure(SystemProxyServiceError.helperOperationFailed(message ?? "Unknown helper error."))
    }

    private func isHelperProcessRunning() throws -> Bool {
        let result = try self.runProcessSynchronously(
            executable: "/usr/bin/pgrep",
            arguments: ["-x", ProxyHelperConstants.machServiceName])
        switch result.exitCode {
        case 0:
            return true
        case 1:
            return false
        default:
            throw SystemProxyServiceError.helperOperationFailed(result.combinedOutput)
        }
    }

    private func invokeStateQuery() async throws -> Bool {
        try await self.invokeBooleanQuery { helper, completion in
            helper.getSystemProxyState(completion: completion)
        }
    }

    private func invokeMutation(
        _ invoke: @escaping (ProxyHelperProtocol, @escaping (Bool, String?) -> Void) -> Void) async throws
    {
        try await self.invokeHelper { helper, completion in
            invoke(helper) { success, message in
                completion(Self.mapHelperResult(success: success, message: message, value: ()))
            }
        }
    }

    private func invokeBooleanQuery(
        _ invoke: @escaping (ProxyHelperProtocol, @escaping (Bool, Bool, String?) -> Void) -> Void) async throws
        -> Bool
    {
        try await self.invokeHelper { helper, completion in
            invoke(helper) { success, boolValue, message in
                completion(Self.mapHelperResult(success: success, message: message, value: boolValue))
            }
        }
    }

    private func invokeActiveTargetQuery() async throws -> (host: String, port: Int)? {
        try await self.invokeHelper { helper, completion in
            helper.getSystemProxyActiveTarget { success, host, port, message in
                let target: (host: String, port: Int)? = if let host,
                                                            !host.trimmingCharacters(in: .whitespacesAndNewlines)
                                                                .isEmpty, port > 0
                {
                    (host: host, port: port)
                } else {
                    nil
                }
                completion(Self.mapHelperResult(success: success, message: message, value: target))
            }
        }
    }

    private func invokeExceptionsQuery() async throws -> [String] {
        try await self.invokeHelper { helper, completion in
            helper.getSystemProxyExceptions { success, serialized, message in
                completion(Self.mapHelperResult(
                    success: success,
                    message: message,
                    value: self.deserializeExceptions(serialized)))
            }
        }
    }

    private func formatProxyDisplay(host: String, port: Int) -> String {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedHost.contains(":"), !trimmedHost.hasPrefix("[") {
            return "[\(trimmedHost)]:\(port)"
        }
        return "\(trimmedHost):\(port)"
    }

    private func serializeExceptions(_ exceptions: [String]) -> String {
        exceptions.joined(separator: "\n")
    }

    private func deserializeExceptions(_ serialized: String?) -> [String] {
        guard let serialized else { return [] }

        var result: [String] = []
        var seen: Set<String> = []

        for value in serialized.components(separatedBy: .newlines) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard seen.insert(key).inserted else { continue }
            result.append(trimmed)
        }

        return result
    }

    private func helperFailureMessage(_ error: Error) -> String {
        if let serviceError = error as? SystemProxyServiceError {
            return serviceError.localizedDescription
        }
        return error.localizedDescription
    }

    private func isHelperConnectionFailure(_ error: Error) -> Bool {
        if let serviceError = error as? SystemProxyServiceError,
           case .helperConnectionFailed = serviceError
        {
            return true
        }
        return false
    }

    private struct ProcessResult {
        let exitCode: Int32
        let stdout: String
        let stderr: String

        var combinedOutput: String {
            [self.stderr, self.stdout]
                .first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown command error."
        }
    }

    private func runProcessSynchronously(executable: String, arguments: [String]) throws -> ProcessResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw SystemProxyServiceError.helperOperationFailed(error.localizedDescription)
        }

        let stdout = String(data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderr = String(data: stderrPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return ProcessResult(exitCode: process.terminationStatus, stdout: stdout, stderr: stderr)
    }

    private func invokeHelper<Value: Sendable>(
        _ invoke: @escaping (ProxyHelperProtocol, @escaping (Result<Value, Error>) -> Void) -> Void) async throws
        -> Value
    {
        do {
            return try await self.invokeHelperOnce(invoke)
        } catch {
            guard self.isHelperConnectionFailure(error) else { throw error }
            _ = try? await self.triggerHelperDemandLaunchAndWait()
            return try await self.invokeHelperOnce(invoke)
        }
    }

    private func invokeHelperOnce<Value: Sendable>(
        _ invoke: @escaping (ProxyHelperProtocol, @escaping (Result<Value, Error>) -> Void) -> Void) async throws
        -> Value
    {
        try await withCheckedThrowingContinuation { continuation in
            let connection = self.makeConnection()
            let box = ContinuationBox<Value>(continuation)
            let timeoutWorkItem = DispatchWorkItem {
                connection.invalidate()
                box.resume(
                    with: .failure(
                        SystemProxyServiceError.helperConnectionFailed("Helper response timed out.")))
            }
            let timeoutInterval = DispatchTimeInterval.nanoseconds(Int(self.helperResponseTimeoutNanoseconds))
            DispatchQueue.global(qos: .userInitiated).asyncAfter(
                deadline: .now() + timeoutInterval,
                execute: timeoutWorkItem)

            guard let helper = connection.remoteObjectProxyWithErrorHandler({ error in
                timeoutWorkItem.cancel()
                connection.invalidate()
                box.resume(with: .failure(SystemProxyServiceError.helperConnectionFailed(error.localizedDescription)))
            }) as? ProxyHelperProtocol else {
                timeoutWorkItem.cancel()
                connection.invalidate()
                box.resume(
                    with: .failure(
                        SystemProxyServiceError.helperConnectionFailed("Unable to create XPC proxy.")))
                return
            }

            invoke(helper) { result in
                timeoutWorkItem.cancel()
                defer { connection.invalidate() }
                box.resume(with: result)
            }
        }
    }

    func clearBlocking(timeout: TimeInterval = 2.0) -> Bool {
        let semaphore = DispatchSemaphore(value: 0)
        let result = ResultBox()

        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let connection = self.makeConnection()

            guard let helper = connection.remoteObjectProxyWithErrorHandler({ _ in
                semaphore.signal()
            }) as? ProxyHelperProtocol else {
                connection.invalidate()
                semaphore.signal()
                return
            }

            helper.clearSystemProxy { success, _ in
                result.value = success
                connection.invalidate()
                semaphore.signal()
            }
        }

        _ = semaphore.wait(timeout: .now() + timeout)
        return result.value
    }

    private func makeConnection() -> NSXPCConnection {
        let connection = NSXPCConnection(
            machServiceName: ProxyHelperConstants.machServiceName,
            options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: ProxyHelperProtocol.self)
        if let team = self.signingTeamIdentifier(at: Bundle.main.bundleURL) {
            connection.setCodeSigningRequirement(
                "anchor apple generic and certificate leaf[subject.OU] = \"\(team)\"")
        }
        connection.activate()
        return connection
    }

    private func validateHelperSigningRequirements() throws {
        guard let helperURL = ProxyHelperInstaller.helperBinaryURL() else {
            throw SystemProxyServiceError.helperNotBundled
        }
        let appTeam = self.signingTeamIdentifier(at: Bundle.main.bundleURL)
        let helperTeam = self.signingTeamIdentifier(at: helperURL)
        guard appTeam == helperTeam else {
            throw SystemProxyServiceError.helperInstallFailed(
                "App and helper Team ID mismatch (\(appTeam ?? "none") != \(helperTeam ?? "none")).")
        }
    }

    private func signingTeamIdentifier(at url: URL) -> String? {
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, SecCSFlags(), &staticCode) == errSecSuccess,
              let staticCode
        else { return nil }

        var info: CFDictionary?
        guard SecCodeCopySigningInformation(
            staticCode,
            SecCSFlags(rawValue: kSecCSSigningInformation),
            &info) == errSecSuccess,
            let dict = info as? [String: Any]
        else { return nil }

        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }
}

/// v1.4.0 件I C6：XPC 回调跨并发边界传值的极小可变盒。
final class ResultBox: @unchecked Sendable {
    var value = false
}
