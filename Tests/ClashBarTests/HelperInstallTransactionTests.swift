import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// 件N：Helper 安装事务与回滚的沙箱测试。root 路径与工具路径全部重定向到临时目录，
/// `launchctl`／`chown`／`file` 换成测试自备假工具，用 `/bin/sh` 真实执行生成的脚本，
/// 覆盖 V1-N 的七种结局（预检失败、写入中断、提交点前／后 bootstrap 失败、新 Helper
/// 不应答、回执内容不符、回滚自身失败、无旧件首装）与三件套实际内容、旧任务重新
/// bootstrap 的调用次数。绝不在开发机上真实触发授权安装。
final class HelperInstallTransactionTests: XCTestCase {
    private struct Sandbox {
        let helperToolsDirectory: URL
        let launchDaemonsDirectory: URL
        let sourceBinary: URL
        let sourcePlist: URL
        let toolsDirectory: URL
        let confirmDirectory: URL
        let launchctlLogPath: String
        let markerPath: String
        let receiptPath: String
        let statusPath: String
        var options: HelperInstallScriptOptions
    }

    private struct ScriptRun {
        let exitCode: Int32
        let standardError: String
    }

    private let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("ClashBarHelperTx-\(UUID().uuidString)", isDirectory: true)

    private let service = ProxyHelperConstants.machServiceName

