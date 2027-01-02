import XCTest
@testable import ClashBar

// MARK: - ServiceCheckEntryCodingTests

final class ServiceCheckEntryCodingTests: XCTestCase {
    func testEntryRoundTripEncoding() throws {
        let url = try XCTUnwrap(URL(string: "https://github.com"))
        let entry = ServiceCheckEntry(
            name: "GitHub",
            url: url,
            isEnabled: false)

        let data = try JSONEncoder().encode([entry])
        let decoded = try JSONDecoder().decode([ServiceCheckEntry].self, from: data)

        XCTAssertEqual(decoded, [entry])
    }

    func testDecodingCorruptDataThrows() {
        XCTAssertNil(try? JSONDecoder().decode([ServiceCheckEntry].self, from: Data("junk".utf8)))
    }

    func testValidationAcceptsHTTPAndHTTPS() {
        XCTAssertNotNil(ServiceCheckEntry.validated(name: "OA", urlString: "https://oa.example.com"))
        XCTAssertNotNil(ServiceCheckEntry.validated(name: "OA", urlString: "http://10.0.0.1:8080/"))
        XCTAssertEqual(
            ServiceCheckEntry.validated(name: " OA ", urlString: " https://oa.example.com ")?.name,
            "OA")
    }

    func testValidationRejectsInvalidInput() {
        XCTAssertNil(ServiceCheckEntry.validated(name: "", urlString: "https://example.com"))
        XCTAssertNil(ServiceCheckEntry.validated(name: "   ", urlString: "https://example.com"))
        XCTAssertNil(ServiceCheckEntry.validated(name: "OA", urlString: "ftp://example.com"))
        XCTAssertNil(ServiceCheckEntry.validated(name: "OA", urlString: "example.com"))
        XCTAssertNil(ServiceCheckEntry.validated(name: "OA", urlString: "https://"))
    }
}

// MARK: - ServiceCheckScheduleTests

final class ServiceCheckScheduleTests: XCTestCase {
    func testRefreshesImmediatelyWhenPanelOpens() {
        XCTAssertTrue(ServiceCheckSchedule.shouldRefresh(
            panelPresented: true, lastRefreshAt: nil, now: Date(), interval: 60))
    }

    func testRefreshesWhenIntervalElapsed() {
        let now = Date()
        XCTAssertTrue(ServiceCheckSchedule.shouldRefresh(
            panelPresented: true, lastRefreshAt: now.addingTimeInterval(-60), now: now, interval: 60))
    }

    func testDoesNotRefreshBeforeInterval() {
        let now = Date()
        XCTAssertFalse(ServiceCheckSchedule.shouldRefresh(
            panelPresented: true, lastRefreshAt: now.addingTimeInterval(-30), now: now, interval: 60))
    }

    func testNeverRefreshesWhenPanelClosed() {
        let now = Date()
        XCTAssertFalse(ServiceCheckSchedule.shouldRefresh(
            panelPresented: false, lastRefreshAt: nil, now: now, interval: 60))
        XCTAssertFalse(ServiceCheckSchedule.shouldRefresh(
            panelPresented: false, lastRefreshAt: now.addingTimeInterval(-120), now: now, interval: 60))
    }
}

// MARK: - ServiceCheckStoreTests

private final class MockServiceCheckProber: ServiceCheckProbing, @unchecked Sendable {
    private let lock = NSLock()
    private var outcomes: [URL: ServiceCheckStatus]
    private var probedURLsValue: [URL] = []

    init(outcomes: [URL: ServiceCheckStatus] = [:]) {
        self.outcomes = outcomes
    }

    var probedURLs: [URL] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.probedURLsValue
    }

    var probeCount: Int {
        self.probedURLs.count
    }

    func resetCounters() {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.probedURLsValue = []
    }

    func probe(url: URL) async -> ServiceCheckStatus {
        self.recordProbe(url)
    }

    /// 锁定临界区必须留在同步函数内（SDK 禁止 async 上下文直接 unlock），临界区内无 await。
    private func recordProbe(_ url: URL) -> ServiceCheckStatus {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.probedURLsValue.append(url)
        return self.outcomes[url] ?? .failed(message: "unexpected URL")
    }
}

