import Foundation
import Yams

/// 权限收紧读回结果（不抛错）：由启动路径转发为日志，保留收紧失败与跳过的可见性。
struct WorkingDirectoryRestrictionOutcome: Equatable {
    /// 目录本身为符号链接而跳过收紧的路径（不改动链接目标的权限）。
    var skippedSymlinkPaths: [String] = []
    /// 期望收紧为 0700 但读回仍不是的路径（收紧失败或文件系统不支持 POSIX 权限）。
    var unrestrictedPaths: [String] = []
}

struct WorkingDirectoryManager {
    let homeDirectory: URL

    /// 迁移全流程（merge＋rename）单飞锁（MACOS_NAMING_MIGRATION_SPEC r4 I5）：
    /// 调用点横跨 MainActor 与 MihomoProcessManager（@unchecked Sendable）线程，
    /// NSLock 是唯一能同步覆盖该混合模型的原语；跨实例共享（迁移是全局单次语义）。
    private static let migrationLock = NSLock()

    init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.homeDirectory = homeDirectory
    }

    var rootDirectoryURL: URL {
        self.homeDirectory.appendingPathComponent(".config/clashbarx", isDirectory: true)
    }

    var previousRootDirectoryURL: URL {
        self.homeDirectory.appendingPathComponent("config/clashbar", isDirectory: true)
    }

    var legacyRootDirectoryURL: URL {
        self.homeDirectory.appendingPathComponent("Library/Application Support/clashbar", isDirectory: true)
    }

    /// 迁移源按「新 → 旧」排序（MACOS_NAMING_MIGRATION_SPEC r4 C1）：mergeDirectory 是
    /// 目标不存在才 copy（先到先得）——最新活跃数据必须先落盘，旧快照的同名文件被跳过；
    /// 顺序不可重排，否则用户当前配置会被历史快照遮蔽。
    var legacyRootDirectoryURLs: [URL] {
        [
            self.homeDirectory.appendingPathComponent(".config/clashbar", isDirectory: true),
            self.previousRootDirectoryURL,
            self.legacyRootDirectoryURL,
        ]
    }

    var configDirectoryURL: URL {
        self.rootDirectoryURL.appendingPathComponent("config", isDirectory: true)
    }

    var logsDirectoryURL: URL {
        self.rootDirectoryURL.appendingPathComponent("logs", isDirectory: true)
    }

    var stateDirectoryURL: URL {
        self.rootDirectoryURL.appendingPathComponent("state", isDirectory: true)
    }

    var remoteSubscriptionsURL: URL {
        self.stateDirectoryURL.appendingPathComponent("subscriptions.json", isDirectory: false)
    }

    var iconDirectoryURL: URL {
        self.rootDirectoryURL.appendingPathComponent("icon", isDirectory: true)
    }

    var coreDirectoryURL: URL {
        self.rootDirectoryURL.appendingPathComponent("core", isDirectory: true)
    }

    var managedMihomoBinaryURL: URL {
        self.coreDirectoryURL.appendingPathComponent("mihomo", isDirectory: false)
    }

    func bootstrapDirectories(fileManager: FileManager = .default) throws {
        try self.migrateLegacyDirectoriesIfNeeded(fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.rootDirectoryURL, fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.configDirectoryURL, fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.logsDirectoryURL, fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.stateDirectoryURL, fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.iconDirectoryURL, fileManager: fileManager)
        try self.createDirectoryIfNeeded(self.coreDirectoryURL, fileManager: fileManager)
        self.restrictWorkingDirectoriesToOwnerOnly(fileManager: fileManager)
    }

    /// 收紧读回（幂等、只读）：符号链接目录与权限未达 0700 的目录分别列出，
    /// 供启动路径在 bootstrap 成功后记日志；不抛错、不改任何权限。
    func restrictionOutcome(fileManager: FileManager = .default) -> WorkingDirectoryRestrictionOutcome {
        var outcome = WorkingDirectoryRestrictionOutcome()
        for url in [
            self.rootDirectoryURL,
            self.configDirectoryURL,
            self.logsDirectoryURL,
            self.stateDirectoryURL,
            self.iconDirectoryURL,
            self.coreDirectoryURL,
        ] {
            self.inspectDirectoryRestriction(url, fileManager: fileManager, outcome: &outcome)
        }
        for url in self.migratedBackupDirectoryURLs where fileManager.fileExists(atPath: url.path) {
            self.inspectDirectoryRestriction(url, fileManager: fileManager, outcome: &outcome)
        }
        return outcome
    }

    func currentURL(forPersistedURL url: URL) -> URL {
        let standardized = url.standardizedFileURL
        for legacyRoot in self.legacyRootDirectoryURLs {
            let source = legacyRoot.standardizedFileURL
            guard self.isDescendantOrEqual(standardized, parent: source) else { continue }

            let relativeComponents = Array(standardized.pathComponents.dropFirst(source.pathComponents.count))
            return relativeComponents.reduce(self.rootDirectoryURL) { result, component in
                result.appendingPathComponent(component)
            }
        }
        return standardized
    }

    private func migrateLegacyDirectoriesIfNeeded(fileManager: FileManager) throws {
        Self.migrationLock.lock()
        defer { Self.migrationLock.unlock() }
        // 锁内双检（r4 I5）：另一线程可能已完成迁移并把源目录 rename 走。
        let existingSources = self.legacyRootDirectoryURLs.filter {
            fileManager.fileExists(atPath: $0.path)
        }
        guard !existingSources.isEmpty else { return }

        try fileManager.createDirectory(
            at: self.rootDirectoryURL,
            withIntermediateDirectories: true)
        for source in existingSources {
            try self.mergeDirectory(from: source, to: self.rootDirectoryURL, fileManager: fileManager)
        }
        // merge 全部成功后才统一 rename（r4 D1/M1/C-推演）：循环内一源失败则整批重跑，
        // 幂等续 merge；rename 只改名内容不动，天然可逆。先清旧 .bak 防手动恢复源目录后 moveItem 抛错。
        for source in existingSources {
            let backupURL = URL(fileURLWithPath: source.path + ".migrated.bak")
            try? fileManager.removeItem(at: backupURL)
            try fileManager.moveItem(at: source, to: backupURL)
            // 备份是配置与订阅凭据的完整副本，rename 现场即收紧；迁移已成功，收紧失败不得
            // 让 bootstrap 报失败——下次启动源目录已不存在，不会再走到这里。
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: backupURL.path)
        }
    }

    private func mergeDirectory(from source: URL, to destination: URL, fileManager: FileManager) throws {
        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        for sourceItem in try fileManager.contentsOfDirectory(
            at: source,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [])
        {
            let destinationItem = destination.appendingPathComponent(sourceItem.lastPathComponent)
            let values = try sourceItem.resourceValues(forKeys: [.isDirectoryKey])
            if values.isDirectory == true {
                var isDirectory: ObjCBool = false
                if fileManager.fileExists(atPath: destinationItem.path, isDirectory: &isDirectory) {
                    guard isDirectory.boolValue else { continue }
                }
                try self.mergeDirectory(from: sourceItem, to: destinationItem, fileManager: fileManager)
            } else if !fileManager.fileExists(atPath: destinationItem.path) {
                try self.copyFileAtomic(from: sourceItem, to: destinationItem, fileManager: fileManager)
            }
        }
    }

    /// r4 I1：copyItem 非原子，中断留半截文件且重跑被「目标已存在」跳过永久残缺。
    /// 先落 `.partial` 再同卷 rename（原子）；重跑清残留重拷，覆盖「copy 成功但 rename 前崩溃」窗口。
    private func copyFileAtomic(from source: URL, to destination: URL, fileManager: FileManager) throws {
        let partialURL = URL(fileURLWithPath: destination.path + ".partial")
        try? fileManager.removeItem(at: partialURL)
        try fileManager.copyItem(at: source, to: partialURL)
        try fileManager.moveItem(at: partialURL, to: destination)
    }

    func normalizeAndValidateWithinRoot(_ url: URL, mustBeDirectory: Bool? = nil) throws -> URL {
        let standardized = url.standardizedFileURL
        let root = self.rootDirectoryURL.standardizedFileURL
        guard self.isDescendantOrEqual(standardized, parent: root) else {
            throw NSError(
                domain: "ClashBar.PathSecurity",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "Path escapes ClashBar working directory: \(standardized.path)"])
        }

        if let mustBeDirectory {
            let resolved = standardized.resolvingSymlinksInPath()
            let values = try resolved.resourceValues(forKeys: [.isDirectoryKey])
            if values.isDirectory != mustBeDirectory {
                throw NSError(
                    domain: "ClashBar.PathSecurity",
                    code: 400,
                    userInfo: [
                        NSLocalizedDescriptionKey: mustBeDirectory
                            ? "Expected directory path: \(standardized.path)"
                            : "Expected file path: \(standardized.path)",
                    ])
            }
        }

        return standardized
    }

    private func createDirectoryIfNeeded(_ url: URL, fileManager: FileManager) throws {
        var isDir: ObjCBool = false
        if fileManager.fileExists(atPath: url.path, isDirectory: &isDir) {
            if !isDir.boolValue {
                throw NSError(
                    domain: "ClashBar.PathSecurity",
                    code: 409,
                    userInfo: [NSLocalizedDescriptionKey: "Expected directory but found file: \(url.path)"])
            }
            return
        }

        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// 数据目录内的配置、订阅与运行产物含节点凭据与企业代理密码：
    /// 根目录仅属主可穿越即覆盖目录内全部既有文件（无需逐个改文件权限），每次启动幂等收敛到 0700。
    /// 收紧失败不抛（降级为读回上报，不阻断目录创建与内核启动）；迁移遗留的备份目录同样收紧。
    private func restrictWorkingDirectoriesToOwnerOnly(fileManager: FileManager) {
        for url in [
            self.rootDirectoryURL,
            self.configDirectoryURL,
            self.logsDirectoryURL,
            self.stateDirectoryURL,
            self.iconDirectoryURL,
            self.coreDirectoryURL,
        ] {
            self.restrictDirectoryToOwnerOnly(url, fileManager: fileManager)
        }
        // 老用户在历史版本迁移完成时未收紧的备份目录：存在才幂等补收紧，不存在不碰。
        for url in self.migratedBackupDirectoryURLs where fileManager.fileExists(atPath: url.path) {
            self.restrictDirectoryToOwnerOnly(url, fileManager: fileManager)
        }
    }

    /// 单目录收紧：目录本身是符号链接时 setAttributes 会穿透改到链接目标（可能是用户自有
    /// 目录），跳过不动；其余情况收紧失败也不抛，由读回检查如实上报。根目录为链接时其下
    /// 的应用命名子目录不是链接，仍照常收紧（它们是凭据落点）。
    private func restrictDirectoryToOwnerOnly(_ url: URL, fileManager: FileManager) {
        if !self.isSymbolicLink(url) {
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        }
    }

    /// 单目录读回：符号链接目录记入跳过列表，读回权限不达 0700 记入未收紧列表。
    private func inspectDirectoryRestriction(
        _ url: URL,
        fileManager: FileManager,
        outcome: inout WorkingDirectoryRestrictionOutcome)
    {
        if self.isSymbolicLink(url) {
            outcome.skippedSymlinkPaths.append(url.path)
        }
        let permissions = (try? fileManager.attributesOfItem(atPath: url.path)[.posixPermissions]) as? Int
        if permissions != 0o700 {
            outcome.unrestrictedPaths.append(url.path)
        }
    }

    private func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }

    private var migratedBackupDirectoryURLs: [URL] {
        self.legacyRootDirectoryURLs.map { URL(fileURLWithPath: $0.path + ".migrated.bak") }
    }

    private func isDescendantOrEqual(_ child: URL, parent: URL) -> Bool {
        let childComponents = child.pathComponents
        let parentComponents = parent.pathComponents

        guard parentComponents.count <= childComponents.count else { return false }
        return zip(parentComponents, childComponents).allSatisfy { $0 == $1 }
    }
}

