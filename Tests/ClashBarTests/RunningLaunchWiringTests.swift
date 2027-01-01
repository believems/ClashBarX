import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 T01 接线（任务 A）：内核启动成功路径的运行态登记与收尾清理配对。
/// startCore 就绪后与 launchCore /rules 核验后登记（内容与提交内核的配置一致）；
/// reconcileCoreAfterFailedLaunch 与 teardownManagedCoreOnce 清运行态缓存处
/// 成对清登记。请求经 URLProtocol 桩驱动；不读写真实用户偏好与目录。
@MainActor
final class RunningLaunchWiringTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    /// 每用例独立环境：临时 home、路由桩、模型与选中配置。
    /// 启动链会写 selectedConfigKey／lastSuccessfulConfigPathKey／设置快照键——
    /// teardown 只清点状恢复本次新增或改动，不留下偏好污染。
    @discardableResult
    private func makeModel() throws -> (model: AppViewModel, configPath: String) {
        let (model, home, configPath) = try SelectionTestSupport.makeModel()
        self.home = home
        let defaults = UserDefaults.standard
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
        model.configService.selectConfig(URL(fileURLWithPath: configPath))
        model.selectedConfigName = URL(fileURLWithPath: configPath).lastPathComponent
        return (model, configPath)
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

    // MARK: - 启动成功登记（A.1）

    /// 冷启动（startCore）就绪后登记运行产物：源路径＝选中配置、原配置按路径（content nil）。
    func testStartCoreRegistersRunningLaunchAfterReadiness() async throws {
        let (model, configPath) = try self.makeModel()

        await model.startCore(trigger: .manual)

        let running = model.runningLaunch
        XCTAssertNotNil(running, "startCore 就绪后应登记运行产物")
        XCTAssertEqual(running?.sourcePath, configPath, "登记的源路径＝选中配置")
        XCTAssertEqual(running?.launch.path, configPath, "原配置按路径提交，登记 launch 同源")
        XCTAssertNil(running?.content, "非生成物按路径提交，记录 content 为 nil")
        XCTAssertNotNil(model.runningLaunchRecord.confirmed, "经登记入口写入")
    }

    /// 重启链（launchSelectedCore → launchCore）：停核单次段先清旧记录；就绪握手
    /// 超时走失败收尾时登记保持清空（测试环境 teardown 重建的客户端不经注入桩，
    /// 握手必然超时——M4：无法在桩内让该握手成功；登记的正向与核验失败分支由
    /// startCore 用例与件G 自启链用例
    /// （CoreCrashRecoveryTests.testCrashRecoveryRegistersRunningLaunchAfterReadiness /
    /// testCrashRecoveryDoesNotRegisterWhenProcessRulesVerificationFails，
    /// 同构登记调用）覆盖。
    func testLaunchSelectedCoreClearsStaleRecordAndStaysClearedWhenReadinessTimesOut() async throws {
        let (model, configPath) = try self.makeModel()
        // 种一个旧源的记录：重启收尾（teardownManagedCoreOnce）应先清掉它。
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil),
            sourcePath: configPath,
            content: nil)
        XCTAssertNotNil(model.runningLaunch)

        await model.launchSelectedCore(trigger: .restart)

        XCTAssertNil(model.runningLaunch, "停核段清旧记录后未确认就绪不得再登记旧产物")
    }

    // MARK: - 收尾清理配对（A.2）

    /// 停核单次段：清运行态缓存处成对清登记。
    func testTeardownManagedCoreOnceClearsRunningLaunch() async throws {
        let (model, configPath) = try self.makeModel()
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil),
            sourcePath: configPath,
            content: nil)
        XCTAssertNotNil(model.runningLaunch)

        await model.teardownManagedCoreOnce(reason: "test")

        XCTAssertNil(model.runningLaunch, "停核单次段必须成对清登记")
        XCTAssertNil(
            CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager).load(),
            "运行态缓存同被清除")
    }

    /// 启动失败收尾：清运行态缓存处成对清登记（件G 恢复意图保留时同样清——
    /// 恢复成功后由启动链重新登记，不沿用崩溃前旧产物）。
    func testReconcileAfterFailedLaunchClearsRunningLaunch() async throws {
        let (model, configPath) = try self.makeModel()
        model.registerManagedCoreSession(startStatus: .running(pid: 4321))
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil),
            sourcePath: configPath,
            content: nil)
        XCTAssertNotNil(model.runningLaunch)
        XCTAssertNotNil(model.managedCoreSession)

        await model.reconcileCoreAfterFailedLaunch(
            previousStatus: .stopped,
            previousAPIStatus: .unknown,
            keepsCrashRecoveryIntent: true)

        XCTAssertNil(model.runningLaunch, "启动失败收尾必须成对清登记")
        XCTAssertNil(
            CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager).load())
        XCTAssertNotNil(model.managedCoreSession, "件G 恢复意图登记保留（不在此清）")
    }
}
