import Foundation
import SwiftUI

@MainActor
final class LogsViewModel: ObservableObject {
    @Published var selectedSources: Set<AppLogSource> = []
    @Published var selectedLevels: Set<LogLevelFilter> = []
    @Published var searchText: String = ""
    /// v1.5 件I：暂停刷新＝冻结当前显示的数据源快照（数据接收与存储照常），恢复后读取最新。
    @Published private(set) var isRefreshPaused = false
    @Published private(set) var visibleLogs: [AppErrorLogEntry] = []
    @Published private(set) var matchedCount: Int = 0

    private static let renderLimit = 120

    /// 暂停期间替代 Store 最新值的数据源；非暂停路径每次记录，供暂停瞬间冻结当前显示。
    private var lastIngestedLogs: [AppErrorLogEntry] = []
    private var frozenLogs: [AppErrorLogEntry]?

    init() {}

    func setRefreshPaused(_ paused: Bool) {
        guard self.isRefreshPaused != paused else { return }
        self.frozenLogs = paused ? self.lastIngestedLogs : nil
        self.isRefreshPaused = paused
    }

    /// 暂停期间给计数徽章的冻结总数；非暂停时返回 nil（由调用方读 Store 最新值）。
    var pausedDisplayTotalCount: Int? {
        guard self.isRefreshPaused else { return nil }
        return self.frozenLogs?.count
    }

    func toggleSource(_ source: AppLogSource) {
        self.toggleSelection(source, selection: &self.selectedSources)
    }

    func toggleLevel(_ level: LogLevelFilter) {
        self.toggleSelection(level, selection: &self.selectedLevels)
    }

    func updateVisibleLogs(
        from logs: [AppErrorLogEntry],
        searchTextContent: @escaping (AppErrorLogEntry) -> String,
        normalizedLevel: @escaping (String) -> String,
        levelFilter: @escaping (String) -> LogLevelFilter)
    {
        let source: [AppErrorLogEntry]
        if let frozen = self.frozenLogs {
            source = frozen
        } else {
            source = logs
            self.lastIngestedLogs = logs
        }
        let trimmedKeyword = self.searchText.trimmed
        let isShowingAllSources = self.selectedSources.isEmpty
        let isShowingAllLevels = self.selectedLevels.isEmpty
        let isShowingAll = trimmedKeyword.isEmpty && isShowingAllSources && isShowingAllLevels

        let matched: [AppErrorLogEntry] = if isShowingAll {
            source
        } else {
            source.filter { log in
                guard isShowingAllSources || self.selectedSources.contains(log.source),
                      trimmedKeyword.isEmpty || searchTextContent(log).localizedStandardContains(trimmedKeyword)
                else {
                    return false
                }
                return isShowingAllLevels || self.selectedLevels
                    .contains(levelFilter(normalizedLevel(log.level)))
            }
        }

        let nextLogs = Array(matched.prefix(Self.renderLimit))

        if self.matchedCount != matched.count {
            self.matchedCount = matched.count
        }
        guard nextLogs != self.visibleLogs else { return }
        self.visibleLogs = nextLogs
    }

    private func toggleSelection<Value: Hashable>(
        _ value: Value,
        selection: inout Set<Value>)
    {
        if selection.contains(value) {
            selection.remove(value)
        } else {
            selection.insert(value)
        }
    }
}
