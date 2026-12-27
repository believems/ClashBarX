import Combine
import Foundation

@MainActor
final class ServiceStatusViewModel: ObservableObject {
    private static let maxConcurrentServices = 20

    @Published private(set) var services = ServiceEndpoint.builtIns
    @Published private(set) var results: [String: ServiceStatusRow] = [:]
    @Published private(set) var isRunning = false
    @Published private(set) var isCancelling = false
    @Published private(set) var lastCheckedAt: Date?
    @Published private(set) var lastRunCompleted = false
    @Published private(set) var routingVerificationFailed = false
    @Published var storageError: String?
    private let storageURL: URL
    private var storageReadFailed = false
    private var task: Task<Void, Never>?
    private var subscriptions: Set<AnyCancellable> = []
    private var localRoutingInputs: RoutingInputs?
    private var routingFingerprint: ServiceRoutingFingerprint?

    init(storageURL: URL) {
        self.storageURL = storageURL
        do {
            guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
            let saved = try JSONDecoder().decode([ServiceEndpoint].self, from: Data(contentsOf: storageURL))
            var identifiers = Set(services.map(\.id))
            for service in saved {
                guard !service.id.hasPrefix("builtin."), !service.isRuleOwned, !service.id.isEmpty,
                      identifiers.insert(service.id).inserted,
                      !service.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      service.name.count <= 80, ServiceEndpoint.validatedURL(service.url) != nil
                else {
                    throw CocoaError(.fileReadCorruptFile)
                }
            }
            self.services += saved
        } catch {
            self.storageReadFailed = true
            self.storageError = "无法读取已保存的服务；请检查本地文件。 / Cannot read saved services. \(error.localizedDescription)"
        }
    }

    /// Task.cancel 线程安全，无需 isolated deinit（后者在非主线程释放时会触发
    /// Swift 运行时 trap（signal 6），并在并行测试 worker 崩溃后导致调度死锁）。
    deinit { task?.cancel() }

    var hasStaleResults: Bool { self.results.values.contains { $0.current.isStale || $0.direct.isStale } }
    var activeServiceCount: Int {
        self.results.values.count { $0.current.state == .checking || $0.direct.state == .checking }
    }

    var completedCount: Int {
        self.services.filter { service in
            guard let row = results[service.id] else { return false }
            return ServiceProbeKind.allCases.allSatisfy { ![.pending, .checking, .cancelled].contains(row[$0].state) }
        }.count
    }

    func syncRules(_ rules: [CustomRuleChange]) {
        let previous = self.services.filter(\.isRuleOwned)
        var identifiers: Set<String> = []
        let synced = rules.compactMap(ServiceEndpoint.fromRule).filter { identifiers.insert($0.id).inserted }
        guard synced != previous else { return }

        let urls = Dictionary(uniqueKeysWithValues: synced.map { ($0.id, $0.url) })
        for service in previous where urls[service.id] != service.url {
            results[service.id] = nil
        }
        self.cancel()
        self.services = self.services.filter { !$0.isRuleOwned } + synced
        self.lastRunCompleted = false
    }

    func add(name: String, url: String) throws {
        guard !self.isRunning else { return }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 80,
              !name.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              let validated = ServiceEndpoint.validatedURL(url)
        else { throw CocoaError(.validationMissingMandatoryProperty) }
        let service = ServiceEndpoint(id: UUID().uuidString, name: name, url: validated.absoluteString)
        let updated = self.services.filter { !$0.isRuleOwned } + [service] + self.services.filter(\.isRuleOwned)
        try self.persist(updated)
        self.services = updated
        self.lastRunCompleted = false
    }

    func delete(_ service: ServiceEndpoint) {
        guard service.canDelete else { return }
        let updated = self.services.filter { $0.id != service.id }
        do {
            try self.persist(updated)
            self.services = updated
            self.results[service.id] = nil
        } catch {
            self.storageError = "未能删除服务，请检查本地文件权限后重试。 / Could not delete the service. \(error.localizedDescription)"
        }
    }

    private func persist(_ services: [ServiceEndpoint]) throws {
        guard !self.storageReadFailed else { throw CocoaError(.fileReadCorruptFile) }
        try FileManager.default.createDirectory(
            at: self.storageURL.deletingLastPathComponent(),
            withIntermediateDirectories: true)
        try JSONEncoder().encode(services.filter(\.canDelete)).write(to: self.storageURL, options: .atomic)
        self.storageError = nil
    }

    func start(checker: any ServiceStatusChecking, routingClient: (any MihomoAPITransporting)? = nil) {
        guard self.task == nil else { return }
        let snapshot = self.services
        self.results = Dictionary(uniqueKeysWithValues: snapshot.map { ($0.id, ServiceStatusRow()) })
        self.isRunning = true
        self.isCancelling = false
        self.lastRunCompleted = false
        self.routingVerificationFailed = false
        self.task = Task { [weak self] in
            guard let self else { await checker.close(); return }
            do {
                let baseline: ServiceRoutingFingerprint?
                if let routingClient {
                    // Establish a fresh baseline before making any requests.
                    do {
                        baseline = try await ServiceRoutingFingerprint.load(client: routingClient)
                        self.routingFingerprint = baseline
                    } catch {
                        try Task.checkCancellation()
                        baseline = nil
                        self.routingFingerprint = nil
                        self.routingVerificationFailed = true
                    }
                } else { baseline = nil }
                try await checker.prepare()
                try await withThrowingTaskGroup(of: Void.self) { group in
                    var inFlight = 0
                    for service in snapshot {
                        if inFlight == Self.maxConcurrentServices {
                            _ = try await group.next()
                            inFlight -= 1
                        }
                        try Task.checkCancellation()
                        guard self.results[service.id] != nil else { continue }
                        group.addTask {
                            try await self.checkService(service, using: checker)
                        }
                        inFlight += 1
                    }
                    for try await _ in group {}
                }
                if let routingClient {
                    let final = try await ServiceRoutingFingerprint.load(client: routingClient)
                    if let baseline {
                        if final != baseline { self.invalidate() }
                    } else {
                        self.invalidate(cannotVerifyRouting: true)
                    }
                }
                try Task.checkCancellation()
                self.lastRunCompleted = true
            } catch {
                if Task.isCancelled {
                    self.markUnfinished(as: .cancelled)
                } else {
                    self.markUnfinished(as: .unavailable, detail: error.localizedDescription)
                    // A failed final snapshot cannot certify old routes as current.
                    self.markResultsStale()
                    self.routingVerificationFailed = true
                }
            }
            await checker.close()
            self.isRunning = false
            self.isCancelling = false
            self.task = nil
        }
    }

