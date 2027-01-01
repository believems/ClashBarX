import Foundation
import XCTest
@testable import ClashBar

final class WorkingDirectoryManagerTests: XCTestCase {
    func testUsesDotConfigAsPrimaryRoot() {
        let home = URL(fileURLWithPath: "/tmp/clashbar-home", isDirectory: true)
        let directory = WorkingDirectoryManager(homeDirectory: home)

        XCTAssertEqual(directory.rootDirectoryURL.path, "/tmp/clashbar-home/.config/clashbarx")
        XCTAssertEqual(directory.configDirectoryURL.path, "/tmp/clashbar-home/.config/clashbarx/config")
        // r4 C1：迁移源按「新 → 旧」排序，最新活跃数据先落盘，顺序不可重排。
        XCTAssertEqual(directory.legacyRootDirectoryURLs.map(\.path), [
            "/tmp/clashbar-home/.config/clashbar",
            "/tmp/clashbar-home/config/clashbar",
            "/tmp/clashbar-home/Library/Application Support/clashbar",
        ])
    }

    func testMigratesBothLegacyRootsWithoutOverwritingNewFiles() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        // r4 C1 场景：升级前活跃数据根（.config/clashbar）与两个更老的历史根并存。
        let activeRoot = directory.legacyRootDirectoryURLs[0]
        let previousRoot = directory.previousRootDirectoryURL
        let historicalRoot = directory.legacyRootDirectoryURL
        let newRoot = directory.rootDirectoryURL

        try FileManager.default.createDirectory(
            at: activeRoot.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: previousRoot.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: previousRoot.appendingPathComponent("logs"),
            withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: historicalRoot.appendingPathComponent("state"),
            withIntermediateDirectories: true)

        try Data("new".utf8).write(to: activeRoot.appendingPathComponent("config/Keep.yaml"), options: .atomic)
        try Data("previous".utf8).write(to: previousRoot.appendingPathComponent("config/Keep.yaml"), options: .atomic)
        try Data("from previous".utf8).write(
            to: previousRoot.appendingPathComponent("config/Previous.yaml"),
            options: .atomic)
        try Data("from history".utf8).write(
            to: historicalRoot.appendingPathComponent("state/history.json"),
            options: .atomic)
        try Data("nested".utf8).write(
            to: previousRoot.appendingPathComponent("logs/nested.log"),
            options: .atomic)

        try directory.bootstrapDirectories()