@MainActor
final class ConfigDirectoryManager {
    private let workingDirectoryManager: WorkingDirectoryManager

    private(set) var configDirectory: URL?
    private(set) var availableConfigs: [URL] = []
    private(set) var selectedConfig: URL?

    init(workingDirectoryManager: WorkingDirectoryManager = WorkingDirectoryManager()) {
        self.workingDirectoryManager = workingDirectoryManager
    }

    func chooseConfigDirectory() -> URL? {
        do {
            try self.workingDirectoryManager.bootstrapDirectories()
            let target = try workingDirectoryManager.normalizeAndValidateWithinRoot(
                self.workingDirectoryManager.configDirectoryURL,
                mustBeDirectory: true)
            self.configDirectory = target
            self.reloadConfigs()
            return target
        } catch {
            return nil
        }
    }

    func setConfigDirectory(_ url: URL) {
        guard let safeURL = try? workingDirectoryManager.normalizeAndValidateWithinRoot(url, mustBeDirectory: true),
              safeURL == workingDirectoryManager.configDirectoryURL.standardizedFileURL
        else {
            return
        }
        self.configDirectory = safeURL
        self.reloadConfigs()
    }

    func selectConfig(_ url: URL) {
        guard let configDirectory else { return }
        let safeConfig = try? self.workingDirectoryManager.normalizeAndValidateWithinRoot(url, mustBeDirectory: false)
        guard let safeConfig,
              safeConfig.deletingLastPathComponent() == configDirectory,
              ["yaml", "yml"].contains(safeConfig.pathExtension.lowercased())
        else {
            return
        }
        self.selectedConfig = safeConfig
    }