    private func checkService(_ service: ServiceEndpoint, using checker: any ServiceStatusChecking) async throws {
        try Task.checkCancellation()
        guard self.results[service.id] != nil else { return }
        let checking = ServiceProbeResult(state: .checking)
        self.results[service.id] = ServiceStatusRow(current: checking, direct: checking)
        try await withThrowingTaskGroup(of: (ServiceProbeKind, ServiceProbeResult).self) { group in
            for kind in ServiceProbeKind.allCases {
                group.addTask { try await (kind, checker.measure(service, kind: kind)) }
            }
            for try await (kind, result) in group {
                try Task.checkCancellation()
                guard self.results[service.id] != nil else { continue }
                self.results[service.id]?[kind] = result
                self.lastCheckedAt = result.checkedAt ?? self.lastCheckedAt
            }
        }
    }

    func cancel() {
        guard self.task != nil else { return }
        self.isCancelling = true
        self.task?.cancel()
        self.markUnfinished(as: .cancelled)
    }

    func invalidate(cannotVerifyRouting: Bool = false) {
        self.cancel()
        self.markResultsStale()
        self.routingVerificationFailed = cannotVerifyRouting
        self.lastRunCompleted = false
    }

    private func markResultsStale() {
        for id in Array(self.results.keys) {
            for kind in ServiceProbeKind.allCases where self.results[id]?[kind].checkedAt != nil {
                results[id]?[kind].isStale = true
            }
        }
    }

    private func markUnfinished(as state: ServiceProbeState, detail: String? = nil) {
        for id in Array(self.results.keys) {
            for kind in ServiceProbeKind.allCases {
                if let existing = results[id]?[kind], [.pending, .checking].contains(existing.state) {
                    self.results[id]?[kind] = ServiceProbeResult(state: state, detail: detail)
                }
            }
        }
    }

    func acceptRoutingFingerprint(_ fingerprint: ServiceRoutingFingerprint) {
        if let previous = routingFingerprint, previous != fingerprint { self.invalidate() }
        self.routingFingerprint = fingerprint
    }

    func monitor(client: any MihomoAPITransporting) async {
        while !Task.isCancelled {
            do {
                let fingerprint = try await ServiceRoutingFingerprint.load(client: client)
                try Task.checkCancellation()
                self.acceptRoutingFingerprint(fingerprint)
                try await Task.sleep(for: .seconds(2))
            } catch {
                guard !Task.isCancelled else { return }
                // API failure does not make the independent DIRECT request
                // invalid. Let measurements finish, but do not certify them
                // against a routing snapshot we cannot read.
                self.markResultsStale()
                self.routingVerificationFailed = true
                self.lastRunCompleted = false
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
        }
    }

    /// Keep invalidation alive when another dashboard page is selected. These
    /// app inputs complement live core snapshots; no selected node is used as
    /// evidence of the route taken by a request.
    func observe(app: AppViewModel) {
        guard self.subscriptions.isEmpty else { return }
        self.localRoutingInputs = Self.routingInputs(app)
        let changed: () -> Void = { [weak self, weak app] in
            Task { @MainActor [weak self, weak app] in
                guard let self, let app else { return }
                let inputs = Self.routingInputs(app)
                if self.localRoutingInputs != inputs { self.invalidate(); self.localRoutingInputs = inputs }
            }
        }
        app.objectWillChange.sink { changed() }.store(in: &self.subscriptions)
        app.proxyStore.objectWillChange.sink { changed() }.store(in: &self.subscriptions)
        app.remoteMachineStore.objectWillChange.sink { changed() }.store(in: &self.subscriptions)
    }

    private struct RoutingInputs: Equatable {
        let mode: String
        let config: String
        let controller: String
        let secret: String?
        let remote: Bool
        let running: Bool
        let tun: Bool
        let network: NetworkReachabilityStatus
        let effective: EffectiveConfigRecord?
        let configSignatures: [String: ConfigFileSignature]
        let selections: [String]
    }

    private static func routingInputs(_ app: AppViewModel) -> RoutingInputs {
        RoutingInputs(
            mode: app.currentMode.rawValue,
            config: app.selectedConfigName,
            controller: app.controller,
            secret: app.controllerSecret,
            remote: app.isRemoteTarget,
            running: app.isRuntimeRunning,
            tun: app.isTunEnabled,
            network: app.networkReachabilityStatus,
            effective: try? app.effectiveConfigTransaction.currentRecord(),
            configSignatures: app.configFileSignatureSnapshot,
            selections: app.proxyGroups.map { "\($0.name):\($0.now ?? "")" }.sorted())
    }
}
