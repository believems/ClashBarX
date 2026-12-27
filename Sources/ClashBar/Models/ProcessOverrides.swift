import Foundation

enum ProcessKind: String, Codable, CaseIterable, Sendable {
    case name = "PROCESS-NAME"
    case path = "PROCESS-PATH"
    case nameWildcard = "PROCESS-NAME-WILDCARD"
    case pathWildcard = "PROCESS-PATH-WILDCARD"
    case nameRegex = "PROCESS-NAME-REGEX"
    case pathRegex = "PROCESS-PATH-REGEX"
}

struct ProcessKey: Hashable, Codable, Sendable {
    var kind: ProcessKind
    var value: String
    var options: [String]

    init(_ kind: ProcessKind, _ value: String, options: [String] = []) {
        self.kind = kind
        self.value = value
        self.options = options
    }

    static func application(_ path: String) -> Self {
        Self(
            .pathRegex,
            "^" + NSRegularExpression.escapedPattern(for: path)
                .replacingOccurrences(of: "\\/", with: "/") + "/")
    }

    func matches(_ path: String) -> Bool {
        self.kind == .pathRegex && path.range(of: self.value, options: .regularExpression) != nil
    }

    var valid: Bool {
        guard !self.value.isEmpty, !self.value.contains(","), !self.value.contains(where: \.isNewline),
              self.value == self.value.trimmingCharacters(in: .whitespaces),
              self.options.allSatisfy({ ["tcp", "udp", "src", "no-resolve"].contains($0) })
        else { return false }
        if self.kind == .pathRegex || self.kind == .nameRegex {
            return (try? NSRegularExpression(pattern: self.value)) != nil
        }
        return true
    }

    func rule(_ target: String) -> String {
        ([self.kind.rawValue, self.value, target] + self.options).joined(separator: ",")
    }
}

struct ProcessTarget: Codable, Hashable, Sendable {
    enum Kind: String, Codable { case basic, group, node }
    let kind: Kind
    let name: String

    init(_ kind: Kind, _ name: String) {
        self.kind = kind
        self.name = name
    }

    static let direct = Self(.basic, "DIRECT")
    static let reject = Self(.basic, "REJECT")
}

struct ProcessEntry: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var original: ProcessKey?
    var key: ProcessKey
    var target: ProcessTarget?
    var enabled = true
    var appName: String?
    var bundleID: String?
    var path: String?
}

struct ProcessBook: Codable, Equatable, Sendable {
    var version = 1
    var revision = 0
    var enabled = false
    var records: [ProcessEntry] = []

    func overlapIndices(changed: Set<UUID>) -> [Int] {
        var affected = Set<Int>()
        let paths = self.records.indices.filter { self.records[$0].key.kind == .path }
        for index in self.records.indices {
            let app = self.records[index]
            guard app.key.kind == .pathRegex, app.target != nil else { continue }
            for other in paths {
                let process = self.records[other]
                guard process.target != nil, changed.contains(app.id) || changed.contains(process.id),
                      app.key.matches(process.key.value) else { continue }
                affected.formUnion([index, other])
            }
        }
        return affected.sorted()
    }

    func validate() throws {
        guard self.version == 1, self.revision >= 0, self.revision < Int.max else { throw ProcessIssue.storage }
        var originals = Set<ProcessKey>()
        var outputs = Set<ProcessKey>()
        var ids = Set<UUID>()
        for entry in self.records {
            guard entry.key.valid, entry.original?.valid != false,
                  entry.target != nil || entry.original == entry.key else { throw ProcessIssue.expression }
            guard ids.insert(entry.id).inserted,
                  entry.original.map({ originals.insert($0).inserted }) ?? true,
                  outputs.insert(entry.key).inserted else { throw ProcessIssue.duplicate }
        }
    }
}

enum ProcessIssue: Error {
    case storage, expression, duplicate, source, stale, unverified, recovery, selection
}