    private let oldBinaryPayload = Data("OLD-HELPER-BINARY-PAYLOAD".utf8)
    private let oldPlistPayload = Data("OLD-PLIST-PAYLOAD".utf8)
    private let newBinaryPayload = Data("NEW-HELPER-BINARY-PAYLOAD".utf8)
    private let validPlistPayload = Data(
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>com.clashbar.proxyhelper</string>
        </dict>
        </plist>
        """.utf8)

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: self.root.path) {
            try FileManager.default.removeItem(at: self.root)
        }
        try super.tearDownWithError()
    }

    // MARK: - 脚本结构（不执行）

    func testPlanOrdersTransactionSteps() throws {
        let plan = HelperInstallScript.plan(self.planOptions())
        let kinds = plan.steps.map(\.kind)
        func ordered(_ first: HelperInstallScriptStep.Kind, _ second: HelperInstallScriptStep.Kind) {
            guard let firstIndex = kinds.firstIndex(of: first),
                  let secondIndex = kinds.firstIndex(of: second)
            else {
                return XCTFail("missing step \(first) or \(second)")
            }
            XCTAssertLessThan(firstIndex, secondIndex)
        }
        // 件N 事务顺序：预检 → 备份 → 回滚定义 → 停旧任务 → legacy 清理 → 暂存提交 →
        // 属性校验 → bootstrap／kickstart → 等回执 → 报告已确认。
        ordered(.preflight, .backup)
        ordered(.backup, .rollbackDefinition)
        ordered(.rollbackDefinition, .stopCurrentService)
        ordered(.stopCurrentService, .legacyCleanup)
        ordered(.legacyCleanup, .submitInstallJob)
        ordered(.submitInstallJob, .verifyAttributes)
        ordered(.verifyAttributes, .bootstrapKickstart)
        ordered(.bootstrapKickstart, .awaitReceipt)
        ordered(.awaitReceipt, .finishConfirmed)
        XCTAssertEqual(
            plan.innerSteps.map(\.kind),
            [.stageNewFiles, .replaceBinary, .replacePlist, .commitVersionFile])

        // 预检必须先于一切改动既有文件的命令（N1：旧件原封不动）。
        // 「helper version string mismatch」是预检四连查的末个且仅出现一次；候选只取
        // 触碰既有系统文件的命令（mktemp 工作目录的 cleanup 不属此列）。
        let script = plan.script
        let lastPreflight = script.firstRange(of: "helper version string mismatch")
        let firstMutation = [
            script.firstRange(of: "/bin/mkdir -p"),
            script.firstRange(of: "\"$LAUNCHCTL\" bootout"),
            script.firstRange(of: "/bin/rm -f \"$LEGACY_BIN\""),
            script.firstRange(of: "/bin/cp -f \"$BIN\""),
        ].compactMap(\.self).map(\.lowerBound).min()
        XCTAssertNotNil(lastPreflight)
        XCTAssertNotNil(firstMutation)
        if let lastPreflight, let firstMutation {
            XCTAssertLessThan(lastPreflight.lowerBound, firstMutation)
        }

        // 回滚函数定义必须先于首个回滚调用点（位置在备份之后、提交之前）。
        let rollbackDefinition = script.firstRange(of: "rollback() {")
        let firstRollbackCall = script.firstRange(of: "rollback \"")
        XCTAssertNotNil(rollbackDefinition)
        XCTAssertNotNil(firstRollbackCall)
        if let rollbackDefinition, let firstRollbackCall {
            XCTAssertLessThan(rollbackDefinition.lowerBound, firstRollbackCall.lowerBound)
        }

        // N4：回滚体重新 bootstrap 旧任务并 kickstart。
        let rollbackBody = try script[script.index(after: XCTUnwrap(rollbackDefinition?.lowerBound))...]
        XCTAssertTrue(rollbackBody.contains("\"$LAUNCHCTL\" bootstrap system \"$PLIST\""))
        XCTAssertTrue(rollbackBody.contains("\"$LAUNCHCTL\" kickstart \"system/$SERVICE\""))
    }

    func testPlanWithoutConfirmationSkipsReceiptHandshake() {
        var options = self.planOptions()
        options.confirmation = nil
        let plan = HelperInstallScript.plan(options)
        XCTAssertFalse(plan.steps.map(\.kind).contains(.awaitReceipt))
        XCTAssertTrue(plan.steps.map(\.kind).contains(.finishConfirmed))
        XCTAssertFalse(plan.script.contains("MARKER="))
        XCTAssertFalse(plan.script.contains("RECEIPT="))
    }

    // MARK: - 结局一：预检失败

    func testPreflightFailuresLeaveOldHelperUntouched() throws {
        // 三种预检失败形态：plist 非法（真实 plutil）、非 Mach-O（假 file 翻转）、版本串不符。
        for mode in ["plist", "macho", "version"] {
            let sandbox = try self.makeSandbox(
                installsOldHelper: true,
                sourcePlistPayload: mode == "plist" ? Data("not a plist".utf8) : self.validPlistPayload)
            var environment: [String: String] = [:]
            var options = sandbox.options
            if mode == "macho" {
                environment["CB_TEST_FILE_NOT_MACHO"] = "1"
            }
            if mode == "version" {
                options.expectedHelperVersion = "6"
            }
            let plan = HelperInstallScript.plan(options)
            let run = try self.runScript(plan.script, extraEnvironment: environment)

            XCTAssertEqual(run.exitCode, 1, mode)
            XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "aborted", mode)
            XCTAssertFalse(self.markerExists(sandbox), mode)
            XCTAssertFalse(self.receiptExists(sandbox), mode)
            try self.assertOldHelperIntact(sandbox, mode)
            XCTAssertEqual(self.launchctlCount(matching: ""), 0, "preflight must not touch launchd: \(mode)")
        }
    }

    // MARK: - 结局二：写入中断（提交点前）

    func testWriteInterruptionRollsBackOldHelper() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        // 内层作业 cat 读不到源二进制（权限回收）→ 写入中断。
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o000], ofItemAtPath: sandbox.sourceBinary.path)

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        try self.assertOldHelperIntact(sandbox, "write interruption")
        try self.assertNoResidue(sandbox)
        XCTAssertFalse(self.backupDirectoryExists(sandbox), "successful rollback cleans the backup")
        XCTAssertEqual(self.launchctlCount(matching: "submit -l"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "bootout system/\(self.service)"), 2)
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 1, "old task re-bootstrapped once")
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 1)
    }

    // MARK: - 结局三：提交（submit）失败后，回滚中旧任务 bootstrap 失败

    func testSubmitFailureWithFailingRollbackBootstrapMarksRollbackFailed() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: [
                "CB_TEST_SUBMIT_FAIL": "1",
                "CB_TEST_FAIL_BOOTSTRAP_FIRST_N": "1",
            ])

        XCTAssertEqual(run.exitCode, 3)
        let status = self.statusLines(sandbox.statusPath)
        XCTAssertEqual(status.first, "rollback-failed")
        XCTAssertEqual(status.count > 1 ? status[1] : "", self.backupDirectoryPath(sandbox))
        XCTAssertTrue(run.standardError.contains("backup retained at"), "error output keeps the backup path")
        XCTAssertTrue(self.backupDirectoryExists(sandbox), "rollback failure keeps the backup directory")
        try self.assertOldHelperIntact(sandbox, "restored before the failing bootstrap")
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 0)
    }

    // MARK: - 结局四：提交点后 bootstrap 失败

    func testPostCommitBootstrapFailureRollsBack() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: ["CB_TEST_FAIL_BOOTSTRAP_FIRST_N": "2"])

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        try self.assertOldHelperIntact(sandbox, "post-commit rollback")
        try self.assertNoResidue(sandbox)
        XCTAssertFalse(self.backupDirectoryExists(sandbox))
        // 两次正向尝试均失败＋回滚时旧任务重新 bootstrap 一次。
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 3)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 1, "old task kickstarted once")
        XCTAssertFalse(self.markerExists(sandbox))
    }

    func testPostCommitKickstartFailureRollsBack() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: ["CB_TEST_FAIL_KICKSTART_FIRST_N": "1"])

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        try self.assertOldHelperIntact(sandbox, "kickstart failure rollback")
        try self.assertNoResidue(sandbox)
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 2)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 2)
    }

    func testPostCommitAttributeVerificationFailureRollsBack() throws {
        // quarantine 清除校验失败（bootstrap 前）＝提交点之后失败，同样回滚。
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let fakeXattr = sandbox.toolsDirectory.appendingPathComponent("xattr")
        try """
        #!/bin/sh
        if [ "$1" = "-p" ]; then
            exit 0
        fi
        exit 0
        """.data(using: .utf8)?.write(to: fakeXattr)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeXattr.path)

        var options = sandbox.options
        options.xattrPath = fakeXattr.path
        let run = try self.runScript(HelperInstallScript.plan(options).script)

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        try self.assertOldHelperIntact(sandbox, "attribute verification rollback")
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 1, "rollback bootstrap only")
    }

    // MARK: - 结局五：新 Helper 不应答（不写回执）

    func testUnresponsiveNewHelperReceiptTimeoutRollsBack() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        // 不启动回执写手＝新 Helper 不应答；回执窗口收窄到 1 秒。
        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        XCTAssertTrue(self.markerExists(sandbox), "marker is written before waiting for the receipt")
        XCTAssertFalse(self.receiptExists(sandbox))
        try self.assertOldHelperIntact(sandbox, "receipt timeout rollback")
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 2, "forward + rollback")
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 2, "forward + rollback")
    }

    // MARK: - 结局六：回执内容不符

    func testMismatchedReceiptContentRollsBack() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let writer = try self.startReceiptWriter(sandbox, nonce: "WRONG-NONCE")
        defer {
            writer.terminate()
            writer.waitUntilExit()
        }

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        XCTAssertEqual(try self.fileData(sandbox.receiptPath), Data("WRONG-NONCE\n".utf8))
        try self.assertOldHelperIntact(sandbox, "mismatched receipt rollback")
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 2)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 2)
    }

    // MARK: - 结局七：回滚自身失败（回滚 kickstart 失败／备份恢复失败）

    func testRollbackKickstartFailureRetainsBackup() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        // 正向 kickstart 成功（第 1 次），回滚 kickstart 失败（第 2 次）。
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: ["CB_TEST_FAIL_KICKSTART_FIRST_N": "2"])

        XCTAssertEqual(run.exitCode, 3)
        let status = self.statusLines(sandbox.statusPath)
        XCTAssertEqual(status.first, "rollback-failed")
        XCTAssertEqual(status.count > 1 ? status[1] : "", self.backupDirectoryPath(sandbox))
        XCTAssertTrue(self.backupDirectoryExists(sandbox))
        try self.assertOldHelperIntact(sandbox, "restore succeeds before the failing kickstart")
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 2)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 2)
    }

    func testRollbackRestoreFailureKeepsExistingFiles() throws {
        // 假 launchctl 在 submit 时摧毁备份目录（合成注入），回滚恢复失败。
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: [
                "CB_TEST_SUBMIT_FAIL": "1",
                "CB_TEST_SABOTAGE_BACKUP": self.backupDirectoryPath(sandbox),
            ])

        XCTAssertEqual(run.exitCode, 3)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rollback-failed")
        try self.assertOldHelperIntact(sandbox, "restore failure leaves live files untouched")
    }

    // MARK: - 结局八：无旧件首装（成功＋失败不留半成品）

    func testFirstInstallWithoutOldFilesSucceeds() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: false)
        let writer = try self.startReceiptWriter(sandbox, nonce: XCTUnwrap(sandbox.options.confirmation?.nonce))
        defer {
            writer.terminate()
            writer.waitUntilExit()
        }

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 0)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "confirmed")
        try self.assertNewHelperInstalled(sandbox)
        XCTAssertEqual(self.launchctlCount(matching: "submit -l"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 1)
    }

    func testFirstInstallFailureLeavesNoResidue() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: false)
        let run = try self.runScript(
            HelperInstallScript.plan(sandbox.options).script,
            extraEnvironment: ["CB_TEST_FAIL_BOOTSTRAP_FIRST_N": "2"])

        XCTAssertEqual(run.exitCode, 2)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "rolled-back")
        XCTAssertFalse(FileManager.default.fileExists(atPath: self.helperBinaryPath(sandbox)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: self.helperPlistPath(sandbox)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: self.helperVersionPath(sandbox)))
        XCTAssertFalse(self.backupDirectoryExists(sandbox))
        XCTAssertFalse(self.markerExists(sandbox), "marker is written only after kickstart")
        try self.assertNoResidue(sandbox)
    }

    // MARK: - 升级成功主路径（真实工具）

    func testSuccessfulUpgradeWithReceiptConfirmed() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let writer = try self.startReceiptWriter(sandbox, nonce: XCTUnwrap(sandbox.options.confirmation?.nonce))
        defer {
            writer.terminate()
            writer.waitUntilExit()
        }

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 0)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "confirmed")
        try self.assertNewHelperInstalled(sandbox)
        XCTAssertTrue(self.markerExists(sandbox))
        XCTAssertEqual(try self.fileData(sandbox.receiptPath), Data("\(sandbox.options.confirmation!.nonce)\n".utf8))
        XCTAssertFalse(self.backupDirectoryExists(sandbox), "confirmed install cleans the backup")
        XCTAssertEqual(self.launchctlCount(matching: "submit -l"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "bootout system/\(self.service)"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "bootstrap system"), 1)
        XCTAssertEqual(self.launchctlCount(matching: "kickstart"), 1)
    }

    func testRealFileToolAcceptsMachOExecutable() throws {
        // 真实 /usr/bin/file 的集成核对：以测试可执行文件（真 Mach-O）为源件首装。
        // 注意 Bundle.main.executableURL 可能是符号链接（xctest driver），
        // copyItem 会复制链接本身，须先解析。
        guard let linkedExecutable = Bundle.main.executableURL,
              let executable = linkedExecutable.resolvingSymlinksInPath() as URL?,
              FileManager.default.isExecutableFile(atPath: executable.path)
        else { throw XCTSkip("test runner executable unavailable") }
        var sandbox = try self.makeSandbox(installsOldHelper: false)
        sandbox.options.filePath = "/usr/bin/file"
        try? FileManager.default.removeItem(at: sandbox.sourceBinary)
        try FileManager.default.copyItem(at: executable, to: sandbox.sourceBinary)
        let writer = try self.startReceiptWriter(sandbox, nonce: XCTUnwrap(sandbox.options.confirmation?.nonce))
        defer {
            writer.terminate()
            writer.waitUntilExit()
        }

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 0)
        XCTAssertEqual(try self.fileData(self.helperBinaryPath(sandbox)), try Data(contentsOf: executable))
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "confirmed")
    }

    // MARK: - 应用层（不执行脚本）

    func testMakeHelperInstallConfirmationCreatesPrivateDirectory() throws {
        let confirmation = try SystemProxyService.makeHelperInstallConfirmation()
        let directory = (confirmation.markerPath as NSString).deletingLastPathComponent
        defer { try? FileManager.default.removeItem(atPath: directory) }

        XCTAssertTrue(FileManager.default.fileExists(atPath: directory))
        let attributes = try FileManager.default.attributesOfItem(atPath: directory)
        XCTAssertEqual(
            (attributes[.posixPermissions] as? NSNumber)?.int16Value, 0o700,
            "confirmation directory must be owner-only")
        XCTAssertNotEqual(confirmation.markerPath, confirmation.receiptPath)
        XCTAssertNotEqual(confirmation.markerPath, confirmation.statusPath)
        XCTAssertNotEqual(confirmation.receiptPath, confirmation.statusPath)
        XCTAssertFalse(confirmation.nonce.isEmpty)
        XCTAssertTrue(confirmation.markerPath.contains("ClashBarHelperConfirm-"))
    }

    func testOutcomeForFailedInstallMapsStatusFile() throws {
        let statusURL = self.root.appendingPathComponent("status")
        try FileManager.default.createDirectory(
            at: self.root, withIntermediateDirectories: true)
        let failure = SystemProxyServiceError.helperInstallFailed("script error detail")

        try "confirmed\n".data(using: .utf8)?.write(to: statusURL)
        XCTAssertNil(SystemProxyService.outcomeForFailedInstall(
            error: failure, statusPath: statusURL.path))

        try "aborted\n".data(using: .utf8)?.write(to: statusURL)
        XCTAssertNil(SystemProxyService.outcomeForFailedInstall(
            error: failure, statusPath: statusURL.path))

        try "rolled-back\n".data(using: .utf8)?.write(to: statusURL)
        XCTAssertEqual(
            SystemProxyService.outcomeForFailedInstall(error: failure, statusPath: statusURL.path),
            .rolledBack(reason: "script error detail"))

        try "rollback-failed\n/Library/PrivilegedHelperTools/.clashbarx-helper-previous\n"
            .data(using: .utf8)?.write(to: statusURL)
        XCTAssertEqual(
            SystemProxyService.outcomeForFailedInstall(error: failure, statusPath: statusURL.path),
            .rollbackFailed(
                reason: "script error detail",
                backupDirectory: "/Library/PrivilegedHelperTools/.clashbarx-helper-previous"))

        try "garbage\n".data(using: .utf8)?.write(to: statusURL)
        XCTAssertNil(SystemProxyService.outcomeForFailedInstall(
            error: failure, statusPath: statusURL.path))

        XCTAssertNil(SystemProxyService.outcomeForFailedInstall(
            error: failure, statusPath: self.root.appendingPathComponent("missing").path))

        XCTAssertEqual(
            SystemProxyService.installFailureMessage(for: SystemProxyServiceError.helperStartTimedOut),
            SystemProxyServiceError.helperStartTimedOut.localizedDescription)
    }

    /// 评审 I5：脚本报成功但核对未通过——按状态文件判终局；不可读或与成功矛盾则抛错。
    func testOutcomeForUnverifiedInstallMapsStatusFile() throws {
        let statusURL = self.root.appendingPathComponent("status")
        try FileManager.default.createDirectory(
            at: self.root, withIntermediateDirectories: true)
        let unverifiedMessage = SystemProxyService.unverifiedHelperMessage

        try "rolled-back\n".data(using: .utf8)?.write(to: statusURL)
        XCTAssertEqual(
            try SystemProxyService.outcomeForUnverifiedInstall(statusPath: statusURL.path),
            .rolledBack(reason: unverifiedMessage))

        try "rollback-failed\n/Library/PrivilegedHelperTools/.clashbarx-helper-previous\n"
            .data(using: .utf8)?.write(to: statusURL)
        XCTAssertEqual(
            try SystemProxyService.outcomeForUnverifiedInstall(statusPath: statusURL.path),
            .rollbackFailed(
                reason: unverifiedMessage,
                backupDirectory: "/Library/PrivilegedHelperTools/.clashbarx-helper-previous"))

        for content in ["confirmed\n", "aborted\n", "garbage\n"] {
            try content.data(using: .utf8)?.write(to: statusURL)
            XCTAssertThrowsError(
                try SystemProxyService.outcomeForUnverifiedInstall(statusPath: statusURL.path),
                "unverifiable status must throw: \(content)")
        }
        XCTAssertThrowsError(
            try SystemProxyService.outcomeForUnverifiedInstall(
                statusPath: self.root.appendingPathComponent("missing").path))
    }

    /// 评审 I1 回归锁：孤儿清理的授权安装也必须走带提交确认的事务入口，
    /// 不得绕过握手直装（对齐 testSystemProxyToggleWiresHelperInstall 的源码扫描式）。
    func testOrphanCleanerInstallCarriesConfirmationHandshake() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Services/CoreOrphanCleaner.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        guard let cleanRange = text.range(of: "func cleanBeforeLaunch") else {
            return XCTFail("cleanBeforeLaunch not found")
        }
        let body = text[cleanRange.lowerBound...]
        XCTAssertTrue(
            body.contains("ConfirmedHelperInstaller("),
            "orphan cleaner must install through the confirmed installer")
        XCTAssertFalse(
            body.contains("ProxyHelperInstaller.installBundledHelper("),
            "orphan cleaner must not bypass the confirmation handshake")
    }

    /// 评审 C1：标记出现前的耗时不计入核对预算——授权弹窗上停留再久
    /// （时钟早已越过任何预算），标记随后出现仍照常核对并写回执。
    func testVerifierIgnoresElapsedTimeBeforeMarker() async throws {
        let confirmation = try self.makeVerifierConfirmation()
        let clock = TestClockBox(instant: ContinuousClock.now + .seconds(10000))
        let installer = ConfirmedHelperInstaller(
            probe: { true },
            authorizationPrompt: nil,
            now: { clock.instant })

        let verifier = Task { await installer.verifyNewHelperAndWriteReceipt(confirmation) }
        // 模拟慢授权：核对任务已在等待，标记迟到半秒才出现。
        try await Task.sleep(nanoseconds: 500_000_000)
        try "pending\n".data(using: .utf8)?.write(
            to: URL(fileURLWithPath: confirmation.markerPath))

        let verified = await verifier.value

        XCTAssertTrue(verified, "time spent waiting for the marker must not exhaust the budget")
        XCTAssertEqual(try self.fileData(confirmation.receiptPath), Data(confirmation.nonce.utf8))
    }

    /// 评审 C1：预算自标记出现起算（8 秒＜脚本回执窗口）——标记后探针耗时
    /// 超过预算即不再写回执（脚本此时已按 N4 回滚，不写虚假确认）。
    func testVerifierStopsWritingReceiptAfterPostMarkerBudget() async throws {
        let confirmation = try self.makeVerifierConfirmation()
        try "pending\n".data(using: .utf8)?.write(
            to: URL(fileURLWithPath: confirmation.markerPath))
        let clock = TestClockBox(instant: ContinuousClock.now)
        let installer = ConfirmedHelperInstaller(
            probe: {
                clock.advance(by: .seconds(9))
                return true
            },
            authorizationPrompt: nil,
            now: { clock.instant })

        let verified = await installer.verifyNewHelperAndWriteReceipt(confirmation)

        XCTAssertFalse(verified, "post-marker budget must expire before the receipt is written")
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: confirmation.receiptPath),
            "no receipt may be written after the script has already rolled back")
        // 两个常量的先后关系锁在同一表达式：脚本回执窗口取自真实默认值
        // （receiptWaitHalfSeconds 每档 0.5 秒），改脚本窗口而预算没跟上即红。
        let scriptReceiptWindowSeconds = HelperInstallScriptOptions(
            sourceBinaryPath: "", sourcePlistPath: "").receiptWaitHalfSeconds / 2
        XCTAssertLessThan(
            ConfirmedHelperInstaller.postMarkerBudgetSeconds, scriptReceiptWindowSeconds,
            "budget must stay inside the script's receipt window")
    }

    /// 评审补条 3：ping 回包 message 携带 helperVersion，比对一致才算确认
    /// （存活但版本不符、失败、空回包都不算）。
    func testHelperPingAcknowledgementRequiresVersionMatch() {
        let version = String(ProxyHelperConstants.helperVersion)
        XCTAssertTrue(HelperPing.acknowledgesCurrentVersion(success: true, message: version))
        XCTAssertTrue(HelperPing.acknowledgesCurrentVersion(
            success: true, message: " \(version)\n"))
        XCTAssertFalse(HelperPing.acknowledgesCurrentVersion(
            success: true, message: String(ProxyHelperConstants.helperVersion + 1)))
        XCTAssertFalse(HelperPing.acknowledgesCurrentVersion(success: true, message: "pong"))
        XCTAssertFalse(HelperPing.acknowledgesCurrentVersion(success: true, message: nil))
        XCTAssertFalse(HelperPing.acknowledgesCurrentVersion(success: false, message: version))
    }

    /// 评审补条 1：SIGKILL 留下的陈旧工作目录在下次安装 mktemp 之后被清理
    /// （命名形态匹配＋本进程属主＋排除本次目录），本次安装不受影响。
    func testStaleWorkDirectoriesAreCleaned() throws {
        let sandbox = try self.makeSandbox(installsOldHelper: true)
        let stale = self.jobTempDirectory.appendingPathComponent("clashbarx-helper.stale-previous")
        try FileManager.default.createDirectory(at: stale, withIntermediateDirectories: true)
        try Data("stale".utf8).write(to: stale.appendingPathComponent("inner.sh"))
        let writer = try self.startReceiptWriter(sandbox, nonce: XCTUnwrap(sandbox.options.confirmation?.nonce))
        defer {
            writer.terminate()
            writer.waitUntilExit()
        }

        let run = try self.runScript(HelperInstallScript.plan(sandbox.options).script)

        XCTAssertEqual(run.exitCode, 0)
        XCTAssertEqual(self.statusLines(sandbox.statusPath).first, "confirmed")
        try self.assertNewHelperInstalled(sandbox)
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: stale.path),
            "stale work directory must be cleaned by the next install")
    }

    private func makeVerifierConfirmation() throws -> HelperInstallConfirmation {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClashBarHelperVerifier-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return HelperInstallConfirmation(
            markerPath: directory.appendingPathComponent("pending-marker").path,
            receiptPath: directory.appendingPathComponent("receipt").path,
            statusPath: directory.appendingPathComponent("status").path,
            nonce: "VERIFIER-NONCE")
    }

    // MARK: - 沙箱装配

    private func planOptions() -> HelperInstallScriptOptions {
        var options = HelperInstallScriptOptions(
            sourceBinaryPath: "/tmp/src/com.clashbar.proxyhelper",
            sourcePlistPath: "/tmp/src/com.clashbar.proxyhelper.plist")
        options.jobWaitHalfSeconds = 2
        options.receiptWaitHalfSeconds = 2
        options.confirmation = HelperInstallConfirmation(
            markerPath: "/tmp/confirm/pending-marker",
            receiptPath: "/tmp/confirm/receipt",
            statusPath: "/tmp/confirm/status",
            nonce: "PLAN-NONCE")
        return options
    }

    private func makeSandbox(
        installsOldHelper: Bool,
        sourcePlistPayload: Data? = nil) throws -> Sandbox
    {
        let helperToolsDirectory = self.root.appendingPathComponent("PrivilegedHelperTools", isDirectory: true)
        let launchDaemonsDirectory = self.root.appendingPathComponent("LaunchDaemons", isDirectory: true)
        let sourcesDirectory = self.root.appendingPathComponent("sources", isDirectory: true)
        let toolsDirectory = self.root.appendingPathComponent("tools", isDirectory: true)
        let confirmDirectory = self.root.appendingPathComponent("confirm", isDirectory: true)
        let jobTempDirectory = self.jobTempDirectory
        for directory in [
            helperToolsDirectory,
            launchDaemonsDirectory,
            sourcesDirectory,
            toolsDirectory,
            confirmDirectory,
            jobTempDirectory,
        ] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        let sourceBinary = sourcesDirectory.appendingPathComponent("helper")
        try self.newBinaryPayload.write(to: sourceBinary)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: sourceBinary.path)

        let sourcePlist = sourcesDirectory.appendingPathComponent("helper.plist")
        try (sourcePlistPayload ?? self.validPlistPayload).write(to: sourcePlist)

        if installsOldHelper {
            // 旧版 Helper 夹具＝版本 7（上一发布版）：升级路径即真实的 7→8 事务安装。
            try self.oldBinaryPayload.write(to: helperToolsDirectory.appendingPathComponent(self.service))
            try self.oldPlistPayload.write(to: launchDaemonsDirectory.appendingPathComponent("\(self.service).plist"))
            try Data("7\n".utf8).write(to: helperToolsDirectory.appendingPathComponent("\(self.service).version"))
        }

        try self.writeFakeLaunchctl(toolsDirectory: toolsDirectory)
        try self.writeFakeChown(toolsDirectory: toolsDirectory)
        try self.writeFakeFile(toolsDirectory: toolsDirectory)
        // 沙箱内层作业以普通用户跑，cat 新建文件会被 macOS 自动打上 com.apple.provenance
        // 且 xattr -d 退 0 仍不清除（生产实证注释同款现象；生产 root／launchd 干净上下文
        // 无此问题）。属性校验的真实语义无法在沙箱复现，故默认用假 xattr（-p 报不存在），
        // 专项测试用 -p 恒成功的假件覆盖校验失败分支。
        try self.writeFakeXattr(toolsDirectory: toolsDirectory)

        let launchctlLogPath = toolsDirectory.appendingPathComponent("launchctl.log").path
        let markerPath = confirmDirectory.appendingPathComponent("pending-marker").path
        let receiptPath = confirmDirectory.appendingPathComponent("receipt").path
        let statusPath = confirmDirectory.appendingPathComponent("status").path

        var options = HelperInstallScriptOptions(
            sourceBinaryPath: sourceBinary.path,
            sourcePlistPath: sourcePlist.path)
        options.helperToolsDirectory = helperToolsDirectory.path
        options.launchDaemonsDirectory = launchDaemonsDirectory.path
        options.installJobTempDirectory = jobTempDirectory.path
        options.launchctlPath = toolsDirectory.appendingPathComponent("launchctl").path
        options.chownPath = toolsDirectory.appendingPathComponent("chown").path
        options.filePath = toolsDirectory.appendingPathComponent("file").path
        options.xattrPath = toolsDirectory.appendingPathComponent("xattr").path
        options.jobWaitHalfSeconds = 2
        options.receiptWaitHalfSeconds = 2
        options.confirmation = HelperInstallConfirmation(
            markerPath: markerPath,
            receiptPath: receiptPath,
            statusPath: statusPath,
            nonce: "TX-NONCE-1234")

        return Sandbox(
            helperToolsDirectory: helperToolsDirectory,
            launchDaemonsDirectory: launchDaemonsDirectory,
            sourceBinary: sourceBinary,
            sourcePlist: sourcePlist,
            toolsDirectory: toolsDirectory,
            confirmDirectory: confirmDirectory,
            launchctlLogPath: launchctlLogPath,
            markerPath: markerPath,
            receiptPath: receiptPath,
            statusPath: statusPath,
            options: options)
    }

    private func writeFakeLaunchctl(toolsDirectory: URL) throws {
        let script = """
        #!/bin/sh
        # 件N 沙箱假 launchctl：记录调用；按环境变量注入失败点。
        LOG='\(toolsDirectory.appendingPathComponent("launchctl.log").path)'
        COUNT_DIR='\(toolsDirectory.path)'
        echo "$*" >> "$LOG"
        case "$1" in
          submit)
            if [ -n "$CB_TEST_SABOTAGE_BACKUP" ]; then
                /bin/rm -rf "$CB_TEST_SABOTAGE_BACKUP"
            fi
            if [ -n "$CB_TEST_SUBMIT_FAIL" ]; then
                exit 1
            fi
            inner=''
            for argument in "$@"; do
                inner="$argument"
            done
            /bin/sh "$inner"
            exit $?
            ;;
          bootstrap)
            count_file="$COUNT_DIR/bootstrap.count"
            count=$(cat "$count_file" 2>/dev/null) || count=0
            count=$((count+1))
            echo "$count" > "$count_file"
            if [ -n "$CB_TEST_FAIL_BOOTSTRAP_FIRST_N" ] && [ "$count" -le "$CB_TEST_FAIL_BOOTSTRAP_FIRST_N" ]; then
                echo "fake launchctl: bootstrap failure #$count" >&2
                exit 1
            fi
            exit 0
            ;;
          kickstart)
            count_file="$COUNT_DIR/kickstart.count"
            count=$(cat "$count_file" 2>/dev/null) || count=0
            count=$((count+1))
            echo "$count" > "$count_file"
            if [ -n "$CB_TEST_FAIL_KICKSTART_FIRST_N" ] && [ "$count" -le "$CB_TEST_FAIL_KICKSTART_FIRST_N" ]; then
                echo "fake launchctl: kickstart failure #$count" >&2
                exit 1
            fi
            exit 0
            ;;
          *)
            exit 0
            ;;
        esac
        """
        let url = toolsDirectory.appendingPathComponent("launchctl")
        try script.data(using: .utf8)?.write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func writeFakeChown(toolsDirectory: URL) throws {
        let url = toolsDirectory.appendingPathComponent("chown")
        try "#!/bin/sh\nexit 0\n".data(using: .utf8)?.write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func writeFakeFile(toolsDirectory: URL) throws {
        let script = """
        #!/bin/sh
        # 件N 沙箱假 file：默认判 Mach-O，环境变量翻转。
        if [ -n "$CB_TEST_FILE_NOT_MACHO" ]; then
            echo "ASCII text"
            exit 0
        fi
        echo "Mach-O 64-bit executable arm64"
        exit 0
        """
        let url = toolsDirectory.appendingPathComponent("file")
        try script.data(using: .utf8)?.write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func writeFakeXattr(toolsDirectory: URL) throws {
        let script = """
        #!/bin/sh
        # 件N 沙箱假 xattr：见装配处注释——用户上下文新建文件自动带 provenance 且删不掉，
        # 生产 launchd 干净上下文无此问题；沙箱以假件表达「属性校验通过」。
        if [ "$1" = "-p" ]; then
            exit 1
        fi
        exit 0
        """
        let url = toolsDirectory.appendingPathComponent("xattr")
        try script.data(using: .utf8)?.write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    // MARK: - 执行与断言

    private func runScript(
        _ script: String,
        extraEnvironment: [String: String] = [:]) throws -> ScriptRun
    {
        let scriptURL = self.root.appendingPathComponent("install.sh")
        try script.data(using: .utf8)?.write(to: scriptURL)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [scriptURL.path]
        var environment = ProcessInfo.processInfo.environment
        for (key, value) in extraEnvironment {
            environment[key] = value
        }
        process.environment = environment
        let errorPipe = Pipe()
        let outputPipe = Pipe()
        process.standardError = errorPipe
        process.standardOutput = outputPipe
        try process.run()
        process.waitUntilExit()
        let standardError = String(
            data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        // C1：mktemp 工作目录在全部退出路径（成功／预检中止／回滚／回滚失败）都被
        // trap cleanup EXIT 清理——每次执行后统一断言。
        self.assertWorkDirectoryCleaned()
        return ScriptRun(exitCode: process.terminationStatus, standardError: standardError)
    }

    private var jobTempDirectory: URL {
        self.root.appendingPathComponent("var-tmp", isDirectory: true)
    }

    private func assertWorkDirectoryCleaned() {
        let entries = (try? FileManager.default.contentsOfDirectory(
            at: self.jobTempDirectory,
            includingPropertiesForKeys: nil)) ?? []
        let leftovers = entries.map(\.lastPathComponent).filter { $0.hasPrefix("clashbarx-helper.") }
        XCTAssertTrue(
            leftovers.isEmpty,
            "mktemp work directory must be cleaned on every exit path, found: \(leftovers)")
    }

    private func startReceiptWriter(_ sandbox: Sandbox, nonce: String) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c",
            "while [ ! -f '\(sandbox.markerPath)' ]; do /bin/sleep 0.02; done; /bin/echo '\(nonce)' > '\(sandbox.receiptPath)'",
        ]
        try process.run()
        return process
    }

    private func helperBinaryPath(_ sandbox: Sandbox) -> String {
        sandbox.helperToolsDirectory.appendingPathComponent(self.service).path
    }

    private func helperPlistPath(_ sandbox: Sandbox) -> String {
        sandbox.launchDaemonsDirectory.appendingPathComponent("\(self.service).plist").path
    }

    private func helperVersionPath(_ sandbox: Sandbox) -> String {
        sandbox.helperToolsDirectory.appendingPathComponent("\(self.service).version").path
    }

    private func backupDirectoryPath(_ sandbox: Sandbox) -> String {
        sandbox.helperToolsDirectory.appendingPathComponent(".clashbarx-helper-previous").path
    }

    private func backupDirectoryExists(_ sandbox: Sandbox) -> Bool {
        FileManager.default.fileExists(atPath: self.backupDirectoryPath(sandbox))
    }

    private func markerExists(_ sandbox: Sandbox) -> Bool {
        FileManager.default.fileExists(atPath: sandbox.markerPath)
    }

    private func receiptExists(_ sandbox: Sandbox) -> Bool {
        FileManager.default.fileExists(atPath: sandbox.receiptPath)
    }

    private func fileData(_ path: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: path))
    }

    private func statusLines(_ path: String) -> [String] {
        guard let raw = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        return raw.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private func launchctlCount(matching prefix: String) -> Int {
        guard let raw = try? String(contentsOfFile: self.launchctlLogPath, encoding: .utf8) else { return 0 }
        return raw.split(separator: "\n")
            .map(String.init)
            .filter { $0.hasPrefix(prefix) }
            .count
    }

    private var launchctlLogPath: String {
        self.root.appendingPathComponent("tools/launchctl.log").path
    }

    /// 旧三件套逐字节一致（回滚后旧 Helper 原样可用，版本保持旧版 7）。
    private func assertOldHelperIntact(_ sandbox: Sandbox, _ context: String) throws {
        XCTAssertEqual(try self.fileData(self.helperBinaryPath(sandbox)), self.oldBinaryPayload, context)
        XCTAssertEqual(try self.fileData(self.helperPlistPath(sandbox)), self.oldPlistPayload, context)
        XCTAssertEqual(try self.fileData(self.helperVersionPath(sandbox)), Data("7\n".utf8), context)
    }

    /// 新件完整（新二进制／plist 内容＝源件，版本文件＝helperVersion）。
    private func assertNewHelperInstalled(_ sandbox: Sandbox) throws {
        XCTAssertEqual(try self.fileData(self.helperBinaryPath(sandbox)), self.newBinaryPayload)
        XCTAssertEqual(try self.fileData(self.helperPlistPath(sandbox)), self.validPlistPayload)
        XCTAssertEqual(
            try String(data: self.fileData(self.helperVersionPath(sandbox)), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
            String(ProxyHelperConstants.helperVersion))
        try self.assertNoResidue(sandbox)
    }

    /// 无半成品：无 .new 暂存件、无备份暂存目录（工作目录清理由 runScript 统一断言）。
    private func assertNoResidue(_ sandbox: Sandbox) throws {
        XCTAssertFalse(FileManager.default.fileExists(atPath: "\(self.helperBinaryPath(sandbox)).new"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: "\(self.helperPlistPath(sandbox)).new"))
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: "\(self.backupDirectoryPath(sandbox)).staging"))
    }
}

/// 评审 C1：可拨动的注入时钟盒，供核对预算语义单测。
/// `@unchecked Sendable` 的正当性＝`instant` 的全部读写都经 `lock`（对齐 LockedFlag）。
private final class TestClockBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: ContinuousClock.Instant

    var instant: ContinuousClock.Instant {
        self.lock.withLock { self.stored }
    }

    func advance(by duration: Duration) {
        self.lock.withLock { self.stored = self.stored + duration }
    }

    init(instant: ContinuousClock.Instant) {
        self.stored = instant
    }
}
