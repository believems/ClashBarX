import CryptoKit
import Foundation
import XCTest
@testable import ClashBar

/// 件B 原语：文件身份检查（常规文件／属主／符号链接／内容指纹）、独占安装
/// （目标不存在才落位）、同卷 RENAME_SWAP 原子交换、版本比对决策。
/// 全部在临时目录内操作，不触碰 ~/.config/clashbarx。
final class CoreUpgradeServiceTests: XCTestCase {
    private var root: URL!
    private let service = CoreUpgradeService()

    override func setUpWithError() throws {
        self.root = FileManager.default.temporaryDirectory
            .appendingPathComponent("core-upgrade-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: self.root)
    }

    private func writeExecutable(_ name: String, content: String) throws -> URL {
        let url = self.root.appendingPathComponent(name, isDirectory: false)
        try Data(content.utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }

    // MARK: - File identity

    func testFileFactsCollectsRegularFileIdentity() throws {
        let binary = try self.writeExecutable("mihomo", content: "payload-A")

        let facts = self.service.fileFacts(at: binary)

        XCTAssertTrue(facts.exists)
        XCTAssertTrue(facts.isRegularFile)
        XCTAssertFalse(facts.isSymbolicLink)
        XCTAssertEqual(facts.sizeBytes, Int64("payload-A".utf8.count))
        XCTAssertEqual(facts.ownerUID, UInt32(getuid()))
        XCTAssertEqual(facts.contentSHA256, CoreUpgradeService.contentSHA256(atPath: binary.path))
    }

    func testFileFactsDetectsSymbolicLinkWithoutFollowing() throws {
        let binary = try self.writeExecutable("mihomo", content: "payload-A")
        let linkURL = self.root.appendingPathComponent("mihomo-link")
        try FileManager.default.createSymbolicLink(at: linkURL, withDestinationURL: binary)

        let facts = self.service.fileFacts(at: linkURL)

        XCTAssertTrue(facts.exists)
        XCTAssertTrue(facts.isSymbolicLink)
        XCTAssertFalse(facts.isRegularFile)
        XCTAssertNil(facts.contentSHA256, "符号链接不取内容摘要（身份不确定）")
    }

    func testFileFactsReportsMissingFile() {
        let facts = self.service.fileFacts(at: self.root.appendingPathComponent("absent"))

        XCTAssertFalse(facts.exists)
        XCTAssertNil(facts.digest)
    }

    func testValidateControllableFileRejectsSymbolicLinkAndWrongDigest() throws {
        let binary = try self.writeExecutable("mihomo", content: "payload-A")
        let facts = self.service.fileFacts(at: binary)

        try CoreUpgradeService.validateControllableFile(facts, expectedSHA256: facts.contentSHA256)

        XCTAssertThrowsError(try CoreUpgradeService.validateControllableFile(facts, expectedSHA256: "deadbeef")) {
            XCTAssertEqual(
                $0 as? CoreUpgradeFileError,
                .digestMismatch(path: binary.path, expected: "deadbeef", actual: facts.contentSHA256 ?? ""))
        }

        let linkURL = self.root.appendingPathComponent("mihomo-link")
        try FileManager.default.createSymbolicLink(at: linkURL, withDestinationURL: binary)
        let linkFacts = self.service.fileFacts(at: linkURL)
        XCTAssertThrowsError(try CoreUpgradeService.validateControllableFile(linkFacts, expectedSHA256: nil)) {
            XCTAssertEqual($0 as? CoreUpgradeFileError, .symbolicLink(path: linkURL.path))
        }
    }

    // MARK: - Exclusive install

    func testInstallExclusivelyPlacesFileOnlyWhenTargetMissing() throws {
        let staged = try self.writeExecutable("staged-mihomo", content: "payload-B")
        let target = self.root.appendingPathComponent("managed", isDirectory: false)

        let installed = try self.service.installExclusively(from: staged, to: target)

        XCTAssertEqual(installed.contentSHA256, CoreUpgradeServiceTests.sha256Hex(Data("payload-B".utf8)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.path), "落位后暂存侧路径应移除")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: target.path))
    }

    /// 并发放入文件（D3）：目标已存在时中止，绝不覆盖或交换。
    func testInstallExclusivelyRefusesExistingTarget() throws {
        let staged = try self.writeExecutable("staged-mihomo", content: "payload-B")
        let existing = try self.writeExecutable("managed", content: "user-placed")

        XCTAssertThrowsError(try self.service.installExclusively(from: staged, to: existing)) { error in
            XCTAssertEqual(error as? CoreUpgradeFileError, .targetAlreadyExists(path: existing.path))
        }
        XCTAssertEqual(
            try String(contentsOf: existing, encoding: .utf8), "user-placed",
            "并发放入的文件必须原样保留")
    }

    // MARK: - Atomic swap

