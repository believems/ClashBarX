import Foundation
import Yams

struct ProxyPortValues: Codable, Equatable {
    var port: Int
    var socksPort: Int
    var mixedPort: Int
    var redirPort: Int
    var tproxyPort: Int

    init(port: Int, socksPort: Int, mixedPort: Int, redirPort: Int, tproxyPort: Int) {
        self.port = port
        self.socksPort = socksPort
        self.mixedPort = mixedPort
        self.redirPort = redirPort
        self.tproxyPort = tproxyPort
    }

    init(config: ConfigSnapshot) {
        self.init(
            port: config.port ?? 0,
            socksPort: config.socksPort ?? 0,
            mixedPort: config.mixedPort ?? 0,
            redirPort: config.redirPort ?? 0,
            tproxyPort: config.tproxyPort ?? 0)
    }

    static func firstMismatch(in requested: [String: ConfigPatchValue], actual: ProxyPortValues)
        -> (key: String, expected: Int, actual: Int)?
    {
        let values = [
            ("port", actual.port),
            ("socks-port", actual.socksPort),
            ("mixed-port", actual.mixedPort),
            ("redir-port", actual.redirPort),
            ("tproxy-port", actual.tproxyPort),
        ]
        for (key, value) in values {
            if case let .int(expected)? = requested[key], expected != value {
                return (key, expected, value)
            }
        }
        return nil
    }

    static func mismatchedPatch(in requested: [String: ConfigPatchValue], actual: ProxyPortValues)
        -> [String: ConfigPatchValue]
    {
        let actualValues = actual.patch
        return requested.filter { key, value in
            guard case let .int(expected) = value, case let .int(current)? = actualValues[key] else { return false }
            return expected != current
        }
    }

    var patch: [String: ConfigPatchValue] {
        [
            "port": .int(self.port),
            "socks-port": .int(self.socksPort),
            "mixed-port": .int(self.mixedPort),
            "redir-port": .int(self.redirPort),
            "tproxy-port": .int(self.tproxyPort),
        ]
    }

    static func fromConfig(_ data: Data) throws -> ProxyPortValues {
        guard let text = String(data: data, encoding: .utf8),
              let document = try Yams.compose(yaml: text), document.mapping != nil
        else {
            throw ProxyPortError.invalidDocument
        }
        func value(_ key: String) throws -> Int {
            guard let node = document[key] else { return 0 }
            guard let scalar = node.scalar, let number = Int(scalar.string), (0...65535).contains(number) else {
                throw ProxyPortError.invalidValue(key)
            }
            return number
        }
        let hasProxyPort = ["port", "socks-port", "mixed-port"].contains { document[$0] != nil }
        return try ProxyPortValues(
            port: value("port"),
            socksPort: value("socks-port"),
            mixedPort: hasProxyPort ? value("mixed-port") : 7890,
            redirPort: value("redir-port"),
            tproxyPort: value("tproxy-port"))
    }
}

enum ProxyPortError: LocalizedError {
    case invalidDocument
    case invalidValue(String)
    case missingConfig

    var errorDescription: String? {
        switch self {
        case .invalidDocument: "Configuration must be a YAML mapping."
        case let .invalidValue(key): "Invalid proxy port in configuration: \(key)"
        case .missingConfig: "No selected configuration is available."
        }
    }
}

struct ProxyPortRuntimeError: LocalizedError {
    let message: String
    var errorDescription: String? { self.message }
}

struct CustomRuleChange: Codable, Equatable, Identifiable, Sendable {
    enum Operation: String, Codable, CaseIterable, Sendable {
        case add, replace, delete
    }

    var id: UUID = .init()
    var operation: Operation
    var original: String
    var value: String
    var testURL: String?
    var isEnabled = true
}

extension CustomRuleChange {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.operation = try container.decode(Operation.self, forKey: .operation)
        self.original = try container.decode(String.self, forKey: .original)
        self.value = try container.decode(String.self, forKey: .value)
        self.testURL = try container.decodeIfPresent(String.self, forKey: .testURL)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
    }
}
