import CoreGraphics
import Foundation
import XCTest
@testable import ClashBar

// MARK: - InMemoryPanelLayoutStore

private final class InMemoryPanelLayoutStore: PanelLayoutMemoryStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    private(set) var saveCount = 0
    private(set) var loadCount = 0

    init(memory: PanelLayoutMemory? = nil) {
        if let memory {
            self.data = try? JSONEncoder().encode(memory)
        }
    }

    func load() -> Data? {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.loadCount += 1
        return self.data
    }

    func save(_ data: Data) {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.saveCount += 1
        self.data = data
    }
}

// MARK: - PanelLayoutMemoryTests

@MainActor
final class PanelLayoutMemoryTests: XCTestCase {
    private func makeSelfConsistentMemory(
        header: CGFloat,
        modeAndTab: CGFloat,
        footer: CGFloat,
        content: CGFloat,
        tab: RootTab = .proxy,
        maxPanelHeight: CGFloat = 640,
        minPanelHeight: CGFloat = 280) -> PanelLayoutMemory
    {
        let fixed = header + modeAndTab + footer
        let available = max(0, maxPanelHeight - fixed)
        let rawTotal = fixed + min(max(1, content), available)
        let total = PanelLayoutSizing.clampRequested(
            rawTotal,
            bounds: PanelLayoutBounds(minPanelHeight: minPanelHeight, maxPanelHeight: maxPanelHeight))

        var memory = PanelLayoutMemory()
        memory.header = header
        memory.modeAndTab = modeAndTab
        memory.footer = footer
        if tab.usesDynamicHeight {
            memory.tabContentHeight[tab.rawValue] = content
        }
        memory.tabPanelHeight[tab.rawValue] = total
        return memory
    }

    private func viewResolvedHeight(
        memory: PanelLayoutMemory,
        tab: RootTab,
        model: PopoverLayoutModel) -> CGFloat
    {
        let header = PanelLayoutSizing.effectiveHeight(measured: 0, remembered: memory.header)
        let modeAndTab = PanelLayoutSizing.effectiveHeight(measured: 0, remembered: memory.modeAndTab)
        let footer = PanelLayoutSizing.effectiveHeight(measured: 0, remembered: memory.footer)
        let content = PanelLayoutSizing.effectiveHeight(measured: 0, remembered: memory.contentHeight(for: tab))
        let fixed = header + modeAndTab + footer
        return PanelLayoutSizing.panelHeight(
            fixedSectionHeight: fixed,
            contentHeight: content,
            bounds: model.bounds,
            modelResolvedHeight: model.resolvedPanelHeight,
            hasResolved: header > 0 && modeAndTab > 0 && footer > 0 && content > 0)
    }

