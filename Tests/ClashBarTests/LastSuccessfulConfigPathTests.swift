import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// 内核升级后重启不再切换到其他配置文件：「上次成功配置」只记源配置路径
/// （升级提交不得把 state/runtime 合成产物路径落盘），启动恢复先按持久化所选
/// 恢复用户选择、持久化的上次成功无法匹配任何源配置时不得改变恢复结果。
/// 请求经 URLProtocol 桩驱动；不读写真实配置目录，用户偏好在 tearDown 中点状还原。
@MainActor
final class LastSuccessfulConfigPathTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    /// 每用例独立环境：临时 home、路由桩与模型。目录内重排为 `A-Smart.yaml`／
    /// `A.yaml`（前者排序在前，对应 BOSS 实证的 `-` 码位小于 `.`），并预置
    /// `state/runtime/runtime-process-A.yaml` 合成产物。
    @discardableResult
    private func makeModel() throws -> (model: AppViewModel, configPath: String, runtimeProductPath: String) {
        let (model, home, samplePath) = try SelectionTestSupport.makeModel()
        self.home = home
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: model.selectedConfigKey)
        defaults.removeObject(forKey: model.lastSuccessfulConfigPathKey)
        let previousPersistent = defaults.dictionaryRepresentation()
        self.addTeardownBlock {
            Self.restorePersistentDefaults(previousPersistent)
        }
        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            if method == "GET", path == "/version" {
                return .success((200, Data(#"{"version":"v1.19.34"}"#.utf8)))
            }
            if method == "GET", path == "/configs" {
                return .success((200, Data(#"{"mode":"rule","mixed-port":7890}"#.utf8)))
            }
            if method == "PATCH", path == "/configs" {
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                return .success((200, SelectionTestSupport.proxiesJSON([])))
            }
            if method == "GET", path == "/rules" {
                return .success((200, Data(#"{"rules":[]}"#.utf8)))
            }
            if method == "GET", path == "/connections" {
                return .success((200, SelectionTestSupport.connectionsJSON([])))
            }
            return .success((200, Data("{}".utf8)))
        }

        let yaml = try String(contentsOfFile: samplePath, encoding: .utf8)
        let configDirectory = model.workingDirectoryManager.configDirectoryURL
        let configPath = configDirectory.appendingPathComponent("A.yaml").path
        try yaml.write(to: URL(fileURLWithPath: configPath), atomically: true, encoding: .utf8)
        try yaml.write(
            to: configDirectory.appendingPathComponent("A-Smart.yaml"),
            atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: URL(fileURLWithPath: samplePath))
        let runtimeDirectory = model.workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("runtime", isDirectory: true)
        try FileManager.default.createDirectory(at: runtimeDirectory, withIntermediateDirectories: true)
        let runtimeProductPath = runtimeDirectory
            .appendingPathComponent("runtime-process-A.yaml").path
        try yaml.write(to: URL(fileURLWithPath: runtimeProductPath), atomically: true, encoding: .utf8)

        model.configService.selectConfig(URL(fileURLWithPath: configPath))
        model.selectedConfigName = "A.yaml"
        return (model, configPath, runtimeProductPath)
    }

    /// 点状恢复：删掉本次新增键、改回被改动的键（不整体覆盖）。
    private static func restorePersistentDefaults(_ snapshot: [String: Any]) {
        let current = UserDefaults.standard.dictionaryRepresentation()
        for key in current.keys where snapshot[key] == nil {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for (key, value) in snapshot {
            if let existing = current[key], String(describing: existing) != String(describing: value) {
                UserDefaults.standard.set(value, forKey: key)
            }
        }
    }

    // MARK: - A：上次成功配置只记源配置路径

    /// 升级提交路径的入参形态（state/runtime 合成产物路径）不得被记成「上次成功
    /// 配置」——落盘值必须回退到当前选中的源配置路径。
    func testCompleteCoreBootstrapPersistsSourceConfigPathNotRuntimeProduct() async throws {
        let (model, configPath, runtimeProductPath) = try self.makeModel()

        await model.completeCoreBootstrap(
            sourceConfigPath: runtimeProductPath,
            settingsOverlay: model.currentEditableSettingsSnapshot(),
            options: AppViewModel.CoreBootstrapOptions(
                overlaySyncingKey: "test-overlay",
                providerTrigger: .restart,
                refreshProxyGroupsAfterBootstrap: false,
                refreshSystemProxyBeforeOverlay: false,
                refreshSystemProxyAfterBootstrap: false,
                autoTestGroupLatencies: false))

        let persisted = UserDefaults.standard.string(forKey: model.lastSuccessfulConfigPathKey)
        XCTAssertEqual(
            persisted, configPath,
            "合成产物路径不得记成上次成功配置，应回退记当前选中源配置路径")
    }

    // MARK: - B：启动不抢先覆盖用户选择

    /// 持久化「上次成功」为运行态临时文件路径＋目录内 `A-Smart.yaml` 排在 `A.yaml`
    /// 前＋持久化所选为 `A.yaml` 时，启动恢复选择 `A.yaml`——兜底排序第一个
    /// 不得抢先写盘覆盖用户选择。
    func testRestoreKeepsPersistedSelectionWhenLastSuccessfulIsRuntimeProduct() throws {
        let (model, _, runtimeProductPath) = try self.makeModel()
        UserDefaults.standard.set("A.yaml", forKey: model.selectedConfigKey)
        UserDefaults.standard.set(runtimeProductPath, forKey: model.lastSuccessfulConfigPathKey)

        model.restoreSavedConfigDirectory()
        model.restoreLastSuccessfulConfigIfAvailable()

        XCTAssertEqual(
            model.configService.selectedConfig?.lastPathComponent, "A.yaml",
            "启动恢复应选择持久化的所选配置 A.yaml")
        XCTAssertEqual(
            UserDefaults.standard.string(forKey: model.selectedConfigKey), "A.yaml",
            "持久化所选键不得被排序第一个抢先覆盖")
    }

    // MARK: - C：兜底顺序测试锁

    /// 持久化「上次成功」与所选都不可解析（目录内无匹配）时才取排序第一个文件。
    func testRestoreFallsBackToFirstFileWhenNeitherPersistedSelectionNorLastSuccessfulResolves() throws {
        let (model, _, runtimeProductPath) = try self.makeModel()
        UserDefaults.standard.set("B-已删除.yaml", forKey: model.selectedConfigKey)
        UserDefaults.standard.set(runtimeProductPath, forKey: model.lastSuccessfulConfigPathKey)

        model.restoreSavedConfigDirectory()
        model.restoreLastSuccessfulConfigIfAvailable()

        XCTAssertEqual(
            model.configService.selectedConfig?.lastPathComponent, "A-Smart.yaml",
            "持久化所选与上次成功均不可解析时，兜底取排序第一个文件")
    }

    /// 正常路径（上次成功可解析到源配置）行为不变：仍按既有口径覆盖为上次成功配置。
    func testRestoreStillPrefersLastSuccessfulWhenItResolvesToSourceConfig() throws {
        let (model, configPath, _) = try self.makeModel()
        UserDefaults.standard.set("A-Smart.yaml", forKey: model.selectedConfigKey)
        UserDefaults.standard.set(configPath, forKey: model.lastSuccessfulConfigPathKey)

        model.restoreSavedConfigDirectory()
        model.restoreLastSuccessfulConfigIfAvailable()

        XCTAssertEqual(
            model.configService.selectedConfig?.lastPathComponent, "A.yaml",
            "上次成功可解析时应保持既有覆盖口径")
    }
}