    func testSwapFilesExchangesBothSides() throws {
        let staged = try self.writeExecutable("staged-mihomo", content: "new-binary")
        let target = try self.writeExecutable("managed", content: "old-binary")

        try self.service.swapFiles(at: staged, with: target)

        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "new-binary")
        XCTAssertEqual(try String(contentsOf: staged, encoding: .utf8), "old-binary", "旧核应交换到暂存侧")
    }

    /// 目标不存在时交换前身份检查即拒绝（不借交换创建目标）。
    func testSwapFilesRefusesMissingTarget() throws {
        let staged = try self.writeExecutable("staged-mihomo", content: "new-binary")
        let absent = self.root.appendingPathComponent("absent")

        XCTAssertThrowsError(try self.service.swapFiles(at: staged, with: absent)) { error in
            XCTAssertEqual(error as? CoreUpgradeFileError, .notFound(path: absent.path))
        }
    }

    // MARK: - Stage directory

    func testStageDirectoryIsFreshPrivateAndRemovable() throws {
        let controlRoot = self.root.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: controlRoot, withIntermediateDirectories: true)

        let stage = try self.service.makePrivateStageDirectory(beside: controlRoot)
        XCTAssertTrue(stage.lastPathComponent.hasPrefix("core-upgrade-stage-"))
        XCTAssertEqual(stage.deletingLastPathComponent(), self.root, "暂存目录与托管目录同级（同卷）")

        let second = try self.service.makePrivateStageDirectory(beside: controlRoot)
        XCTAssertNotEqual(stage, second, "每次独占新建，不复用已有目录")

        self.service.removeStageDirectory(stage)
        XCTAssertFalse(FileManager.default.fileExists(atPath: stage.path))

        let foreign = self.root.appendingPathComponent("core-upgrade-stage-fake", isDirectory: true)
        try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
        self.service.removeStageDirectory(foreign)
        XCTAssertTrue(FileManager.default.fileExists(atPath: foreign.path), "非本服务形态的目录不误删")
    }

    // MARK: - Version decision

    private func candidate(channel: CoreReleaseChannel, version: String) -> CoreReleaseCandidate {
        let tag = channel == .alpha ? CoreReleaseChannel.alphaReleaseTag : version
        return CoreReleaseCandidate(
            channel: channel, version: version, architecture: .arm64,
            downloadURL: URL(string: "https://github.com/MetaCubeX/mihomo/releases/download/\(tag)/a.gz")!,
            sha256: String(repeating: "1", count: 64))
    }

    /// 不可比（跨通道／无法解析）不显示「已是最新」。
    func testBackgroundCheckIncomparableDoesNotReportAlreadyCurrent() {
        let decision = CoreUpgradeService.decideUpgrade(
            candidate: self.candidate(channel: .stable, version: "v1.19.36"),
            runningVersion: "alpha-65f9593",
            trigger: .backgroundCheck)

        XCTAssertEqual(decision, .incomparable)
    }

    func testBackgroundCheckUsesVersionComparison() {
        let older = self.candidate(channel: .stable, version: "v1.19.34")
        let newer = self.candidate(channel: .stable, version: "v1.19.36")

        XCTAssertEqual(
            CoreUpgradeService.decideUpgrade(candidate: older, runningVersion: "v1.19.36", trigger: .backgroundCheck),
            .alreadyCurrent)
        XCTAssertEqual(
            CoreUpgradeService.decideUpgrade(candidate: newer, runningVersion: "v1.19.34", trigger: .backgroundCheck),
            .needsUpdate)
    }

    /// 同版本不同来源不被版本串拦截：显式触发时版本层面不做拦截，
    /// 由暂存后的内容比对裁决。
    func testUserInitiatedSameVersionIsNotBlockedByVersionString() {
        let sameVersion = self.candidate(channel: .stable, version: "v1.19.36")

        XCTAssertEqual(
            CoreUpgradeService.decideUpgrade(
                candidate: sameVersion,
                runningVersion: "v1.19.36",
                trigger: .userInitiated),
            .incomparable)

        // 同内容（自备内核与官方构建一致）＝已是最新。
        let digest = CoreUpgradeServiceTests.sha256Hex(Data("same".utf8))
        XCTAssertEqual(
            CoreUpgradeService.decideAfterStaging(stagedBinarySHA256: digest, currentManagedBinarySHA256: digest),
            .alreadyCurrent)
        // 同版本不同来源＝继续更新。
        let other = CoreUpgradeServiceTests.sha256Hex(Data("other".utf8))
        XCTAssertEqual(
            CoreUpgradeService.decideAfterStaging(stagedBinarySHA256: digest, currentManagedBinarySHA256: other),
            .needsUpdate)
    }

    private static func sha256Hex(_ data: Data) -> String {
        CryptoKit.SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
