import Foundation
import XCTest
@testable import ClashBar

/// v1.4.0 件B：last-good 回滚三条数据安全护栏（字节不匹配拒绝／rejected 归档／symlink 逃逸防护）
/// 与 B7 导入校验分类（HTML 拒绝／JSON 探测／行级 key 匹配）。
final class ConfigRecoveryTests: XCTestCase {
    private func makeManager() throws -> (WorkingDirectoryManager, URL) {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-recovery-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let manager = WorkingDirectoryManager(homeDirectory: home)
        try manager.bootstrapDirectories()
        let configDir = manager.configDirectoryURL
        return (manager, configDir)
    }

    private func makeFile(_ dir: URL, name: String, content: Data) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try content.write(to: url, options: .atomic)
        return url
    }

    func testLocalConfigRevisionBlankDetection() {
        XCTAssertTrue(LocalConfigRevision(name: "a.yaml", data: Data()).isBlank)
        XCTAssertTrue(LocalConfigRevision(name: "a.yaml", data: Data(" \t\r\n ".utf8)).isBlank)
        XCTAssertFalse(LocalConfigRevision(name: "a.yaml", data: Data("proxies: []\n".utf8)).isBlank)
    }

    func testRestoreConfigRejectsChangedBytes() throws {
        let (manager, configDir) = try makeManager()
        defer { try? FileManager.default.removeItem(at: manager.rootDirectoryURL) }
        let file = try makeFile(configDir, name: "a.yaml", content: Data("changed by editor\n".utf8))
        XCTAssertThrowsError(try manager.restoreConfig(
            Data("last good\n".utf8),
            at: file,
            replacing: Data("original\n".utf8),
            archiveEdit: false))
        // 被拒后原文件字节不得被替换（保护用户未保存工作）。
        XCTAssertEqual(try Data(contentsOf: file), Data("changed by editor\n".utf8))
    }

    func testRestoreConfigArchivesRejectedEdit() throws {
        let (manager, configDir) = try makeManager()
        defer { try? FileManager.default.removeItem(at: manager.rootDirectoryURL) }
        let original = Data("original\n".utf8)
        let file = try makeFile(configDir, name: "a.yaml", content: original)
        let copy = try manager.restoreConfig(
            Data("last good\n".utf8),
            at: file,
            replacing: original,
            archiveEdit: true)
        XCTAssertEqual(try Data(contentsOf: file), Data("last good\n".utf8))
        let archived = try XCTUnwrap(copy)
        XCTAssertEqual(try Data(contentsOf: archived), original)
        XCTAssertTrue(archived.path.contains("rejected-"))
        XCTAssertTrue(archived.path.contains(manager.recoveryDirectory.path))
    }

    func testRestoreConfigRejectsSymlinkEscape() throws {
        let (manager, configDir) = try makeManager()
        defer { try? FileManager.default.removeItem(at: manager.rootDirectoryURL) }
        let outside = try makeFile(
            manager.rootDirectoryURL,
            name: "outside.yaml",
            content: Data("original\n".utf8))
        let link = configDir.appendingPathComponent("link.yaml")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        XCTAssertThrowsError(try manager.restoreConfig(
            Data("last good\n".utf8),
            at: link,
            replacing: Data("original\n".utf8),
            archiveEdit: false))
    }

    func testValidateImportRejectsHTMLErrorPage() throws {
        let service = ConfigImportService()
        let html = Data("<html><body>proxies: leaked into an error page</body></html>".utf8)
        XCTAssertThrowsError(try service.validateImport(html))
    }

    func testValidateImportAcceptsYAMLAndJSON() throws {
        let service = ConfigImportService()
        XCTAssertNoThrow(try service.validateImport(Data("proxies:\n  - name: a\n".utf8)))
        XCTAssertNoThrow(try service.validateImport(Data(#"{"proxies": []}"#.utf8)))
        XCTAssertThrowsError(try service.validateImport(Data("port: 7890\n".utf8)))
        XCTAssertThrowsError(try service.validateImport(Data()))
    }
}
