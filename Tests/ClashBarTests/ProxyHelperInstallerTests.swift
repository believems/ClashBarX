import Darwin
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

final class ProxyHelperInstallerTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("ClashBarHelperLookup-\(UUID().uuidString)", isDirectory: true)

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: self.root.path) {
            try FileManager.default.removeItem(at: self.root)
        }
        try super.tearDownWithError()
    }

    func testXcodeRunFindsHelperBesideExecutableInBothConfigurations() throws {
        for configuration in ["Debug", "Release"] {
            let products = self.root.appendingPathComponent("DerivedData/Build/Products/\(configuration)")
            let executable = products.appendingPathComponent("ClashBar")
            let helper = products.appendingPathComponent("ClashBarProxyHelper")
            try self.createExecutable(at: helper)

            XCTAssertEqual(
                ProxyHelperInstaller.helperBinaryURL(bundleURL: products, executableURL: executable), helper)
        }
    }

    func testMissingHelperDoesNotUseAnotherConfiguration() throws {
        let products = self.root.appendingPathComponent("Build/Products")
        try self.createExecutable(at: products.appendingPathComponent("Debug/ClashBarProxyHelper"))

        XCTAssertNil(ProxyHelperInstaller.helperBinaryURL(
            bundleURL: products.appendingPathComponent("Release"),
            executableURL: products.appendingPathComponent("Release/ClashBar")))
    }

    func testPackagedAppUsesEmbeddedHelper() throws {
        let app = self.root.appendingPathComponent("Applications/ClashBar.app")
        let helper = app.appendingPathComponent(ProxyHelperConstants.helperBundleProgram)
        try self.createExecutable(at: helper)
        try self.createFile(at: app.appendingPathComponent(ProxyHelperConstants.helperBundlePlist))
        try self.createExecutable(at: app.deletingLastPathComponent().appendingPathComponent("ClashBarProxyHelper"))

        XCTAssertEqual(ProxyHelperInstaller.helperBinaryURL(
            bundleURL: app, executableURL: app.appendingPathComponent("Contents/MacOS/ClashBar")), helper)
    }

    func testIncompleteAppDoesNotUseExternalHelper() throws {
        let app = self.root.appendingPathComponent("Applications/ClashBar.app")
        try self.createExecutable(at: app.appendingPathComponent(ProxyHelperConstants.helperBundleProgram))
        try self.createExecutable(at: app.deletingLastPathComponent().appendingPathComponent("ClashBarProxyHelper"))

        XCTAssertNil(ProxyHelperInstaller.helperBinaryURL(
            bundleURL: app, executableURL: app.appendingPathComponent("Contents/MacOS/ClashBar")))
    }

    func testNonExecutableHelperIsRejected() throws {
        let products = self.root.appendingPathComponent("Build/Products/Debug")
        try self.createFile(at: products.appendingPathComponent("ClashBarProxyHelper"))

        XCTAssertNil(ProxyHelperInstaller.helperBinaryURL(
            bundleURL: products, executableURL: products.appendingPathComponent("ClashBar")))
    }

    func testSharedPackageSchemeBuildsHelperAlongsideApp() throws {
        let project = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let scheme = try XMLDocument(contentsOf: project.appendingPathComponent(
            ".swiftpm/xcode/xcshareddata/xcschemes/ClashBar.xcscheme"))
        let entries = try scheme.nodes(forXPath: "/Scheme/BuildAction/BuildActionEntries/BuildActionEntry")
        for target in ["ClashBar", "ClashBarProxyHelper"] {
            let entry = try XCTUnwrap(entries.compactMap { $0 as? XMLElement }.first {
                $0.elements(forName: "BuildableReference").first?
                    .attribute(forName: "BlueprintIdentifier")?.stringValue == target
            })
            for action in ["buildForRunning", "buildForProfiling", "buildForArchiving", "buildForTesting"] {
                XCTAssertEqual(entry.attribute(forName: action)?.stringValue, "YES", "\(target): \(action)")
            }
        }
    }

    func testInstallCommandClearsQuarantineAndProvenance() {
        // macOS 15+ 的 com.apple.provenance 会令 launchd 拒载（bootstrap 5: EIO），
        // 安装命令必须对二进制与 plist 都清除 quarantine＋provenance 并在 bootstrap 前校验。
        // 命令内路径经 shellQuoted 加单引号，断言用同款形态。
        let command = ProxyHelperInstaller.installShellCommand(
            sourceBinary: "/tmp/src/com.clashbar.helper",
            sourcePlist: "/tmp/src/com.clashbar.helper.plist")
        for target in [ProxyHelperConstants.installedHelperPath, ProxyHelperConstants.installedPlistPath] {
            let quoted = AdministratorShell.shellQuoted(target)
            XCTAssertTrue(command.contains("xattr -d com.apple.quarantine \(quoted)"), target)
            XCTAssertTrue(command.contains("xattr -d com.apple.provenance \(quoted)"), target)
            XCTAssertTrue(command.contains("xattr -p com.apple.quarantine \(quoted)"), target)
            XCTAssertTrue(command.contains("xattr -p com.apple.provenance \(quoted)"), target)
        }
        // 落盘必须在 launchd 派生的干净上下文（下载来源进程树里 cp/xattr -d 清不掉 provenance），
        // 用 cat 重写＋sentinel 回传退出码；不得再用 cp 直接落盘目标。
        XCTAssertTrue(command.contains("launchctl submit -l \(ProxyHelperConstants.machServiceName).install"))
        // 作业 label 必须随服务名派生（件G 改名不彻底回归锁：曾硬编码旧名）。
        XCTAssertTrue(command.contains("launchctl submit -l com.clashbar.proxyhelper.install"))
        // v1.4.0 件G G2：改名迁移段——旧服务名 bootout＋旧三件清理（幂等，|| true）。
        XCTAssertTrue(command.contains("launchctl bootout system/com.clashbar.helper >/dev/null 2>&1 || true"))
        let legacy = ProxyHelperConstants.legacyServiceName
        XCTAssertTrue(command.contains(
            "/bin/rm -f \"/Library/PrivilegedHelperTools/\(legacy)\" \"/Library/LaunchDaemons/\(legacy).plist\" \"/Library/PrivilegedHelperTools/\(legacy).version\""))
        XCTAssertEqual(ProxyHelperConstants.machServiceName, "com.clashbar.proxyhelper")
        XCTAssertEqual(ProxyHelperConstants.helperVersion, 7)
        XCTAssertTrue(command
            .contains(
                "/bin/cat \(AdministratorShell.shellQuoted("/tmp/src/com.clashbar.helper")) > \(AdministratorShell.shellQuoted(ProxyHelperConstants.installedHelperPath))"))
        XCTAssertTrue(command.contains("/bin/echo $? > /tmp/clashbarx-helper-install.done"))
        XCTAssertTrue(command.contains("while [ ! -f /tmp/clashbarx-helper-install.done ]"))
        XCTAssertFalse(command.contains("/tmp/clashbar-helper-install"))
        XCTAssertFalse(command.contains("/bin/cp -X"))
    }

    func testSystemProxyToggleWiresHelperInstall() throws {
        // 回归锁：v1.3.3 曾出现 installOrUpdateHelper() 零调用点→点开关不自愈（客户实证）。
        // 锁定 toggleSystemProxy 的 enabled 分支在就绪判定不满足时调用 installOrUpdateHelper。
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/ViewModels/AppViewModel+Proxy.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        guard let toggleRange = text.range(of: "func toggleSystemProxy") else {
            return XCTFail("toggleSystemProxy not found")
        }
        let body = text[toggleRange.lowerBound...]
        guard let installCall = body.range(of: "installOrUpdateHelper()") else {
            return XCTFail("toggleSystemProxy must call installOrUpdateHelper when helper not current")
        }
        guard let guardCall = body.range(of: "installedHelperIsCurrent()") else {
            return XCTFail("toggleSystemProxy must gate install on installedHelperIsCurrent")
        }
        XCTAssertLessThan(guardCall.lowerBound, installCall.lowerBound)
    }

    func testQuarantineDetectionViaSetxattr() throws {
        let file = self.root.appendingPathComponent("tagged")
        try self.createFile(at: file)
        let value = "0081;00000000;ClashBarTests;"
        let result = value.withCString { pointer in
            setxattr(file.path, "com.apple.quarantine", pointer, strlen(pointer), 0, 0)
        }
        XCTAssertEqual(result, 0)
        XCTAssertTrue(ProxyHelperInstaller.hasQuarantine(atPath: file.path))
        // 注：macOS 15+ 新建文件可能自动带 com.apple.provenance（环境依赖），
        // 故不对 hasProvenance 做阴性断言；provenance 的清除由安装命令回归测试覆盖。
    }

    private func createExecutable(at url: URL) throws {
        try self.createFile(at: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func createFile(at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: url)
    }
}
