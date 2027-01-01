import XCTest
@testable import ClashBar

/// v1.5 件I：连接页、日志页暂停刷新。暂停的实质是视图层冻结当前显示的数据源快照——
/// 数据接收与存储照常进行（各 refresh 路径仍会读到 Store 最新值），恢复后一次性显示最新。
/// 快照点放视图层 ViewModel：Store 保持纯数据容器不感知暂停，两页 ViewModel 各自独立实例。
@MainActor
final class TabRefreshPauseTests: XCTestCase {
    // MARK: - Connections

    private func makeConnections(_ ids: [String], network: String? = nil) -> [ConnectionSummary] {
        ids.map { id in
            ConnectionSummary(
                id: id,
                upload: nil,
                download: nil,
                start: nil,
                rule: nil,
                rulePayload: nil,
                chains: nil,
                metadata: network.map {
                    ConnectionMetadata(
                        network: $0,
                        sourceIP: nil,
                        destinationIP: nil,
                        host: nil)
                })
        }
    }

    private func updateConnections(_ viewModel: ConnectionsViewModel, _ connections: [ConnectionSummary]) {
        viewModel.updateVisibleConnections(
            from: connections,
            searchText: { _ in "" })
    }

    /// 暂停期间数据源照常推新，可见列表冻结不变。
    func testPauseFreezesVisibleConnectionsWhileSourceKeepsUpdating() {
        let viewModel = ConnectionsViewModel()
        self.updateConnections(viewModel, self.makeConnections(["a", "b"]))
        XCTAssertEqual(viewModel.visibleConnections.map(\.id), ["a", "b"])

        viewModel.setRefreshPaused(true)

        self.updateConnections(viewModel, self.makeConnections(["a", "b", "c"]))
        XCTAssertEqual(viewModel.visibleConnections.map(\.id), ["a", "b"])
    }

    /// 恢复后下一次读取直接显示最新数据。
    func testResumeShowsLatestConnections() {
        let viewModel = ConnectionsViewModel()
        self.updateConnections(viewModel, self.makeConnections(["a", "b"]))
        viewModel.setRefreshPaused(true)
        self.updateConnections(viewModel, self.makeConnections(["a", "b", "c"]))

        viewModel.setRefreshPaused(false)
        self.updateConnections(viewModel, self.makeConnections(["a", "b", "c", "d"]))

        XCTAssertEqual(viewModel.visibleConnections.map(\.id), ["a", "b", "c", "d"])
    }

    /// 暂停期间用户改过滤条件：过滤作用于冻结快照，不把 Store 新数据带进显示。
    func testPauseAppliesFilterChangesToFrozenSnapshotOnly() {
        let viewModel = ConnectionsViewModel()
        self.updateConnections(viewModel, self.makeConnections(["a", "b"], network: "tcp"))
        viewModel.setRefreshPaused(true)
        viewModel.transportFilter = .tcp

        self.updateConnections(viewModel, self.makeConnections(["c"], network: "tcp"))

        // 冻结快照的两个 tcp 连接保留；若无冻结，新到达的 "c" 会一同进入过滤结果。
        XCTAssertEqual(viewModel.visibleConnections.map(\.id), ["a", "b"])
    }

    /// 暂停在从未接收过数据时冻结空快照，恢复后读取最新。
    func testPauseBeforeAnyDataStillFreezesEmptySnapshot() {
        let viewModel = ConnectionsViewModel()
        viewModel.setRefreshPaused(true)

        self.updateConnections(viewModel, self.makeConnections(["a"]))

        XCTAssertEqual(viewModel.visibleConnections, [])

        viewModel.setRefreshPaused(false)
        self.updateConnections(viewModel, self.makeConnections(["a"]))
        XCTAssertEqual(viewModel.visibleConnections.map(\.id), ["a"])
    }

    // MARK: - Logs

    private func makeLogs(_ messages: [String]) -> [AppErrorLogEntry] {
        messages.map { message in
            AppErrorLogEntry(source: .clashbar, level: "info", message: message)
        }
    }

    private func updateLogs(_ viewModel: LogsViewModel, _ logs: [AppErrorLogEntry]) {
        viewModel.updateVisibleLogs(
            from: logs,
            searchTextContent: { $0.message },
            normalizedLevel: { raw in raw.uppercased() },
            levelFilter: { level in
                switch level {
                case "ERROR": .error
                case "WARNING": .warning
                default: .info
                }
            })
    }

    /// 暂停期间日志源照常推新，可见列表与匹配计数一起冻结。
    func testPauseFreezesVisibleLogsWhileSourceKeepsUpdating() {
        let viewModel = LogsViewModel()
        self.updateLogs(viewModel, self.makeLogs(["a", "b"]))
        XCTAssertEqual(viewModel.visibleLogs.map(\.message), ["a", "b"])
        XCTAssertEqual(viewModel.matchedCount, 2)

        viewModel.setRefreshPaused(true)

        self.updateLogs(viewModel, self.makeLogs(["a", "b", "c"]))
        XCTAssertEqual(viewModel.visibleLogs.map(\.message), ["a", "b"])
        XCTAssertEqual(viewModel.matchedCount, 2)
    }

    func testResumeShowsLatestLogs() {
        let viewModel = LogsViewModel()
        self.updateLogs(viewModel, self.makeLogs(["a", "b"]))
        viewModel.setRefreshPaused(true)
        self.updateLogs(viewModel, self.makeLogs(["a", "b", "c"]))

        viewModel.setRefreshPaused(false)
        self.updateLogs(viewModel, self.makeLogs(["a", "b", "c", "d"]))

        XCTAssertEqual(viewModel.visibleLogs.map(\.message), ["a", "b", "c", "d"])
        XCTAssertEqual(viewModel.matchedCount, 4)
    }

    // MARK: - 两页互不影响

    func testPauseStateIsIndependentAcrossPages() {
        let connectionsViewModel = ConnectionsViewModel()
        let logsViewModel = LogsViewModel()
        self.updateConnections(connectionsViewModel, self.makeConnections(["a", "b"]))
        self.updateLogs(logsViewModel, self.makeLogs(["a", "b"]))

        connectionsViewModel.setRefreshPaused(true)
        // 日志页照常刷新。
        self.updateLogs(logsViewModel, self.makeLogs(["a", "b", "c"]))
        XCTAssertEqual(logsViewModel.visibleLogs.count, 3)
        // 连接页冻结。
        self.updateConnections(connectionsViewModel, self.makeConnections(["a", "b", "c"]))
        XCTAssertEqual(connectionsViewModel.visibleConnections.count, 2)

        connectionsViewModel.setRefreshPaused(false)
        logsViewModel.setRefreshPaused(true)
        // 连接页恢复后照常刷新。
        self.updateConnections(connectionsViewModel, self.makeConnections(["a", "b", "c", "d"]))
        XCTAssertEqual(connectionsViewModel.visibleConnections.count, 4)
        // 日志页冻结。
        self.updateLogs(logsViewModel, self.makeLogs(["a", "b", "c", "d"]))
        XCTAssertEqual(logsViewModel.visibleLogs.count, 3)
    }
}