    @discardableResult
    func reloadConfigs() -> [URL] {
        guard let configDirectory else {
            self.applyScannedConfigs([])
            return []
        }

        let files = Self.scanConfigFiles(in: configDirectory)
        self.applyScannedConfigs(files)
        return files
    }

    func applyScannedConfigs(_ files: [URL]) {
        self.availableConfigs = files
        if let selectedConfig, files.contains(selectedConfig) {
            return
        }
        self.selectedConfig = files.first
    }

    nonisolated static func scanConfigFiles(in directory: URL) -> [URL] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        let children = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles])) ?? []

        return children.filter { fileURL in
            let resolved = fileURL.resolvingSymlinksInPath()
            let isRegularFile = (try? resolved.resourceValues(forKeys: keys).isRegularFile) ?? false
            let fileExtension = fileURL.pathExtension.lowercased()
            return isRegularFile && (fileExtension == "yaml" || fileExtension == "yml")
        }.sorted {
            $0.lastPathComponent < $1.lastPathComponent
        }
    }
}

struct ConfigImportService {
    private let maxRemoteConfigBytes = 5 * 1024 * 1024

    @discardableResult
    func writeConfigData(_ data: Data, to targetURL: URL) throws -> Bool {
        guard !data.isEmpty else {
            throw NSError(
                domain: "ClashBar.ConfigImport",
                code: 422,
                userInfo: [NSLocalizedDescriptionKey: "Remote config response is empty"])
        }

        guard self.validateClashConfigData(data) else {
            let preview = String(data: data.prefix(200), encoding: .utf8) ?? "<binary data>"
            let message = """
            Remote config is not a valid Clash configuration (missing proxy keys). \
            Content preview: \(preview)
            """
            throw NSError(
                domain: "ClashBar.ConfigImport",
                code: 422,
                userInfo: [NSLocalizedDescriptionKey: message])
        }

        if let existing = try? Data(contentsOf: targetURL), existing == data {
            return false
        }

        try data.write(to: targetURL, options: .atomic)
        return true
    }

