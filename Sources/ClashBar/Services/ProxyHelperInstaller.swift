import Darwin
import Foundation
import ProxyHelperShared
import ServiceManagement

enum ProxyHelperInstaller {
    private struct HelperSource {
        let binaryURL: URL
        let plistURL: URL?
    }

    static func installedHelperVersion() -> Int? {
        guard let raw = try? String(
            contentsOfFile: ProxyHelperConstants.installedVersionPath,
            encoding: .utf8),
            let version = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        else {
            return nil
        }
        return version
    }

    static func installedHelperIsCurrent() -> Bool {
        FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath)
            && FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
            && self.installedHelperVersion() == ProxyHelperConstants.helperVersion
            && !self.hasQuarantine(atPath: ProxyHelperConstants.installedHelperPath)
            && !self.hasQuarantine(atPath: ProxyHelperConstants.installedPlistPath)
            && !self.hasProvenance(atPath: ProxyHelperConstants.installedHelperPath)
            && !self.hasProvenance(atPath: ProxyHelperConstants.installedPlistPath)
    }

    static func hasQuarantine(atPath path: String) -> Bool {
        getxattr(path, "com.apple.quarantine", nil, 0, 0, 0) >= 0
    }

    /// macOS 15+ 给下载来源的可执行文件打 com.apple.provenance 标记，`xattr -c` 清不掉，
    /// launchd 见带标记的守护进程二进制会拒载（bootstrap 报 5: Input/output error）。
    static func hasProvenance(atPath path: String) -> Bool {
        getxattr(path, "com.apple.provenance", nil, 0, 0, 0) >= 0
    }

    static func helperSourceAvailable() -> Bool {
        self.resolveHelperSource() != nil
    }

    static func developmentHelperSourceAvailable() -> Bool {
        self.resolveDevelopmentHelperSource() != nil
    }

    static func helperBinaryURL() -> URL? {
        self.resolveHelperSource()?.binaryURL
    }

    static func helperBinaryURL(
        bundleURL: URL,
        executableURL: URL?) -> URL?
    {
        self.resolveHelperSource(
            bundleURL: bundleURL,
            executableURL: executableURL)?.binaryURL
    }

    static func installBundledHelper(
        prefixCommands: [String] = [],
        authorizationPrompt: String? = nil,
        confirmation: HelperInstallConfirmation? = nil) async throws
    {
        guard let source = self.resolveHelperSource() else {
            throw SystemProxyServiceError.helperNotBundled
        }

        let temporaryPlistURL: URL?
        let plistURL: URL
        if let sourcePlistURL = source.plistURL {
            temporaryPlistURL = nil
            plistURL = sourcePlistURL
        } else {
            let generatedPlistURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("ClashBar-Helper-\(UUID().uuidString).plist")
            try self.writeDevelopmentHelperPlist(to: generatedPlistURL)
            temporaryPlistURL = generatedPlistURL
            plistURL = generatedPlistURL
        }
        defer {
            if let temporaryPlistURL {
                try? FileManager.default.removeItem(at: temporaryPlistURL)
            }
        }

        let command = self.installShellCommand(
            sourceBinary: source.binaryURL.path,
            sourcePlist: plistURL.path,
            prefixCommands: prefixCommands,
            confirmation: confirmation)

        try await Task.detached(priority: .userInitiated) {
            try AdministratorShell.run(
                command,
                prompt: authorizationPrompt,
                cancelled: SystemProxyServiceError.helperAuthorizationCancelled,
                failed: SystemProxyServiceError.helperInstallFailed)
        }.value
        // v1.4.0 件G G2（评审 P2-5，对齐上游 e4283c1a）：SMAppService 旧注册在安装成功后卸载，
        // 且迁移不得因 unregister 失败而中断。
        try? await SMAppService.daemon(plistName: "\(ProxyHelperConstants.legacyServiceName).plist").unregister()
    }

    private static func resolveHelperSource(
        bundleURL: URL = Bundle.main.bundleURL,
        executableURL: URL? = Bundle.main.executableURL) -> HelperSource?
    {
        let bundledBinaryURL = bundleURL.appendingPathComponent(ProxyHelperConstants.helperBundleProgram)
        let bundledPlistURL = bundleURL.appendingPathComponent(ProxyHelperConstants.helperBundlePlist)
        if FileManager.default.isExecutableFile(atPath: bundledBinaryURL.path),
           FileManager.default.fileExists(atPath: bundledPlistURL.path)
        {
            return HelperSource(binaryURL: bundledBinaryURL, plistURL: bundledPlistURL)
        }

        guard bundleURL.pathExtension != "app" else { return nil }
        return self.resolveDevelopmentHelperSource(
            bundleURL: bundleURL,
            executableURL: executableURL)
    }

    private static func resolveDevelopmentHelperSource(
        bundleURL: URL = Bundle.main.bundleURL,
        executableURL: URL? = Bundle.main.executableURL) -> HelperSource?
    {
        if bundleURL.pathExtension == "app" {
            let productsDirectory = bundleURL.deletingLastPathComponent()
            guard ["Debug", "Release"].contains(productsDirectory.lastPathComponent),
                  productsDirectory.deletingLastPathComponent().lastPathComponent == "Products"
            else { return nil }
            let binaryURL = bundleURL.appendingPathComponent(ProxyHelperConstants.helperBundleProgram)
            let plistURL = bundleURL.appendingPathComponent(ProxyHelperConstants.helperBundlePlist)
            guard FileManager.default.isExecutableFile(atPath: binaryURL.path),
                  FileManager.default.fileExists(atPath: plistURL.path)
            else { return nil }
            return HelperSource(binaryURL: binaryURL, plistURL: plistURL)
        }

        guard let executableDirectory = executableURL?.deletingLastPathComponent(),
              ["debug", "release"].contains(executableDirectory.lastPathComponent.lowercased())
        else { return nil }
        let binaryURL = executableDirectory.appendingPathComponent("ClashBarProxyHelper")
        guard FileManager.default.isExecutableFile(atPath: binaryURL.path) else { return nil }
        return HelperSource(binaryURL: binaryURL, plistURL: nil)
    }

    private static func writeDevelopmentHelperPlist(to url: URL) throws {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(ProxyHelperConstants.machServiceName)</string>
            <key>MachServices</key>
            <dict>
                <key>\(ProxyHelperConstants.machServiceName)</key>
                <true/>
            </dict>
            <key>Program</key>
            <string>\(ProxyHelperConstants.installedHelperPath)</string>
        </dict>
        </plist>
        """
        try plist.write(to: url, atomically: true, encoding: .utf8)
    }

    /// 件N：安装脚本由步骤序列生成（见 HelperInstallScript），保留 launchctl submit
    /// 落盘上下文与 sentinel 机制（osascript 进程树的 provenance 实证修复，不得回退）。
    static func installShellCommand(
        sourceBinary: String,
        sourcePlist: String,
        prefixCommands: [String] = [],
        confirmation: HelperInstallConfirmation? = nil) -> String
    {
        var options = HelperInstallScriptOptions(
            sourceBinaryPath: sourceBinary,
            sourcePlistPath: sourcePlist)
        options.prefixCommands = prefixCommands
        options.confirmation = confirmation
        return HelperInstallScript.plan(options).script
    }
}
