import Darwin
import Foundation
import ProxyHelperShared
import Security
import SystemConfiguration

private enum ProxyHelperError: LocalizedError {
    case invalidHost
    case invalidPort
    case missingPreferences
    case missingCurrentSet
    case noEnabledNetworkServices
    case systemConfigurationFailure(action: String, code: Int32, detail: String)

    var errorDescription: String? {
        switch self {
        case .invalidHost:
            "Invalid proxy host"
        case .invalidPort:
            "Invalid proxy port"
        case .missingPreferences:
            "Unable to access system network preferences"
        case .missingCurrentSet:
            "Unable to find current network set"
        case .noEnabledNetworkServices:
            "No enabled network services found"
        case let .systemConfigurationFailure(action, _, detail):
            "\(action) failed: \(detail)"
        }
    }
}

private final class SystemProxyConfigurator {
    /// MACOS_NAMING_MIGRATION_SPEC r4 §1.2：备份目录更名 com.clashbarx.helper；
    /// 旧目录保留只读回溯（老用户已有备份不被丢弃），写方向只写新目录。
    private static let legacyBackupURL = URL(
        fileURLWithPath: "/Library/Application Support/com.clashbar.helper/system-proxy-backup.plist",
        isDirectory: false)
    private let backupDirectory = URL(
        fileURLWithPath: "/Library/Application Support/com.clashbarx.helper",
        isDirectory: true)
    private var backupURL: URL { self.backupDirectory.appendingPathComponent("system-proxy-backup.plist") }

    private struct ProxyEntrySpec {
        let enableKey: String
        let hostKey: String
        let portKey: String
    }

    private static let proxyEntrySpecs: [ProxyEntrySpec] = [
        ProxyEntrySpec(
            enableKey: kSCPropNetProxiesHTTPEnable as String,
            hostKey: kSCPropNetProxiesHTTPProxy as String,
            portKey: kSCPropNetProxiesHTTPPort as String),
        ProxyEntrySpec(
            enableKey: kSCPropNetProxiesHTTPSEnable as String,
            hostKey: kSCPropNetProxiesHTTPSProxy as String,
            portKey: kSCPropNetProxiesHTTPSPort as String),
        ProxyEntrySpec(
            enableKey: kSCPropNetProxiesSOCKSEnable as String,
            hostKey: kSCPropNetProxiesSOCKSProxy as String,
            portKey: kSCPropNetProxiesSOCKSPort as String),
    ]