final class ServiceCheckStoreTests: XCTestCase {
    private static let storageKey = "clashbar.service_checks.entries.v1"

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "ServiceCheckTests.\(UUID().uuidString)")!
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 30,
        _ condition: @MainActor () -> Bool) async -> Bool
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return condition()
    }

    private func makeURL(_ host: String) -> URL {
        URL(string: "https://\(host)")!
    }

    @MainActor
    func testEntriesPersistAcrossStoreInstances() throws {
        let defaults = self.makeDefaults()
        let entry = try XCTUnwrap(ServiceCheckEntry.validated(name: "GitHub", urlString: "https://github.com"))

        let first = ServiceCheckStore(prober: MockServiceCheckProber(), defaults: defaults)
        first.addEntry(entry)

        let second = ServiceCheckStore(prober: MockServiceCheckProber(), defaults: defaults)
        XCTAssertEqual(second.entries, [entry])
    }

    @MainActor
    func testCorruptedPersistedDataFallsBackToEmptyEntries() {
        let defaults = self.makeDefaults()
        defaults.set(Data("not-a-json".utf8), forKey: Self.storageKey)

        let store = ServiceCheckStore(prober: MockServiceCheckProber(), defaults: defaults)
        XCTAssertEqual(store.entries, [])
    }

    @MainActor
    func testProbeOutcomesUpdateStatuses() async {
        let okURL = self.makeURL("ok.example.com")
        let failedURL = self.makeURL("failed.example.com")
        let timeoutURL = self.makeURL("timeout.example.com")
        let prober = MockServiceCheckProber(outcomes: [
            okURL: .ok(latencyMs: 120),
            failedURL: .failed(message: "Connection refused"),
            timeoutURL: .failed(message: "Timeout"),
        ])
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())
        let okEntry = ServiceCheckEntry(name: "A", url: okURL)
        let failedEntry = ServiceCheckEntry(name: "B", url: failedURL)
        let timeoutEntry = ServiceCheckEntry(name: "C", url: timeoutURL)
        store.addEntry(okEntry)
        store.addEntry(failedEntry)
        store.addEntry(timeoutEntry)

        store.setPanelPresented(true)

        XCTAssertEqual(store.statusFor(okEntry.id), .pending)
        XCTAssertEqual(store.statusFor(failedEntry.id), .pending)

        let done = await self.waitUntil {
            store.statusFor(okEntry.id) == .ok(latencyMs: 120)
                && store.statusFor(failedEntry.id) == .failed(message: "Connection refused")
                && store.statusFor(timeoutEntry.id) == .failed(message: "Timeout")
        }
        XCTAssertTrue(done)
    }

    @MainActor
    func testDisabledEntryIsNotProbed() async {
        let enabledURL = self.makeURL("enabled.example.com")
        let disabledURL = self.makeURL("disabled.example.com")
        let prober = MockServiceCheckProber(outcomes: [enabledURL: .ok(latencyMs: 60)])
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())
        let enabledEntry = ServiceCheckEntry(name: "A", url: enabledURL)
        let disabledEntry = ServiceCheckEntry(name: "B", url: disabledURL, isEnabled: false)
        store.addEntry(enabledEntry)
        store.addEntry(disabledEntry)

        store.setPanelPresented(true)

        XCTAssertEqual(store.statusFor(disabledEntry.id), .disabled)
        let done = await self.waitUntil { prober.probeCount == 1 }
        XCTAssertTrue(done)
        XCTAssertEqual(prober.probedURLs, [enabledURL])
        XCTAssertEqual(store.statusFor(enabledEntry.id), .ok(latencyMs: 60))
    }

    @MainActor
    func testToggleEnabledResetsStatus() async {
        let url = self.makeURL("toggle.example.com")
        let prober = MockServiceCheckProber(outcomes: [url: .ok(latencyMs: 50)])
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())
        let entry = ServiceCheckEntry(name: "A", url: url)
        store.addEntry(entry)
        store.setPanelPresented(true)
        let probed = await self.waitUntil { store.statusFor(entry.id) == .ok(latencyMs: 50) }
        XCTAssertTrue(probed)

        store.toggleEnabled(id: entry.id)
        XCTAssertEqual(store.statusFor(entry.id), .disabled)

        prober.resetCounters()
        store.toggleEnabled(id: entry.id)
        XCTAssertEqual(store.statusFor(entry.id), .pending)
        let reProbed = await self.waitUntil { prober.probeCount == 1 }
        XCTAssertTrue(reProbed)
        XCTAssertEqual(store.statusFor(entry.id), .ok(latencyMs: 50))
    }

    @MainActor
    func testRemoveEntryClearsState() {
        let url = self.makeURL("removed.example.com")
        let prober = MockServiceCheckProber(outcomes: [url: .ok(latencyMs: 40)])
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())
        let entry = ServiceCheckEntry(name: "A", url: url)
        store.addEntry(entry)

        store.removeEntry(id: entry.id)

        XCTAssertEqual(store.entries, [])
        XCTAssertEqual(store.statusFor(entry.id), .pending)
        XCTAssertEqual(prober.probeCount, 0)
    }

    @MainActor
    func testPanelCloseStopsProbing() async {
        let url = self.makeURL("closed.example.com")
        let prober = MockServiceCheckProber()
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())
        store.addEntry(ServiceCheckEntry(name: "A", url: url))

        store.setPanelPresented(true)
        let probed = await self.waitUntil { prober.probeCount == 1 }
        XCTAssertTrue(probed)

        store.setPanelPresented(false)
        prober.resetCounters()

        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(prober.probeCount, 0)
    }

    @MainActor
    func testEntriesNotProbedWhilePanelClosed() async {
        let url = self.makeURL("closed-add.example.com")
        let prober = MockServiceCheckProber()
        let store = ServiceCheckStore(prober: prober, defaults: self.makeDefaults())

        store.addEntry(ServiceCheckEntry(name: "A", url: url))

        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(prober.probeCount, 0)
    }
}
