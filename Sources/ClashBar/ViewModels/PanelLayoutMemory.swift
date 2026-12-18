import CoreGraphics
import Foundation

enum PanelFixedSection: String, Codable, Sendable {
    case header
    case modeAndTab
    case footer
}

struct PanelLayoutMemory: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1
    static let maximumSaneHeight: CGFloat = 4096

    var schemaVersion: Int = PanelLayoutMemory.currentSchemaVersion
    var header: CGFloat = 0
    var modeAndTab: CGFloat = 0
    var footer: CGFloat = 0
    var tabContentHeight: [String: CGFloat] = [:]
    var tabPanelHeight: [String: CGFloat] = [:]

    func contentHeight(for tab: RootTab) -> CGFloat {
        self.tabContentHeight[tab.rawValue] ?? 0
    }

    func panelHeight(for tab: RootTab) -> CGFloat {
        self.tabPanelHeight[tab.rawValue] ?? 0
    }

    func sanitized() -> PanelLayoutMemory {
        guard self.schemaVersion == Self.currentSchemaVersion else { return PanelLayoutMemory() }

        var copy = self
        copy.header = Self.saneHeight(self.header)
        copy.modeAndTab = Self.saneHeight(self.modeAndTab)
        copy.footer = Self.saneHeight(self.footer)
        copy.tabContentHeight = Self.saneTabHeights(self.tabContentHeight) { $0.usesDynamicHeight }
        copy.tabPanelHeight = Self.saneTabHeights(self.tabPanelHeight) { _ in true }
        return copy
    }

    static func isSaneHeight(_ value: CGFloat) -> Bool {
        value.isFinite && value >= 1 && value <= self.maximumSaneHeight
    }

    private static func saneHeight(_ value: CGFloat) -> CGFloat {
        self.isSaneHeight(value) ? value : 0
    }

    private static func saneTabHeights(
        _ heights: [String: CGFloat],
        accepts: (RootTab) -> Bool) -> [String: CGFloat]
    {
        var result: [String: CGFloat] = [:]
        for (key, value) in heights {
            guard let tab = RootTab(rawValue: key), accepts(tab), Self.isSaneHeight(value) else { continue }
            result[key] = value
        }
        return result
    }
}

protocol PanelLayoutMemoryStoring: Sendable {
    func load() -> Data?
    func save(_ data: Data)
}

struct UserDefaultsPanelLayoutMemoryStore: PanelLayoutMemoryStoring {
    static let key = "clashbar.panel.layout.v1"

    func load() -> Data? {
        UserDefaults.standard.data(forKey: Self.key)
    }

    func save(_ data: Data) {
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
