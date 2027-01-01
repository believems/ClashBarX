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
        // 安装脚本必须对二进制与 plist 都清除 quarantine＋provenance 并在 bootstrap 前校验。
        // 件N：脚本改为步骤序列生成，路径经变量引用，断言按变量形态核对。
        let plan = self.installPlan()
        let command = plan.script

        // N6：暂存件（.new）在内层作业里清除 quarantine＋provenance（内层变量 CB_ 前缀，评审 M2）。
        XCTAssertTrue(command.contains("\"$CB_XATTR\" -c \"$CB_NEW_BIN\" \"$CB_NEW_PLIST\""))
        for target in ["\"$CB_NEW_BIN\"", "\"$CB_NEW_PLIST\""] {
            XCTAssertTrue(command.contains("\"$CB_XATTR\" -d com.apple.quarantine \(target)"), target)
            XCTAssertTrue(command.contains("\"$CB_XATTR\" -d com.apple.provenance \(target)"), target)
        }
        // N6：bootstrap 前对最终落盘件校验 quarantine／provenance 已清除
        // （probe 与 bootstrap 步骤的先后由 HelperInstallTransactionTests 的步骤顺序断言覆盖，
        // 回滚函数体内也含 bootstrap 调用，文本位置比较不可用）。
        for target in ["\"$BIN\"", "\"$PLIST\""] {
            for attribute in ["com.apple.quarantine", "com.apple.provenance"] {
                let probe = "\"$XATTR\" -p \(attribute) \(target)"
                XCTAssertNotNil(command.firstRange(of: probe), probe)
            }
        }
        // N6：落盘必须在 launchd 派生的干净上下文（下载来源进程树里 cp/xattr -d 清不掉
        // provenance），submit＋sentinel 回传退出码的机制不得回退；作业 label 随服务名派生。
        XCTAssertTrue(command.contains("\"$LAUNCHCTL\" submit -l \"$JOB_LABEL\" -- /bin/sh \"$INNER\""))
        XCTAssertEqual(
            ProxyHelperConstants.machServiceName, "com.clashbar.proxyhelper",
            "件G 改名不彻底回归锁：作业 label 随服务名派生，曾硬编码旧名")
        XCTAssertTrue(command.contains("JOB_LABEL=\"$SERVICE.install\""))
        XCTAssertTrue(command.contains("/bin/echo $? > \"$CB_DONE\""))
        XCTAssertTrue(command.contains("while [ ! -f \"$DONE\" ]"))
        // N6：legacy 服务名迁移段——旧服务名 bootout＋旧三件清理（幂等）。
        XCTAssertTrue(command.contains("\"$LAUNCHCTL\" bootout \"system/$LEGACY_SERVICE\" >/dev/null 2>&1 || true"))
        XCTAssertTrue(command.contains("/bin/rm -f \"$LEGACY_BIN\" \"$LEGACY_PLIST\" \"$LEGACY_VERSION\""))
        XCTAssertEqual(ProxyHelperConstants.legacyServiceName, "com.clashbar.helper")
        XCTAssertEqual(ProxyHelperConstants.helperVersion, 8)
        XCTAssertTrue(command.contains("EXPECT_VERSION='8'"))
        // N3：暂存名在目标目录内，替换后版本文件最后落盘＝提交点。
        XCTAssertTrue(command.contains("NEW_BIN=\"$BIN.new\""))
        XCTAssertTrue(command.contains("NEW_PLIST=\"$PLIST.new\""))
        XCTAssertTrue(command.contains("BACKUP_DIR=\"$HTD/.clashbarx-helper-previous\""))
        XCTAssertEqual(
            plan.innerSteps.map(\.kind),
            [.stageNewFiles, .replaceBinary, .replacePlist, .commitVersionFile])
        // N5：提交点之后先写待确认标记再等回执，nonce 进入脚本文本。
        let markerWrite = command.firstRange(of: "/bin/echo pending > \"$MARKER\"")
        let receiptWait = command.firstRange(of: "while [ \"$i\" -lt \"$RECEIPT_WAIT\" ]")
        XCTAssertNotNil(markerWrite)
        XCTAssertNotNil(receiptWait)
        if let markerWrite, let receiptWait {
            XCTAssertLessThan(markerWrite.lowerBound, receiptWait.lowerBound)
        }
        // C1：内层作业与哨兵不落 /tmp 固定路径，工作目录由 mktemp 私有创建并随 trap 清理。
        XCTAssertFalse(command.contains("/tmp/clashbar-helper-install"))
        XCTAssertFalse(command.contains("clashbarx-helper-install"))
        XCTAssertTrue(command.contains("/usr/bin/mktemp -d '/var/tmp/clashbarx-helper.XXXXXXXXXXXX'"))
        XCTAssertTrue(command.contains("trap cleanup EXIT"))
        XCTAssertFalse(command.contains("/bin/cp -X"))
    }

    func testInstallCommandWithoutConfirmationOmitsReceiptPhase() {
        // 无确认握手（如孤儿清理授权安装）时不得包含标记／回执步骤，装完即成功。
        var options = HelperInstallScriptOptions(
            sourceBinaryPath: "/tmp/src/com.clashbar.proxyhelper",
            sourcePlistPath: "/tmp/src/com.clashbar.proxyhelper.plist")
        let plan = HelperInstallScript.plan(options)
        XCTAssertFalse(plan.steps.map(\.kind).contains(.awaitReceipt))
        XCTAssertTrue(plan.steps.map(\.kind).contains(.finishConfirmed))
        options.confirmation = HelperInstallConfirmation(
            markerPath: "/tmp/confirm/marker",
            receiptPath: "/tmp/confirm/receipt",
            statusPath: "/tmp/confirm/status",
            nonce: "nonce")
        let confirmedPlan = HelperInstallScript.plan(options)
        XCTAssertTrue(confirmedPlan.steps.map(\.kind).contains(.awaitReceipt))
        XCTAssertTrue(confirmedPlan.script.contains("/tmp/confirm/receipt"))
        XCTAssertTrue(plan.script.contains("HAVE_CONFIRM=0"))
        XCTAssertTrue(confirmedPlan.script.contains("HAVE_CONFIRM=1"))
    }

    private func installPlan() -> HelperInstallScriptPlan {
        var options = HelperInstallScriptOptions(
            sourceBinaryPath: "/tmp/src/com.clashbar.proxyhelper",
            sourcePlistPath: "/tmp/src/com.clashbar.proxyhelper.plist")
        options.confirmation = HelperInstallConfirmation(
            markerPath: "/tmp/confirm/pending-marker",
            receiptPath: "/tmp/confirm/receipt",
            statusPath: "/tmp/confirm/status",
            nonce: "INSTALL-NONCE")
        return HelperInstallScript.plan(options)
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
