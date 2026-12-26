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