    func setSystemProxy(host: String, httpPort: Int, httpsPort: Int, socksPort: Int) throws {
        try self.validate(host: host)
        let ports = try validatedPorts(
            httpPort: httpPort,
            httpsPort: httpsPort,
            socksPort: socksPort,
            requiresEnabledProxy: true)

        try self.withMutableProxyServices { services, _ in
            var current: [String: [String: Any]] = [:]
            for service in services {
                guard let identifier = SCNetworkServiceGetServiceID(service) as String?,
                      let proxyProtocol = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies)
                else { continue }
                current[identifier] = self.configuration(for: proxyProtocol)
            }
            let backup = try SystemProxyBackup.prepare(
                previous: self.readBackup()?.backup,
                current: current,
                target: .init(
                    host: host,
                    httpPort: ports.httpPort,
                    httpsPort: ports.httpsPort,
                    socksPort: ports.socksPort))
            try self.writeBackup(backup)

            for service in services {
                guard let proxyProtocol = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies)
                else { continue }
                var config = self.configuration(for: proxyProtocol)
                let portValues = [ports.httpPort, ports.httpsPort, ports.socksPort]
                for (spec, portValue) in zip(Self.proxyEntrySpecs, portValues) {
                    self.configureProxyEntry(
                        config: &config,
                        spec: spec,
                        host: host,
                        port: portValue)
                }

                guard SCNetworkProtocolSetConfiguration(proxyProtocol, config as CFDictionary) else {
                    throw self.systemConfigurationError(action: "Set proxy configuration")
                }
            }
        }
    }

    func clearSystemProxy() throws {
        var restoredBackupURL: URL?
        try self.withMutableProxyServices(
            includeAllServices: true,
            afterCommit: {
                guard let restoredBackupURL else { return }
                // r4 I2：删除指向实际读取的备份文件；移除失败不阻塞「代理已还原」的成功语义。
                try? FileManager.default.removeItem(at: restoredBackupURL)
            },
            { services, currentServiceIDs in
                if let (backup, sourceURL) = try self.readBackup() {
                    for service in services {
                        guard let identifier = SCNetworkServiceGetServiceID(service) as String?,
                              let proxyProtocol = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies),
                              let restored = try backup.restoredConfiguration(
                                  identifier: identifier,
                                  current: self.configuration(for: proxyProtocol)) else { continue }
                        guard SCNetworkProtocolSetConfiguration(proxyProtocol, restored as CFDictionary) else {
                            throw self.systemConfigurationError(action: "Restore proxy configuration")
                        }
                    }
                    restoredBackupURL = sourceURL
                } else {
                    for service in services where SCNetworkServiceGetEnabled(service) {
                        guard let identifier = SCNetworkServiceGetServiceID(service) as String?,
                              currentServiceIDs.contains(identifier),
                              let proxyProtocol = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies)
                        else { continue }
                        var config = self.configuration(for: proxyProtocol)
                        for spec in Self.proxyEntrySpecs {
                            self.configureProxyEntry(config: &config, spec: spec, host: "", port: 0)
                        }
                        guard SCNetworkProtocolSetConfiguration(proxyProtocol, config as CFDictionary) else {
                            throw self.systemConfigurationError(action: "Clear proxy configuration")
                        }
                    }
                }
            })
    }

    /// r4 I2：返回备份与实际读取路径——clearSystemProxy 的删除必须指向它，
    /// 回读旧目录时新目录本就无文件，固定删新路径会抛 fileNoSuchFile 且旧备份残留。
    private func readBackup() throws -> (backup: SystemProxyBackup, sourceURL: URL)? {
        for url in [self.backupURL, Self.legacyBackupURL] {
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            return try (PropertyListDecoder().decode(SystemProxyBackup.self, from: Data(contentsOf: url)), url)
        }
        return nil
    }

    private func writeBackup(_ backup: SystemProxyBackup) throws {
        try FileManager.default.createDirectory(
            at: self.backupDirectory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let data = try PropertyListEncoder().encode(backup)
        try data.write(to: self.backupURL, options: .atomic)
    }

    func isSystemProxyEnabled() throws -> Bool {
        let preferences = try makePreferences()
        let protocols = try proxyProtocols(from: preferences)

        for proxyProtocol in protocols {
            let config = self.configuration(for: proxyProtocol)
            if Self.proxyEntrySpecs.contains(where: { isEnabled(config: config, key: $0.enableKey) }) {
                return true
            }
        }

        return false
    }

    func isSystemProxyConfigured(host: String, httpPort: Int, httpsPort: Int, socksPort: Int) throws -> Bool {
        try self.validate(host: host)
        let ports = try validatedPorts(
            httpPort: httpPort,
            httpsPort: httpsPort,
            socksPort: socksPort,
            requiresEnabledProxy: true)

        let preferences = try makePreferences()
        let protocols = try proxyProtocols(from: preferences)
        let expectedPorts = [ports.httpPort, ports.httpsPort, ports.socksPort]

        for proxyProtocol in protocols {
            let config = self.configuration(for: proxyProtocol)
            for (spec, expectedPort) in zip(Self.proxyEntrySpecs, expectedPorts) {
                guard self.proxyMatchesExpectedState(
                    config: config,
                    spec: spec,
                    expectedHost: host,
                    expectedPort: expectedPort)
                else {
                    return false
                }
            }
        }

        return true
    }

    func systemProxyActiveTarget() throws -> (host: String, port: Int)? {
        let preferences = try makePreferences()
        let protocols = try proxyProtocols(from: preferences)

        for proxyProtocol in protocols {
            let config = self.configuration(for: proxyProtocol)
            for spec in Self.proxyEntrySpecs {
                guard self.isEnabled(config: config, key: spec.enableKey) else {
                    continue
                }
                let host = (config[spec.hostKey] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !host.isEmpty, let port = self.intValue(config[spec.portKey]), port > 0 else {
                    continue
                }
                return (host: host, port: port)
            }
        }

        return nil
    }

    func systemProxyExceptions() throws -> [String] {
        let preferences = try makePreferences()
        let protocols = try proxyProtocols(from: preferences)
        var aggregated: [String] = []
        var seen: Set<String> = []

        for proxyProtocol in protocols {
            let config = self.configuration(for: proxyProtocol)
            for value in self.exceptionsList(from: config) {
                let key = value.lowercased()
                guard seen.insert(key).inserted else { continue }
                aggregated.append(value)
            }
        }

        return aggregated
    }

    func setSystemProxyExceptions(_ exceptions: [String]) throws {
        let normalized = self.normalizedExceptions(exceptions)

        try self.withMutableProxyProtocols { protocols in
            for proxyProtocol in protocols {
                var config = self.configuration(for: proxyProtocol)
                config[kSCPropNetProxiesExceptionsList as String] = normalized
                config[kSCPropNetProxiesExcludeSimpleHostnames as String] = 0

                guard SCNetworkProtocolSetConfiguration(proxyProtocol, config as CFDictionary) else {
                    throw self.systemConfigurationError(action: "Set proxy exceptions")
                }
            }
        }
    }

    private func validate(host: String) throws {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty else {
            throw ProxyHelperError.invalidHost
        }
    }

    private func validatedPorts(
        httpPort: Int,
        httpsPort: Int,
        socksPort: Int,
        requiresEnabledProxy: Bool) throws -> (httpPort: Int, httpsPort: Int, socksPort: Int)
    {
        let httpPort = try validatedPort(httpPort)
        let httpsPort = try validatedPort(httpsPort)
        let socksPort = try validatedPort(socksPort)

        if requiresEnabledProxy, httpPort == 0, httpsPort == 0, socksPort == 0 {
            throw ProxyHelperError.invalidPort
        }

        return (httpPort: httpPort, httpsPort: httpsPort, socksPort: socksPort)
    }

    private func validatedPort(_ value: Int) throws -> Int {
        guard (0...65535).contains(value) else {
            throw ProxyHelperError.invalidPort
        }
        return value
    }

    private func configureProxyEntry(
        config: inout [String: Any],
        spec: ProxyEntrySpec,
        host: String,
        port: Int)
    {
        if port > 0 {
            config[spec.enableKey] = 1
            config[spec.hostKey] = host
            config[spec.portKey] = port
        } else {
            config[spec.enableKey] = 0
            config[spec.hostKey] = ""
            config[spec.portKey] = 0
        }
    }

    private func withMutableProxyProtocols(_ update: ([SCNetworkProtocol]) throws -> Void) throws {
        try self.withMutableProxyServices { services, _ in
            let protocols = services.compactMap { SCNetworkServiceCopyProtocol($0, kSCNetworkProtocolTypeProxies) }
            try update(protocols)
        }
    }

    private func withMutableProxyServices(
        includeAllServices: Bool = false,
        afterCommit: () throws -> Void = {},
        _ update: ([SCNetworkService], Set<String>) throws -> Void) throws
    {
        let preferences = try makePreferences()

        guard SCPreferencesLock(preferences, true) else {
            throw self.systemConfigurationError(action: "Lock system preferences")
        }
        defer { SCPreferencesUnlock(preferences) }

        guard let currentSet = SCNetworkSetCopyCurrent(preferences),
              let currentServices = SCNetworkSetCopyServices(currentSet) as? [SCNetworkService]
        else {
            throw ProxyHelperError.missingCurrentSet
        }
        let currentServiceIDs = Set(currentServices.compactMap { SCNetworkServiceGetServiceID($0) as String? })
        let services: [SCNetworkService] = if includeAllServices {
            (SCNetworkServiceCopyAll(preferences) as? [SCNetworkService]) ?? []
        } else {
            currentServices.filter { SCNetworkServiceGetEnabled($0) && SCNetworkServiceCopyProtocol(
                $0,
                kSCNetworkProtocolTypeProxies) != nil }
        }
        guard !services.isEmpty else { throw ProxyHelperError.noEnabledNetworkServices }
        try update(services, currentServiceIDs)

        guard SCPreferencesCommitChanges(preferences) else {
            throw self.systemConfigurationError(action: "Commit proxy preferences")
        }
        guard SCPreferencesApplyChanges(preferences) else {
            throw self.systemConfigurationError(action: "Apply proxy preferences")
        }
        try afterCommit()
    }

    private func makePreferences() throws -> SCPreferences {
        guard let preferences = SCPreferencesCreate(nil, ProxyHelperConstants.machServiceName as CFString, nil) else {
            throw ProxyHelperError.missingPreferences
        }
        return preferences
    }

    private func proxyProtocols(from preferences: SCPreferences) throws -> [SCNetworkProtocol] {
        guard let currentSet = SCNetworkSetCopyCurrent(preferences) else {
            throw ProxyHelperError.missingCurrentSet
        }

        guard let services = SCNetworkSetCopyServices(currentSet) as? [SCNetworkService] else {
            throw ProxyHelperError.noEnabledNetworkServices
        }

        let protocols = services.compactMap { service -> SCNetworkProtocol? in
            guard SCNetworkServiceGetEnabled(service) else {
                return nil
            }
            return SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeProxies)
        }

        guard !protocols.isEmpty else {
            throw ProxyHelperError.noEnabledNetworkServices
        }

        return protocols
    }

    private func configuration(for proxyProtocol: SCNetworkProtocol) -> [String: Any] {
        (SCNetworkProtocolGetConfiguration(proxyProtocol) as? [String: Any]) ?? [:]
    }

    private func exceptionsList(from config: [String: Any]) -> [String] {
        let key = kSCPropNetProxiesExceptionsList as String

        if let values = config[key] as? [String] {
            return self.normalizedExceptions(values)
        }

        if let values = config[key] as? [NSString] {
            return self.normalizedExceptions(values.map(String.init))
        }

        if let values = config[key] as? [Any] {
            let strings = values.compactMap { value -> String? in
                if let string = value as? String {
                    return string
                }
                if let string = value as? NSString {
                    return String(string)
                }
                return nil
            }
            return self.normalizedExceptions(strings)
        }

        return []
    }

    private func normalizedExceptions(_ values: [String]) -> [String] {
        var result: [String] = []
        var seen: Set<String> = []

        for value in values {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard seen.insert(key).inserted else { continue }
            result.append(trimmed)
        }

        return result
    }

    private func isEnabled(config: [String: Any], key: String) -> Bool {
        if let value = config[key] as? NSNumber {
            return value.intValue != 0
        }
        if let value = config[key] as? Int {
            return value != 0
        }
        if let value = config[key] as? Bool {
            return value
        }
        return false
    }

    private func proxyHostAndPortMatch(
        config: [String: Any],
        spec: ProxyEntrySpec,
        expectedHost: String,
        expectedPort: Int) -> Bool
    {
        let currentHost = (config[spec.hostKey] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
        let normalizedExpectedHost = expectedHost
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard currentHost == normalizedExpectedHost else {
            return false
        }

        return self.intValue(config[spec.portKey]) == expectedPort
    }

    private func proxyMatchesExpectedState(
        config: [String: Any],
        spec: ProxyEntrySpec,
        expectedHost: String,
        expectedPort: Int) -> Bool
    {
        let enabled = self.isEnabled(config: config, key: spec.enableKey)
        if expectedPort == 0 {
            return !enabled
        }
        guard enabled else {
            return false
        }
        return self.proxyHostAndPortMatch(
            config: config,
            spec: spec,
            expectedHost: expectedHost,
            expectedPort: expectedPort)
    }

    private func intValue(_ value: Any?) -> Int? {
        if let intValue = value as? Int {
            return intValue
        }
        if let number = value as? NSNumber {
            return number.intValue
        }
        if let string = value as? String {
            return Int(string)
        }
        return nil
    }

    private func systemConfigurationError(action: String) -> ProxyHelperError {
        let code = SCError()
        let detail = String(cString: SCErrorString(code))
        return .systemConfigurationFailure(action: action, code: code, detail: detail)
    }
}

private final class ProxyHelperService: NSObject, ProxyHelperProtocol {
    private let configurator = SystemProxyConfigurator()

    func ping(completion: @escaping (Bool, String?) -> Void) {
        // 件N 提交确认：回包携带 helperVersion，应用侧比对一致才算确认（见 HelperPing）。
        completion(true, String(ProxyHelperConstants.helperVersion))
    }

    func setSystemProxy(
        host: String,
        httpPort: Int,
        httpsPort: Int,
        socksPort: Int,
        completion: @escaping (Bool, String?) -> Void)
    {
        do {
            try self.configurator.setSystemProxy(
                host: host,
                httpPort: httpPort,
                httpsPort: httpsPort,
                socksPort: socksPort)
            completion(true, nil)
        } catch {
            completion(false, error.localizedDescription)
        }
    }

    func clearSystemProxy(completion: @escaping (Bool, String?) -> Void) {
        do {
            try self.configurator.clearSystemProxy()
            completion(true, nil)
        } catch {
            completion(false, error.localizedDescription)
        }
    }

    func getSystemProxyState(completion: @escaping (Bool, Bool, String?) -> Void) {
        do {
            let enabled = try configurator.isSystemProxyEnabled()
            completion(true, enabled, nil)
        } catch {
            completion(false, false, error.localizedDescription)
        }
    }

    func getSystemProxyActiveTarget(completion: @escaping (Bool, String?, Int, String?) -> Void) {
        do {
            let target = try configurator.systemProxyActiveTarget()
            completion(true, target?.host, target?.port ?? 0, nil)
        } catch {
            completion(false, nil, 0, error.localizedDescription)
        }
    }

    func isSystemProxyConfigured(
        host: String,
        httpPort: Int,
        httpsPort: Int,
        socksPort: Int,
        completion: @escaping (Bool, Bool, String?) -> Void)
    {
        do {
            let configured = try configurator.isSystemProxyConfigured(
                host: host,
                httpPort: httpPort,
                httpsPort: httpsPort,
                socksPort: socksPort)
            completion(true, configured, nil)
        } catch {
            completion(false, false, error.localizedDescription)
        }
    }

    func getSystemProxyExceptions(completion: @escaping (Bool, String?, String?) -> Void) {
        do {
            let exceptions = try self.configurator.systemProxyExceptions()
            completion(true, exceptions.joined(separator: "\n"), nil)
        } catch {
            completion(false, nil, error.localizedDescription)
        }
    }

    func setSystemProxyExceptions(serializedExceptions: String, completion: @escaping (Bool, String?) -> Void) {
        do {
            let exceptions = serializedExceptions.components(separatedBy: .newlines)
            try self.configurator.setSystemProxyExceptions(exceptions)
            completion(true, nil)
        } catch {
            completion(false, error.localizedDescription)
        }
    }

    func terminateProcess(pid: Int32, expectedPath: String, completion: @escaping (Bool, String?) -> Void) {
        // 两段 SIGTERM / SIGKILL 等待最长约 3 秒，转到全局并发队列执行，避免阻塞 XPC 连接队列。
        // XPC 回执线程安全、可在任意线程调用，nonisolated(unsafe) 向编译器声明该保证。
        nonisolated(unsafe) let reply = completion
        DispatchQueue.global(qos: .userInitiated).async {
            let (success, failure) = Self.terminateValidatedProcess(pid: pid, expectedPath: expectedPath)
            reply(success, failure)
        }
    }

    private static func terminateValidatedProcess(pid: Int32, expectedPath: String) -> (Bool, String?) {
        let trimmedPath = expectedPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pid > 0, !trimmedPath.isEmpty else {
            return (false, "invalid terminate request")
        }

        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(MAXPATHLEN))
        guard length > 0 else { return (true, nil) }
        let actual = Self.pathString(fromBuffer: buffer, length: length)
        // root helper 只杀可执行路径校验通过的目标，防滥用。
        guard Self.pathsMatch(actual, trimmedPath) else {
            return (false, "process \(pid) path mismatch: \(actual)")
        }

        kill(pid, SIGTERM)
        Self.waitUntilNotAlive(pid: pid, expectedPath: trimmedPath, timeout: 2)
        // SIGTERM 超时后、升级 SIGKILL 前重新校验路径：pid 被复用即按已了结处理，不再杀。
        guard Self.isTargetAlive(pid: pid, expectedPath: trimmedPath) else { return (true, nil) }
        kill(pid, SIGKILL)
        Self.waitUntilNotAlive(pid: pid, expectedPath: trimmedPath, timeout: 1)
        guard Self.isTargetAlive(pid: pid, expectedPath: trimmedPath) else { return (true, nil) }
        return (false, "process \(pid) did not exit after SIGTERM and SIGKILL")
    }

    private static func isTargetAlive(pid: Int32, expectedPath: String) -> Bool {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(MAXPATHLEN))
        guard length > 0 else { return false }
        return Self.pathsMatch(Self.pathString(fromBuffer: buffer, length: length), expectedPath)
    }

    private static func pathString(fromBuffer buffer: [CChar], length: Int32) -> String {
        // swiftlint:disable:next optional_data_string_conversion
        String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private static func waitUntilNotAlive(pid: Int32, expectedPath: String, timeout: TimeInterval) {
        // 单调时钟：系统时间跳变（校时/手动改时）不应改变等待语义。
        let deadline = ContinuousClock.now + .seconds(timeout)
        while ContinuousClock.now < deadline, Self.isTargetAlive(pid: pid, expectedPath: expectedPath) {
            usleep(50000)
        }
    }

    /// v1.4.0 件H（上游 mh567 移植）：带启动时间身份校验的进程终结。
    func terminateProcess(
        pid: Int32,
        startTime: UInt64,
        expectedExecutablePath: String,
        gracePeriod: Double,
        completion: @escaping (Int32, String?) -> Void)
    {
        guard pid > 1 else {
            completion(ProxyHelperTerminationCode.invalidRequest.rawValue, "Invalid pid.")
            return
        }
        guard let snapshot = CoreProcessIdentity.snapshot(pid: pid) else {
            completion(ProxyHelperTerminationCode.success.rawValue, nil)
            return
        }
        guard snapshot.startTime == startTime,
              CoreProcessIdentity.normalizedPath(snapshot.executablePath)
              == CoreProcessIdentity.normalizedPath(expectedExecutablePath)
        else {
            completion(
                ProxyHelperTerminationCode.identityMismatch.rawValue,
                "Process \(pid) no longer matches the recorded mihomo instance.")
            return
        }

        guard CoreProcessIdentity.terminate(pid: pid, gracePeriod: gracePeriod) else {
            completion(
                ProxyHelperTerminationCode.stillRunning.rawValue,
                "Process \(pid) is still running after SIGKILL.")
            return
        }
        completion(ProxyHelperTerminationCode.success.rawValue, nil)
    }

    /// v1.4.0 件H：查询端口 TCP 监听进程属主。
    func listenerOwner(
        port: Int,
        completion: @escaping (Bool, Int32, UInt64, String?, String?) -> Void)
    {
        guard (1...65535).contains(port) else {
            completion(false, 0, 0, nil, "Invalid port.")
            return
        }
        guard let pid = CoreProcessIdentity.listeningPIDs(port: port).first else {
            completion(false, 0, 0, nil, nil)
            return
        }
        guard let snapshot = CoreProcessIdentity.snapshot(pid: pid) else {
            completion(true, pid, 0, nil, nil)
            return
        }
        completion(true, pid, snapshot.startTime, snapshot.executablePath, nil)
    }

    private static func pathsMatch(_ lhs: String, _ rhs: String) -> Bool {
        if lhs == rhs { return true }
        return URL(fileURLWithPath: lhs).resolvingSymlinksInPath().path
            == URL(fileURLWithPath: rhs).resolvingSymlinksInPath().path
    }
}

private final class ProxyHelperListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let service = ProxyHelperService()

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        newConnection.exportedInterface = NSXPCInterface(with: ProxyHelperProtocol.self)
        newConnection.exportedObject = self.service
        newConnection.resume()
        return true
    }
}

@main
private struct ClashBarProxyHelperMain {
    static func main() {
        let delegate = ProxyHelperListenerDelegate()
        let listener = NSXPCListener(machServiceName: ProxyHelperConstants.machServiceName)
        listener.delegate = delegate
        listener.setConnectionCodeSigningRequirement(self.buildClientRequirement())
        listener.resume()
        dispatchMain()
    }

    private static func buildClientRequirement() -> String {
        let base = ProxyHelperConstants.allowedClientRequirement
        guard let teamID = selfTeamIdentifier(), !teamID.isEmpty else {
            return base
        }
        return "\(base) and certificate leaf[subject.OU] = \"\(teamID)\""
    }

    private static func selfTeamIdentifier() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess,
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
