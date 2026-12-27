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
        authorizationPrompt: String? = nil) async throws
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
            prefixCommands: prefixCommands)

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

    static func installShellCommand(
        sourceBinary: String,
        sourcePlist: String,
        prefixCommands: [String] = []) -> String
    {
        let binary = AdministratorShell.shellQuoted(sourceBinary)
        let plist = AdministratorShell.shellQuoted(sourcePlist)
        let destBinary = AdministratorShell.shellQuoted(ProxyHelperConstants.installedHelperPath)
        let destPlist = AdministratorShell.shellQuoted(ProxyHelperConstants.installedPlistPath)
        let versionFile = AdministratorShell.shellQuoted(ProxyHelperConstants.installedVersionPath)
        let label = ProxyHelperConstants.machServiceName
        let prefixSection = prefixCommands.isEmpty ? "" : prefixCommands.joined(separator: "\n") + "\n"

        // macOS 15+ 给「下载来源进程树」创建的文件重新打 com.apple.provenance，
        // 该上下文里 xattr -d 退 0 但标记仍在（2026-12-26 本机+客户双实证）。
        // 故落盘改到 launchd 派生的一次性 root 任务（干净上下文）里用 cat 重写，
        // 以 sentinel 回传退出码；外层等待+校验+bootstrap。
        // 件G：作业 label 随服务名派生，改名迁移后旧 label 不再复用。
        let jobLabel = "\(ProxyHelperConstants.machServiceName).install"
        let legacyHelper = "\"/Library/PrivilegedHelperTools/\(ProxyHelperConstants.legacyServiceName)\""
        let legacyPlist = "\"/Library/LaunchDaemons/\(ProxyHelperConstants.legacyServiceName).plist\""
        let legacyVersion = "\"/Library/PrivilegedHelperTools/\(ProxyHelperConstants.legacyServiceName).version\""
        let innerPath = "/tmp/clashbar-helper-install.sh"
        let outPath = "/tmp/clashbar-helper-install.out"
        let errPath = "/tmp/clashbar-helper-install.err"
        let donePath = "/tmp/clashbar-helper-install.done"

        return """
        \(prefixSection)set -e
        /bin/mkdir -p /Library/PrivilegedHelperTools /Library/LaunchDaemons
        /bin/launchctl bootout system/\(label) >/dev/null 2>&1 || true
        /bin/rm -f \(destBinary) \(destPlist) \(versionFile)
        /bin/launchctl bootout system/\(ProxyHelperConstants.legacyServiceName) >/dev/null 2>&1 || true
        /bin/rm -f \(legacyHelper) \(legacyPlist) \(legacyVersion)
        /bin/rm -f \(innerPath) \(outPath) \(errPath) \(donePath)
        /bin/cat > \(innerPath) <<'CLASHBAR_INSTALL_EOF'
        (
          set -e
          /bin/cat \(binary) > \(destBinary)
          /bin/cat \(plist) > \(destPlist)
          /usr/sbin/chown root:wheel \(destBinary) \(destPlist)
          /bin/chmod 755 \(destBinary)
          /bin/chmod 644 \(destPlist)
          /usr/bin/xattr -c \(destBinary) \(destPlist) 2>/dev/null || true
          /usr/bin/xattr -d com.apple.quarantine \(destBinary) 2>/dev/null || true
          /usr/bin/xattr -d com.apple.quarantine \(destPlist) 2>/dev/null || true
          /usr/bin/xattr -d com.apple.provenance \(destBinary) 2>/dev/null || true
          /usr/bin/xattr -d com.apple.provenance \(destPlist) 2>/dev/null || true
          /bin/echo \(ProxyHelperConstants.helperVersion) > \(versionFile)
        )
        /bin/echo $? > \(donePath)
        CLASHBAR_INSTALL_EOF
        /bin/launchctl submit -l \(jobLabel) -- /bin/sh \(innerPath) >\(outPath) 2>\(errPath)
        i=0
        while [ ! -f \(donePath) ] && [ "$i" -lt 60 ]; do /bin/sleep 0.5; i=$((i+1)); done
        /bin/launchctl remove \(jobLabel) >/dev/null 2>&1 || true
        if [ ! -f \(donePath) ]; then
            echo "Helper install job did not complete." >&2
            /bin/cat \(errPath) >&2 2>/dev/null || true
            exit 1
        fi
        rc=$(/bin/cat \(donePath))
        /bin/rm -f \(innerPath) \(donePath)
        if [ "$rc" != "0" ]; then
            /bin/cat \(errPath) >&2 2>/dev/null || true
            exit 1
        fi
        /bin/rm -f \(outPath) \(errPath)
        if /usr/bin/xattr -p com.apple.quarantine \(destBinary) >/dev/null 2>&1; then
            echo "Failed to remove quarantine attribute from helper binary." >&2
            exit 1
        fi
        if /usr/bin/xattr -p com.apple.quarantine \(destPlist) >/dev/null 2>&1; then
            echo "Failed to remove quarantine attribute from helper plist." >&2
            exit 1
        fi
        if /usr/bin/xattr -p com.apple.provenance \(destBinary) >/dev/null 2>&1; then
            echo "Failed to remove provenance attribute from helper binary." >&2
            exit 1
        fi
        if /usr/bin/xattr -p com.apple.provenance \(destPlist) >/dev/null 2>&1; then
            echo "Failed to remove provenance attribute from helper plist." >&2
            exit 1
        fi
        /bin/launchctl enable system/\(label) >/dev/null 2>&1 || true
        if ! /bin/launchctl bootstrap system \(destPlist) 2>/dev/null; then
            /bin/sleep 0.1
            /bin/launchctl bootout system/\(label) >/dev/null 2>&1 || true
            /bin/launchctl bootstrap system \(destPlist)
        fi
        /bin/launchctl kickstart -k system/\(label)
        """
    }
}
