import CoreGraphics
import SwiftUI

@MainActor
final class PopoverLayoutModel: ObservableObject {
    @Published private(set) var maxPanelHeight: CGFloat
    @Published private(set) var resolvedPanelHeight: CGFloat

    let minPanelHeight: CGFloat
    private(set) var memory: PanelLayoutMemory
    private var requestedPanelHeight: CGFloat
    private let memoryStore: PanelLayoutMemoryStoring

    var bounds: PanelLayoutBounds {
        PanelLayoutBounds(minPanelHeight: self.minPanelHeight, maxPanelHeight: self.maxPanelHeight)
    }

    init(
        initialTab: RootTab = .proxy,
        maxPanelHeight: CGFloat = 640,
        preferredPanelHeight: CGFloat? = nil,
        minPanelHeight: CGFloat = 280,
        memoryStore: PanelLayoutMemoryStoring = UserDefaultsPanelLayoutMemoryStore())
    {
        self.minPanelHeight = minPanelHeight
        self.maxPanelHeight = max(1, maxPanelHeight.rounded(.down))
        self.memoryStore = memoryStore
        self.memory = Self.loadMemory(from: memoryStore)
        let remembered = self.memory.panelHeight(for: initialTab)
        self.requestedPanelHeight = max(1, preferredPanelHeight ?? (remembered > 0 ? remembered : 320))
        self.resolvedPanelHeight = 1
        self.recalculateResolvedPanelHeight()
    }

    func requestPanelHeight(_ height: CGFloat) {
        let normalized = max(1, height)
        guard abs(self.requestedPanelHeight - normalized) > 0.5 else { return }

        self.requestedPanelHeight = normalized
        self.recalculateResolvedPanelHeight()
    }

    func updateMaximumPanelHeight(_ height: CGFloat) {
        let normalized = max(1, height.rounded(.down))
        guard abs(self.maxPanelHeight - normalized) > 0.5 else { return }

        self.maxPanelHeight = normalized
        self.recalculateResolvedPanelHeight()
    }

    func rememberedContentHeight(for tab: RootTab) -> CGFloat {
        self.memory.contentHeight(for: tab)
    }

    func recordFixedSection(_ kind: PanelFixedSection, height: CGFloat) {
        guard height.isFinite, height >= 0, height <= PanelLayoutMemory.maximumSaneHeight else { return }

        switch kind {
        case .header: self.memory.header = height
        case .modeAndTab: self.memory.modeAndTab = height
        case .footer: self.memory.footer = height
        }
    }

    func recordTabContentHeight(_ height: CGFloat, for tab: RootTab) {
        guard tab.usesDynamicHeight, PanelLayoutMemory.isSaneHeight(height) else { return }

        self.memory.tabContentHeight[tab.rawValue] = height
    }

    func recordResolvedPanelHeight(for tab: RootTab) {
        self.memory.tabPanelHeight[tab.rawValue] = self.resolvedPanelHeight
    }

    func seedPanelHeight(for tab: RootTab) {
        let remembered = self.memory.panelHeight(for: tab)
        self.requestPanelHeight(remembered > 0 ? remembered : self.resolvedPanelHeight)
        self.recordResolvedPanelHeight(for: tab)
    }

    func flushMemory() {
        guard let data = try? JSONEncoder().encode(self.memory) else { return }

        self.memoryStore.save(data)
    }

    private static func loadMemory(from store: PanelLayoutMemoryStoring) -> PanelLayoutMemory {
        guard let data = store.load(),
              let decoded = try? JSONDecoder().decode(PanelLayoutMemory.self, from: data)
        else { return PanelLayoutMemory() }

        return decoded.sanitized()
    }

    private func recalculateResolvedPanelHeight() {
        let resolved = PanelLayoutSizing.clampRequested(self.requestedPanelHeight, bounds: self.bounds)
        guard abs(self.resolvedPanelHeight - resolved) > 0.5 else { return }

        self.resolvedPanelHeight = resolved
    }
}