    private func validateClashConfigData(_ data: Data) -> Bool {
        guard let text = String(data: data, encoding: .utf8) else {
            return false
        }

        // Ignore comments and error pages that merely mention a proxy key.
        let whitespace = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}"))
        let content = text.trimmingCharacters(in: whitespace)
        guard !content.hasPrefix("<") else { return false }
        let keys = ["proxies", "proxy-groups", "proxy-providers"]
        if content.hasPrefix("{"),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        {
            return keys.contains { object[$0] != nil }
        }
        let flowMapping = content.hasPrefix("{") && content.hasSuffix("}")
        let body = flowMapping ? content.dropFirst().dropLast() : content[...]
        return body.split(whereSeparator: { $0.isNewline || (flowMapping && $0 == ",") }).contains { line in
            guard let colon = line.firstIndex(of: ":") else { return false }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            return keys.contains { key == $0 || key == "\"\($0)\"" || key == "'\($0)'" }
        }
    }

    func validateImport(_ data: Data) throws {
        guard !data.isEmpty else {
            throw NSError(
                domain: "ClashBar.ConfigImport",
                code: 422,
                userInfo: [NSLocalizedDescriptionKey: "Remote config response is empty"])
        }

        guard self.validateClashConfigData(data) else {
            let message = "Invalid Clash configuration. Expected proxies, proxy-groups or proxy-providers."
            throw NSError(
                domain: "ClashBar.ConfigImport",
                code: 422,
                userInfo: [NSLocalizedDescriptionKey: message])
        }
    }

    func normalizedConfigFileName(_ fileName: String, fallback: String? = nil) -> String? {
        let trimmed = fileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = trimmed.isEmpty ? (fallback ?? "") : trimmed
        let candidate = URL(fileURLWithPath: baseName).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty, candidate != ".", candidate != ".." else { return nil }

        let ext = (candidate as NSString).pathExtension.lowercased()
        if ext.isEmpty {
            return "\(candidate).yaml"
        }
        guard ext == "yaml" || ext == "yml" else { return nil }
        return candidate
    }

    /// 订阅文件名取 host 而不是路径/查询：不同订阅的路径常为 /config.yaml
    /// 这类通用名，用 host 命名可避免撞名（源自 flowke）。
    func inferredRemoteConfigFileName(from remoteURL: URL) -> String {
        guard let host = remoteURL.host?.trimmingCharacters(in: .whitespacesAndNewlines), !host.isEmpty else {
            return "remote-config.yaml"
        }
        let safeHost = host.replacingOccurrences(of: ":", with: "-")
        return "\(safeHost).yaml"
    }

    /// Subscriptions often embed a human-readable title in the document itself.
    /// Clash itself does not require a name field, so callers must
    /// always retain a URL-based fallback.（源自 flowke，订阅展示名推断）
    func inferredRemoteConfigDisplayName(from data: Data) -> String? {
        guard let text = String(data: data, encoding: .utf8),
              let document = try? Yams.compose(yaml: text),
              document.mapping != nil
        else {
            return nil
        }

        let topLevelKeys = ["name", "display-name", "display_name", "profile-name", "profile_name", "title", "remarks"]
        for key in topLevelKeys {
            if let name = self.normalizedRemoteConfigDisplayName(document[key]?.string) {
                return name
            }
        }

        // A few providers wrap metadata under profile or metadata. Do not
        // inspect proxy names/groups: those are not subscription titles.
        for containerKey in ["profile", "metadata", "meta"] {
            guard let container = document[containerKey] else { continue }
            for key in ["name", "display-name", "display_name", "title", "remarks"] {
                if let name = self.normalizedRemoteConfigDisplayName(container[key]?.string) {
                    return name
                }
            }
        }
        return nil
    }

    private func normalizedRemoteConfigDisplayName(_ raw: String?) -> String? {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty, !value.contains("/"),
              !value.contains("\\"), !value.contains(":") else { return nil }
        value = value.unicodeScalars
            .filter { !CharacterSet.controlCharacters.contains($0) }
            .map(String.init)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value != ".", value != "..", value.count <= 120 else { return nil }
        if value.lowercased().hasSuffix(".yaml") {
            value = String(value.dropLast(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if value.lowercased().hasSuffix(".yml") {
            value = String(value.dropLast(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !value.isEmpty else { return nil }
        return value
    }

    func isSupportedRemoteConfigURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    func downloadRemoteConfigData(
        from remoteURL: URL,
        userAgent: String? = nil,
        proxy: CorpProxyEndpoint? = nil) async throws -> Data
    {
        // 前置代理端点非空时自建会话（内网企业代理通道，Issue #2）；
        // 代理字典在当前并发域内构造，避免 Any 跨域。
        let session: URLSession
        if let proxy {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 30
            configuration.connectionProxyDictionary = proxy.urlSessionProxyDictionary
            session = URLSession(configuration: configuration)
        } else {
            session = URLSessionFactory.makeEphemeralSession(options: .init(
                timeoutIntervalForRequest: 15,
                timeoutIntervalForResource: 30))
        }
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: remoteURL)
        if let userAgent {
            let trimmed = userAgent.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                request.setValue(trimmed, forHTTPHeaderField: "User-Agent")
            }
        }

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard 200..<300 ~= http.statusCode else {
            throw APIError.statusCode(http.statusCode, HTTPURLResponse.localizedString(forStatusCode: http.statusCode))
        }

        if http.expectedContentLength > Int64(self.maxRemoteConfigBytes) {
            throw self.remoteConfigTooLargeError(limit: self.maxRemoteConfigBytes)
        }

        var data = Data()
        data.reserveCapacity(min(self.maxRemoteConfigBytes, 64 * 1024))
        for try await byte in bytes {
            if data.count >= self.maxRemoteConfigBytes {
                throw self.remoteConfigTooLargeError(limit: self.maxRemoteConfigBytes)
            }
            data.append(byte)
        }
        return data
    }

    private func remoteConfigTooLargeError(limit: Int) -> NSError {
        NSError(
            domain: "ClashBar.ConfigImport",
            code: 413,
            userInfo: [NSLocalizedDescriptionKey: "Remote config exceeds size limit (\(limit) bytes)"])
    }
}

@MainActor
final class ConfigService {
    let configManager: ConfigDirectoryManager
    let configImportService: ConfigImportService

    init(
        configManager: ConfigDirectoryManager,
        configImportService: ConfigImportService)
    {
        self.configManager = configManager
        self.configImportService = configImportService
    }

    var configDirectory: URL? {
        self.configManager.configDirectory
    }

    var availableConfigs: [URL] {
        self.configManager.availableConfigs
    }

    var selectedConfig: URL? {
        self.configManager.selectedConfig
    }

    func isSelected(_ file: URL) -> Bool {
        self.selectedConfig?.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path
    }

    func chooseConfigDirectory() -> URL? {
        self.configManager.chooseConfigDirectory()
    }

    func setConfigDirectory(_ url: URL) {
        self.configManager.setConfigDirectory(url)
    }

    func selectConfig(_ url: URL) {
        self.configManager.selectConfig(url)
    }

    @discardableResult
    func reloadConfigs() -> [URL] {
        self.configManager.reloadConfigs()
    }

    func applyScannedConfigs(_ files: [URL]) {
        self.configManager.applyScannedConfigs(files)
    }

    @discardableResult
    func writeConfigData(_ data: Data, to targetURL: URL) throws -> Bool {
        try self.configImportService.writeConfigData(data, to: targetURL)
    }

    func normalizedConfigFileName(_ fileName: String, fallback: String? = nil) -> String? {
        self.configImportService.normalizedConfigFileName(fileName, fallback: fallback)
    }

    func inferredRemoteConfigFileName(from remoteURL: URL) -> String {
        self.configImportService.inferredRemoteConfigFileName(from: remoteURL)
    }

    func isSupportedRemoteConfigURL(_ url: URL) -> Bool {
        self.configImportService.isSupportedRemoteConfigURL(url)
    }

    func downloadRemoteConfigData(
        from remoteURL: URL,
        userAgent: String? = nil,
        proxy: CorpProxyEndpoint? = nil) async throws -> Data
    {
        try await self.configImportService.downloadRemoteConfigData(
            from: remoteURL,
            userAgent: userAgent,
            proxy: proxy)
    }
}
