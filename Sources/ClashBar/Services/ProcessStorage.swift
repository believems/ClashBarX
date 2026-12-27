import Foundation

/// Stands in for upstream ConfigImportService.writePrivateConfigData until that layer lands here.
/// Reproduces the 0600-permission temp-write-and-rename semantics the staged files rely on.
private enum ProcessPrivateWrite {
    static func writePrivateConfigData(_ data: Data, to target: URL) throws {
        let temporary = target.deletingLastPathComponent().appendingPathComponent(".clashbar-\(UUID())")
        let manager = FileManager.default
        defer { try? manager.removeItem(at: temporary) }
        guard manager.createFile(atPath: temporary.path, contents: data, attributes: [.posixPermissions: 0o600])
        else { throw CocoaError(.fileWriteUnknown) }
        if Darwin.rename(temporary.path, target.path) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}

struct ProcessStorage: Sendable {
    let directory: URL

    var file: URL { self.directory.appendingPathComponent("process-overrides.json") }

    func read() throws -> ProcessBook {
        do {
            let book = try JSONDecoder().decode(ProcessBook.self, from: Data(contentsOf: self.file))
            try book.validate()
            return book
        } catch CocoaError.fileReadNoSuchFile {
            return ProcessBook()
        } catch {
            throw ProcessIssue.storage
        }
    }

    func stage(_ draft: ProcessBook) throws -> Pending {
        try draft.validate()
        let old = try self.read()
        guard old.revision == draft.revision else { throw ProcessIssue.stale }
        var book = draft
        book.revision += 1
        try book.validate()
        try FileManager.default.createDirectory(
            at: self.directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let url = self.directory.appendingPathComponent(".process-\(UUID()).pending")
        try ProcessPrivateWrite.writePrivateConfigData(JSONEncoder().encode(book), to: url)
        return Pending(store: self, previous: old, book: book, url: url)
    }

    struct Pending: Sendable {
        let store: ProcessStorage
        let previous: ProcessBook
        let book: ProcessBook
        let url: URL

        func commit() throws {
            guard try self.store.read() == self.previous else { throw ProcessIssue.stale }
            guard Darwin.rename(self.url.path, self.store.file.path) == 0 else { throw ProcessIssue.storage }
        }

        func cleanup() { try? FileManager.default.removeItem(at: self.url) }
    }
}

struct ProcessRoute: Sendable, Equatable {
    let mode: ConfigPatchValue
    let global: String
    let members: [String]
    var updatingSource = false

    func forSource(_ source: String, previous: String?) -> Self {
        var result = self
        result.updatingSource = previous.map { CoreRuntimeState.fingerprint(of: source) != $0 } ?? false
        return result
    }

    func payload(_ yaml: String, ordinary: Bool = false) throws -> String {
        try ProcessSource.runtimeYAML(yaml, mode: self.mode, ordinary: ordinary)
    }
}

struct ProcessCandidate: Sendable {
    let source: String
    let participates: Bool
    let output: ProcessOutput?
    let file: URL?
    let yaml: String
    var verificationYAML: String? { self.output == nil ? nil : self.yaml }

    init(
        path: String,
        source: String,
        book: ProcessBook,
        verify: Bool = false,
        route: ProcessRoute? = nil,
        dynamic: Set<ProcessTarget> = []) throws
    {
        self.source = source
        let active = book.enabled && book.records.contains(where: \.enabled)
        self.participates = active
        let result = try active || verify ? ProcessSource(source).merge(book, dynamic: dynamic) : nil
        self.output = result
        let merged = result?.yaml ?? source
        self.yaml = try route?.payload(merged, ordinary: !active) ?? merged
        if self.yaml != source {
            let url = URL(fileURLWithPath: path).deletingLastPathComponent()
                .appendingPathComponent(".clashbar-\(UUID()).runtime")
            try ProcessPrivateWrite.writePrivateConfigData(Data(self.yaml.utf8), to: url)
            self.file = url
        } else {
            self.file = nil
        }
    }

    func cleanup() {
        if let file { try? FileManager.default.removeItem(at: file) }
    }
}

@MainActor
enum ProcessTransaction {
    enum LaunchPhase { case validatingRecovery, loaded, beforeConfirmation }
    @TaskLocal static var pauseLaunch: (@MainActor @Sendable (LaunchPhase) async throws -> Void)?

    enum Phase: String {
        case prepare, put, config, rules, route, reselect, commit, rollback, rollbackPut, rollbackRead, restored
    }

    @TaskLocal static var mapRules: (@MainActor @Sendable (ProcessReadback) -> ProcessReadback)?
    @TaskLocal static var mapRoute: (@MainActor @Sendable (ProcessRoute) throws -> ProcessRoute)?
    @TaskLocal static var observe: (@MainActor @Sendable (Phase) -> Void)?

    static func run(
        load: () async throws -> Void, commit: () throws -> Void, recover: () async throws -> Void) async throws
    {
        do {
            try await load()
            try commit()
        } catch {
            do { try await recover() } catch { throw ProcessIssue.recovery }
            throw error
        }
    }
}
