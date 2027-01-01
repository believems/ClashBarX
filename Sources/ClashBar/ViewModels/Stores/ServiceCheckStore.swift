import AppKit
import Foundation

/// 服务行「复制测试网址」的反馈决策（纯函数，时间参数注入供测试）。
enum ServiceCheckCopyFeedback {
    /// 复制后图标显示对勾的时长。
    static let feedbackDuration: TimeInterval = 1.6

    /// 网址是本地存储值，与探测目标无关：复制动作不因远程目标而禁用。
    static func isCopyAvailable(isRemoteTarget: Bool) -> Bool { true }

    /// 复制后 `feedbackDuration` 内显示对勾提示「已复制」。
    static func isShowingCopiedMark(now: Date, copiedAt: Date?) -> Bool {
        guard let copiedAt else { return false }
        return now.timeIntervalSince(copiedAt) < self.feedbackDuration
    }

    /// 把条目的完整网址写入剪贴板。
    @MainActor
    static func copyURL(_ entry: ServiceCheckEntry, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(entry.url.absoluteString, forType: .string)
    }
}

/// 面板可见期间的刷新调度决策（纯函数，时间与间隔全部参数注入供测试）。
enum ServiceCheckSchedule {
    /// 面板已关或尚无刷新记录之外，仅在距上次刷新超过间隔时才需要再刷。
    static func shouldRefresh(
        panelPresented: Bool,
        lastRefreshAt: Date?,
        now: Date,
        interval: TimeInterval) -> Bool
    {
        guard panelPresented else { return false }
        guard let lastRefreshAt else { return true }
        return now.timeIntervalSince(lastRefreshAt) >= interval
    }
}

@MainActor
final class ServiceCheckStore: ObservableObject {
    private static let storageKey = "clashbar.service_checks.entries.v1"

    private let prober: any ServiceCheckProbing
    private let defaults: UserDefaults

    @Published var entries: [ServiceCheckEntry] = []
    @Published private(set) var statuses: [UUID: ServiceCheckStatus] = [:]

    private struct Probe {
        let generation: Int
        let task: Task<Void, Never>
    }

    private var refreshTimer: Task<Void, Never>?
    private var probes: [UUID: Probe] = [:]
    private var nextGeneration = 0
    private var isPanelPresented = false
    private var lastRefreshAt: Date?

    init(prober: any ServiceCheckProbing, defaults: UserDefaults = .standard) {
        self.prober = prober
        self.defaults = defaults
        self.entries = Self.loadEntries(from: defaults)
        for entry in self.entries where !entry.isEnabled {
            self.statuses[entry.id] = .disabled
        }
    }

    deinit {
        self.refreshTimer?.cancel()
        for probe in self.probes.values {
            probe.task.cancel()
        }
    }

    // MARK: - ServiceCheckStore + Entries

    func addEntry(_ entry: ServiceCheckEntry) {
        guard !self.entries.contains(where: { $0.id == entry.id }) else { return }
        self.entries.append(entry)
        self.statuses[entry.id] = entry.isEnabled ? .pending : .disabled
        self.persist()
        if self.isPanelPresented, entry.isEnabled {
            self.startProbe(for: entry)
        }
    }

    func updateEntry(_ entry: ServiceCheckEntry) {
        guard let index = self.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        self.cancelProbe(for: entry.id)
        self.entries[index] = entry
        self.statuses[entry.id] = entry.isEnabled ? .pending : .disabled
        self.persist()
        if self.isPanelPresented, entry.isEnabled {
            self.startProbe(for: entry)
        }
    }

    func removeEntry(id: UUID) {
        self.cancelProbe(for: id)
        self.statuses.removeValue(forKey: id)
        self.entries.removeAll { $0.id == id }
        self.persist()
    }

    func toggleEnabled(id: UUID) {
        guard let index = self.entries.firstIndex(where: { $0.id == id }) else { return }
        self.cancelProbe(for: id)
        self.entries[index].isEnabled.toggle()
        let isEnabled = self.entries[index].isEnabled
        self.statuses[id] = isEnabled ? .pending : .disabled
        self.persist()
        if self.isPanelPresented, isEnabled {
            self.startProbe(for: self.entries[index])
        }
    }

    func statusFor(_ id: UUID) -> ServiceCheckStatus {
        self.statuses[id] ?? .pending
    }

    // MARK: - ServiceCheckStore + PanelVisibility

    func setPanelPresented(_ presented: Bool) {
        guard self.isPanelPresented != presented else { return }
        self.isPanelPresented = presented
        if presented {
            self.startPeriodicRefresh()
        } else {
            self.stopPeriodicRefresh()
        }
    }

    private func startPeriodicRefresh() {
        self.stopPeriodicRefresh()
        self.refreshAll()
        self.refreshTimer = Task { [weak self] in
            let interval = UInt64(ServiceCheckConstants.refreshInterval * 1_000_000_000)
            while !Task.isCancelled {
                guard await (try? Task.sleep(nanoseconds: interval)) != nil else { return }
                self?.refreshIfDue()
            }
        }
    }

    private func stopPeriodicRefresh() {
        self.refreshTimer?.cancel()
        self.refreshTimer = nil
        self.nextGeneration += 1
        for probe in self.probes.values {
            probe.task.cancel()
        }
        self.probes.removeAll()
    }

    private func refreshIfDue() {
        guard ServiceCheckSchedule.shouldRefresh(
            panelPresented: self.isPanelPresented,
            lastRefreshAt: self.lastRefreshAt,
            now: Date(),
            interval: ServiceCheckConstants.refreshInterval)
        else { return }
        self.refreshAll()
    }

    private func refreshAll() {
        for entry in self.entries {
            if entry.isEnabled {
                self.startProbe(for: entry)
            } else {
                self.statuses[entry.id] = .disabled
            }
        }
        self.lastRefreshAt = Date()
    }

    private func startProbe(for entry: ServiceCheckEntry) {
        self.cancelProbe(for: entry.id)
        self.nextGeneration += 1
        let generation = self.nextGeneration
        self.statuses[entry.id] = .pending

        let prober = self.prober
        let task = Task { [weak self] in
            let status = await prober.probe(url: entry.url)
            guard let self, !Task.isCancelled,
                  self.isPanelPresented,
                  self.probes[entry.id]?.generation == generation,
                  self.entries.contains(where: { $0.id == entry.id })
            else { return }

            if self.statuses[entry.id] != status {
                self.statuses[entry.id] = status
            }
            self.probes[entry.id] = nil
        }
        self.probes[entry.id] = Probe(generation: generation, task: task)
    }

    private func cancelProbe(for id: UUID) {
        self.probes.removeValue(forKey: id)?.task.cancel()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(self.entries) else { return }
        self.defaults.set(data, forKey: Self.storageKey)
    }

    private static func loadEntries(from defaults: UserDefaults) -> [ServiceCheckEntry] {
        guard let data = defaults.data(forKey: storageKey),
              let entries = try? JSONDecoder().decode([ServiceCheckEntry].self, from: data)
        else { return [] }
        return entries
    }
}