    func testEmptyStoreSeedsDefaultHeight() {
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore())
        XCTAssertEqual(model.resolvedPanelHeight, 320)
        XCTAssertEqual(model.memory.header, 0)
        XCTAssertEqual(model.rememberedContentHeight(for: .proxy), 0)
    }

    func testRoundTripPreservesComponentsAndTotals() {
        let memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480)
        let store = InMemoryPanelLayoutStore(memory: memory)
        let model = PopoverLayoutModel(memoryStore: store)
        XCTAssertEqual(model.memory, memory)
        XCTAssertEqual(model.resolvedPanelHeight, 614)
    }

    func testSchemaMismatchDropsEverything() {
        var memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480)
        memory.schemaVersion = PanelLayoutMemory.currentSchemaVersion + 1
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore(memory: memory))
        XCTAssertEqual(model.memory, PanelLayoutMemory())
        XCTAssertEqual(model.resolvedPanelHeight, 320)
    }

    func testInvalidValuesDroppedPerField() {
        var memory = PanelLayoutMemory()
        memory.header = .nan
        memory.modeAndTab = -5
        memory.footer = 30
        memory.tabContentHeight = ["proxy": CGFloat.infinity, "rules": 200]
        memory.tabPanelHeight = ["proxy": 0, "logs": 5000, "network": 400]

        let sanitized = memory.sanitized()
        XCTAssertEqual(sanitized.header, 0)
        XCTAssertEqual(sanitized.modeAndTab, 0)
        XCTAssertEqual(sanitized.footer, 30)
        XCTAssertEqual(sanitized.tabContentHeight, [:])
        XCTAssertEqual(sanitized.tabPanelHeight, ["network": 400])
    }

    func testUnknownTabKeysIgnored() {
        var memory = PanelLayoutMemory()
        memory.tabContentHeight = ["bogus": 300, "proxy": 400]
        memory.tabPanelHeight = ["bogus": 300, "rules": 500]
        let sanitized = memory.sanitized()
        XCTAssertEqual(sanitized.tabContentHeight, ["proxy": 400])
        XCTAssertEqual(sanitized.tabPanelHeight, ["rules": 500])
    }

    func testInitialTabSeedAndExplicitOverride() {
        let memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480, tab: .network)
        let store = InMemoryPanelLayoutStore(memory: memory)
        XCTAssertEqual(PopoverLayoutModel(initialTab: .network, memoryStore: store).resolvedPanelHeight, 614)
        XCTAssertEqual(PopoverLayoutModel(initialTab: .proxy, memoryStore: store).resolvedPanelHeight, 320)
        XCTAssertEqual(
            PopoverLayoutModel(initialTab: .network, preferredPanelHeight: 400, memoryStore: store).resolvedPanelHeight,
            400)
    }

    func testClampToMaximumAndMinimumAboveMaximum() {
        let memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480)
        let store = InMemoryPanelLayoutStore(memory: memory)
        XCTAssertEqual(PopoverLayoutModel(maxPanelHeight: 500, memoryStore: store).resolvedPanelHeight, 500)

        let model = PopoverLayoutModel(maxPanelHeight: 200, minPanelHeight: 280, memoryStore: store)
        XCTAssertEqual(model.resolvedPanelHeight, 200)
    }

    func testFirstFrameParityAcrossCombinations() {
        struct Case {
            let header: CGFloat
            let modeAndTab: CGFloat
            let footer: CGFloat
            let content: CGFloat
            let tab: RootTab
            let maxPanelHeight: CGFloat
        }

        let cases = [
            Case(header: 44, modeAndTab: 60, footer: 30, content: 480, tab: .proxy, maxPanelHeight: 640),
            Case(header: 44.4, modeAndTab: 60.2, footer: 30.1, content: 480.7, tab: .proxy, maxPanelHeight: 640),
            Case(header: 40, modeAndTab: 50, footer: 20, content: 60, tab: .proxy, maxPanelHeight: 640),
            Case(header: 44, modeAndTab: 60, footer: 30, content: 4000, tab: .proxy, maxPanelHeight: 640),
            Case(header: 44, modeAndTab: 60, footer: 30, content: 0, tab: .rules, maxPanelHeight: 640),
            Case(header: 44, modeAndTab: 60, footer: 30, content: 480, tab: .network, maxPanelHeight: 300),
            Case(header: 60, modeAndTab: 60, footer: 60, content: 480, tab: .proxy, maxPanelHeight: 100),
        ]

        for item in cases {
            let memory = self.makeSelfConsistentMemory(
                header: item.header,
                modeAndTab: item.modeAndTab,
                footer: item.footer,
                content: item.content,
                tab: item.tab,
                maxPanelHeight: item.maxPanelHeight)
            let model = PopoverLayoutModel(
                initialTab: item.tab,
                maxPanelHeight: item.maxPanelHeight,
                memoryStore: InMemoryPanelLayoutStore(memory: memory))
            XCTAssertEqual(
                self.viewResolvedHeight(memory: model.memory, tab: item.tab, model: model),
                model.resolvedPanelHeight,
                "parity broken for \(item)")
        }
    }

    func testFirstFrameParityWithoutMemory() {
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore())
        XCTAssertEqual(
            self.viewResolvedHeight(memory: model.memory, tab: .proxy, model: model),
            model.resolvedPanelHeight)
    }

    func testInconsistentMemoryDriftUnderOnePoint() {
        var memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480)
        memory.tabContentHeight[RootTab.proxy.rawValue] = 480.4
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore(memory: memory))
        let viewHeight = self.viewResolvedHeight(memory: model.memory, tab: .proxy, model: model)
        XCTAssertLessThanOrEqual(abs(viewHeight - model.resolvedPanelHeight), 1)
    }

    func testLegacyViewFormulaMismatchWitness() {
        let memory = self.makeSelfConsistentMemory(header: 40, modeAndTab: 50, footer: 20, content: 60)
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore(memory: memory))
        let fixed = memory.header + memory.modeAndTab + memory.footer
        let legacy = max(1, min(fixed + min(max(1, memory.contentHeight(for: .proxy)), 640 - fixed), 640))
        XCTAssertNotEqual(legacy, model.resolvedPanelHeight)
        XCTAssertEqual(model.resolvedPanelHeight, 280)
        XCTAssertEqual(
            self.viewResolvedHeight(memory: model.memory, tab: .proxy, model: model),
            model.resolvedPanelHeight)
    }

    func testScrollAreaFillsResolvedTotal() {
        let memory = self.makeSelfConsistentMemory(header: 40, modeAndTab: 50, footer: 20, content: 60)
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore(memory: memory))
        let fixed = memory.header + memory.modeAndTab + memory.footer
        let scroll = PanelLayoutSizing.scrollAreaHeight(
            resolvedPanelHeight: model.resolvedPanelHeight,
            fixedSectionHeight: fixed)
        XCTAssertEqual(fixed + scroll, model.resolvedPanelHeight)
        XCTAssertGreaterThan(scroll, memory.contentHeight(for: .proxy))
        XCTAssertEqual(PanelLayoutSizing.scrollAreaHeight(resolvedPanelHeight: 100, fixedSectionHeight: 180), 0)
    }

    func testEffectiveHeightFallback() {
        XCTAssertEqual(PanelLayoutSizing.effectiveHeight(measured: 120, remembered: 80), 120)
        XCTAssertEqual(PanelLayoutSizing.effectiveHeight(measured: 0, remembered: 80), 80)
        XCTAssertEqual(PanelLayoutSizing.effectiveHeight(measured: 0, remembered: 0), 0)
    }

    func testSeedUsesMemoryAndRecordsResolvedValue() {
        var memory = self.makeSelfConsistentMemory(header: 44, modeAndTab: 60, footer: 30, content: 480)
        memory.tabPanelHeight[RootTab.network.rawValue] = 420
        let model = PopoverLayoutModel(memoryStore: InMemoryPanelLayoutStore(memory: memory))
        XCTAssertEqual(model.resolvedPanelHeight, 614)

        model.seedPanelHeight(for: .network)
        XCTAssertEqual(model.resolvedPanelHeight, 420)
        XCTAssertEqual(model.memory.panelHeight(for: .network), 420)

        model.seedPanelHeight(for: .rules)
        XCTAssertEqual(model.resolvedPanelHeight, 420)
        XCTAssertEqual(model.memory.panelHeight(for: .rules), 420)
    }

    func testFlushSemantics() {
        let store = InMemoryPanelLayoutStore()
        let model = PopoverLayoutModel(memoryStore: store)
        XCTAssertEqual(store.saveCount, 0)

        model.recordFixedSection(.header, height: 44)
        model.recordFixedSection(.modeAndTab, height: 60)
        model.recordFixedSection(.footer, height: 30)
        model.recordTabContentHeight(480, for: .proxy)
        model.requestPanelHeight(614)
        model.recordResolvedPanelHeight(for: .proxy)
        XCTAssertEqual(store.saveCount, 0)

        model.flushMemory()
        XCTAssertEqual(store.saveCount, 1)
        model.flushMemory()
        XCTAssertEqual(store.saveCount, 2)

        let reloaded = PopoverLayoutModel(memoryStore: store)
        XCTAssertEqual(reloaded.memory.header, 44)
        XCTAssertEqual(reloaded.memory.contentHeight(for: .proxy), 480)
        XCTAssertEqual(reloaded.resolvedPanelHeight, 614)
    }

    func testRecordRejectsNonFiniteAndOversizedValues() {
        let store = InMemoryPanelLayoutStore()
        let model = PopoverLayoutModel(memoryStore: store)
        model.recordFixedSection(.header, height: .nan)
        model.recordFixedSection(.footer, height: .infinity)
        model.recordFixedSection(.modeAndTab, height: 5000)
        model.recordTabContentHeight(.nan, for: .proxy)
        model.recordTabContentHeight(200, for: .rules)
        XCTAssertEqual(model.memory, PanelLayoutMemory())

        model.flushMemory()
        XCTAssertEqual(store.saveCount, 1)
    }

    func testRequestAndUpdateThresholds() {
        let model = PopoverLayoutModel(preferredPanelHeight: 400, memoryStore: InMemoryPanelLayoutStore())
        model.requestPanelHeight(400.4)
        XCTAssertEqual(model.resolvedPanelHeight, 400)
        model.requestPanelHeight(401)
        XCTAssertEqual(model.resolvedPanelHeight, 401)

        model.updateMaximumPanelHeight(640.4)
        XCTAssertEqual(model.maxPanelHeight, 640)
        model.updateMaximumPanelHeight(500)
        XCTAssertEqual(model.maxPanelHeight, 500)
        XCTAssertEqual(model.resolvedPanelHeight, 401)
    }
}