        // C1：同名文件保留活跃根（最新源）版本，旧快照不遮蔽。
        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: newRoot.appendingPathComponent("config/Keep.yaml")),
                as: UTF8.self),
            "new")
        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: newRoot.appendingPathComponent("config/Previous.yaml")),
                as: UTF8.self),
            "from previous")
        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: newRoot.appendingPathComponent("state/history.json")),
                as: UTF8.self),
            "from history")
        XCTAssertTrue(FileManager.default
            .fileExists(atPath: newRoot.appendingPathComponent("logs/nested.log").path))
        // r4 D1：merge 全部成功后三个源目录都 rename 为 .migrated.bak。
        for source in [activeRoot, previousRoot, historicalRoot] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: source.path + ".migrated.bak"))
            XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
        }
    }

    func testMigrationRetryReplacesStaleBackup() throws {
        // r4 M1：上次迁移后手动恢复源目录的场景——旧 .bak 已存在时 rename 重试不得抛错卡 bootstrap。
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        let retiredRoot = home.appendingPathComponent(".config/clashbar", isDirectory: true)
        let staleBackup = retiredRoot.path + ".migrated.bak"
        try FileManager.default.createDirectory(
            at: URL(fileURLWithPath: staleBackup).appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try Data("stale".utf8).write(
            to: URL(fileURLWithPath: staleBackup).appendingPathComponent("config/Old.yaml"),
            options: .atomic)
        try FileManager.default.createDirectory(
            at: retiredRoot.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try Data("fresh".utf8).write(to: retiredRoot.appendingPathComponent("config/New.yaml"), options: .atomic)

        try directory.bootstrapDirectories()

        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: URL(fileURLWithPath: staleBackup).appendingPathComponent("config/New.yaml")),
                as: UTF8.self),
            "fresh")
        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: directory.rootDirectoryURL.appendingPathComponent("config/New.yaml")),
                as: UTF8.self),
            "fresh")
    }

    func testMigrationResumesAfterPartialCopy() throws {
        // r4 I1：copy 中断遗留的 .partial 残留在重跑时被清掉重拷，目标文件完整。
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        let retiredRoot = home.appendingPathComponent(".config/clashbar", isDirectory: true)
        try FileManager.default.createDirectory(
            at: retiredRoot.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try Data("complete".utf8).write(to: retiredRoot.appendingPathComponent("config/A.yaml"), options: .atomic)

        try directory.bootstrapDirectories()
        // 模拟「copy 成功但 rename 前崩溃」：目标缺失、.partial 残留，且源已 rename（第二次启动的现场）。
        let newRoot = directory.rootDirectoryURL
        try FileManager.default.removeItem(at: newRoot.appendingPathComponent("config/A.yaml"))
        try Data("truncated".utf8).write(
            to: newRoot.appendingPathComponent("config/A.yaml.partial"),
            options: .atomic)
        let restoredSource = URL(fileURLWithPath: retiredRoot.path)
        try FileManager.default.createDirectory(
            at: restoredSource.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try Data("complete".utf8).write(to: restoredSource.appendingPathComponent("config/A.yaml"), options: .atomic)
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: retiredRoot.path + ".migrated.bak"))

        try directory.bootstrapDirectories()

        XCTAssertEqual(
            try String(
                decoding: Data(contentsOf: newRoot.appendingPathComponent("config/A.yaml")),
                as: UTF8.self),
            "complete")
        XCTAssertFalse(FileManager.default
            .fileExists(atPath: newRoot.appendingPathComponent("config/A.yaml.partial").path))
    }

    func testRepeatedBootstrapIsIdempotent() throws {
        // 场景 4：迁移完成后再跑 bootstrap——源已 rename，零空跑、不抛错。
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        let retiredRoot = home.appendingPathComponent(".config/clashbar", isDirectory: true)
        try FileManager.default.createDirectory(
            at: retiredRoot.appendingPathComponent("config"),
            withIntermediateDirectories: true)
        try Data("x".utf8).write(to: retiredRoot.appendingPathComponent("config/A.yaml"), options: .atomic)

        try directory.bootstrapDirectories()
        let migratedAt = try FileManager.default.attributesOfItem(
            atPath: directory.rootDirectoryURL.appendingPathComponent("config/A.yaml").path)[.modificationDate]
        try directory.bootstrapDirectories()
        let stillThere = try FileManager.default.attributesOfItem(
            atPath: directory.rootDirectoryURL.appendingPathComponent("config/A.yaml").path)[.modificationDate]

        XCTAssertEqual(migratedAt as? Date, stillThere as? Date)
    }

    func testBootstrapCreatesOwnerOnlyDirectories() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        try directory.bootstrapDirectories()

        for url in self.managedDirectoryURLs(directory) {
            XCTAssertEqual(try self.posixPermissions(at: url), 0o700)
        }
    }

    func testBootstrapTightensPreExistingLooseDirectories() throws {
        // 历史版本按默认权限 0755 建好的根目录与子目录，经 bootstrap 收敛为仅属主可访问。
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        for url in self.managedDirectoryURLs(directory) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }

        try directory.bootstrapDirectories()

        for url in self.managedDirectoryURLs(directory) {
            XCTAssertEqual(try self.posixPermissions(at: url), 0o700)
        }
    }

    func testRepeatedBootstrapKeepsDirectoryPermissionsStable() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-home-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let directory = WorkingDirectoryManager(homeDirectory: home)
        let urls = self.managedDirectoryURLs(directory)
        try directory.bootstrapDirectories()
        let firstPass = try urls.map { try self.posixPermissions(at: $0) }
        try directory.bootstrapDirectories()
        let secondPass = try urls.map { try self.posixPermissions(at: $0) }

        XCTAssertEqual(secondPass, firstPass)
        XCTAssertEqual(secondPass, Array(repeating: 0o700, count: urls.count))
    }

    func testMapsPersistedLegacyPathsToPrimaryRoot() {
        let home = URL(fileURLWithPath: "/tmp/clashbar-home", isDirectory: true)
        let directory = WorkingDirectoryManager(homeDirectory: home)
        let oldPath = directory.previousRootDirectoryURL
            .appendingPathComponent("config/Subscription.yaml")
        let retiredPrimaryPath = directory.legacyRootDirectoryURLs[0]
            .appendingPathComponent("state/runtime.yaml")

        XCTAssertEqual(
            directory.currentURL(forPersistedURL: oldPath).path,
            directory.rootDirectoryURL.appendingPathComponent("config/Subscription.yaml").path)
        XCTAssertEqual(
            directory.currentURL(forPersistedURL: retiredPrimaryPath).path,
            directory.rootDirectoryURL.appendingPathComponent("state/runtime.yaml").path)
        XCTAssertEqual(
            directory.currentURL(forPersistedURL: URL(fileURLWithPath: "/tmp/elsewhere.yaml")).path,
            "/tmp/elsewhere.yaml")
    }

    private func managedDirectoryURLs(_ directory: WorkingDirectoryManager) -> [URL] {
        [
            directory.rootDirectoryURL,
            directory.configDirectoryURL,
            directory.logsDirectoryURL,
            directory.stateDirectoryURL,
            directory.iconDirectoryURL,
            directory.coreDirectoryURL,
        ]
    }

    private func posixPermissions(at url: URL) throws -> Int? {
        try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
    }
}
