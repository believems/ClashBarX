import Foundation

struct ConnectionsSnapshot: Decodable, Equatable, Sendable {
    static let retainedConnectionLimit = 120

    let totalCount: Int
    let connections: [ConnectionSummary]
    let uploadTotal: Int64?
    let downloadTotal: Int64?

    private enum CodingKeys: String, CodingKey {
        case connections
        case uploadTotal
        case downloadTotal
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.uploadTotal = try container.decodeIfPresent(Int64.self, forKey: .uploadTotal)
        self.downloadTotal = try container.decodeIfPresent(Int64.self, forKey: .downloadTotal)
        guard var connectionsContainer = try? container.nestedUnkeyedContainer(forKey: .connections) else {
            self.connections = []
            self.totalCount = 0
            return
        }

        // v1.4.0 件E A15：解码保留全量，显示层按目标决定截断（远程全量、本地 120）。
        var all: [ConnectionSummary] = []
        all.reserveCapacity(connectionsContainer.count ?? 0)

        var totalCount = 0
        while !connectionsContainer.isAtEnd {
            let connection = try ConnectionSummary(
                from: connectionsContainer.superDecoder(),
                parseStartTimestamp: false)
            totalCount += 1
            all.append(connection)
        }

        self.connections = all
        self.totalCount = totalCount
    }

    /// Dashboard shows every connection; the compact status area keeps the bounded tail.
    func retainedConnections(forDashboard: Bool) -> [ConnectionSummary] {
        forDashboard ? self.connections : Array(self.connections.prefix(Self.retainedConnectionLimit))
    }
}

/// Every live connection's id, type and proxy chain, without the retention cap of
/// `ConnectionsSnapshot`.
struct ConnectionRoutesSnapshot: Decodable {
    struct Route: Decodable {
        let id: String
        /// Leaf first: the dialed node, then each enclosing group up to the matched one.
        let chains: [String]
        let type: String?
        /// v1.5 件L/F：完整连接元数据（源地址/端口、目标主机/端口、网络与入站名），
        /// 供隧道关联与精确清理使用；沿用 `ConnectionMetadata` 的多键兼容解码。
        let metadata: ConnectionMetadata?

        private enum CodingKeys: String, CodingKey {
            case id
            case chains
            case metadata
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.id = try container.decode(String.self, forKey: .id)
            self.chains = try container.decodeIfPresent([String].self, forKey: .chains) ?? []
            self.metadata = try? container.decodeIfPresent(ConnectionMetadata.self, forKey: .metadata)
            self.type = self.metadata?.type
        }

        /// True when the connection passes through `group` and that group handed it to a member
        /// other than `selection`. mihomo's own connections (core upgrade, GEO and provider
        /// downloads) are never reported, since they are not retried after being closed.
        func isPinned(through group: String, toOtherThan selection: String) -> Bool {
            guard self.type != "Inner",
                  let index = self.chains.firstIndex(of: group),
                  index > 0
            else { return false }
            return self.chains[index - 1] != selection
        }

        init(id: String, chains: [String], type: String? = nil, metadata: ConnectionMetadata? = nil) {
            self.id = id
            self.chains = chains
            self.metadata = metadata
            self.type = type ?? metadata?.type
        }
    }

    let connections: [Route]

    private enum CodingKeys: String, CodingKey {
        case connections
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.connections = try container.decodeIfPresent([Route].self, forKey: .connections) ?? []
    }

    init(connections: [Route]) {
        self.connections = connections
    }
}

struct ConnectionSummary: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let upload: Int64?
    let download: Int64?
    let start: String?
    var startTimestamp: TimeInterval?
    let rule: String?
    let rulePayload: String?
    let chains: [String]?
    let metadata: ConnectionMetadata?

    private enum CodingKeys: String, CodingKey {
        case id
        case upload
        case download
        case start
        case rule
        case rulePayload
        case chains
        case metadata
    }

    static func parseTimestamp(_ start: String?) -> TimeInterval? {
        guard let value = start?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return nil }
        return ValueFormatter.parseISO8601Date(value)?.timeIntervalSince1970
    }

    init(
        id: String,
        upload: Int64?,
        download: Int64?,
        start: String?,
        rule: String?,
        rulePayload: String?,
        chains: [String]?,
        metadata: ConnectionMetadata?)
    {
        self.id = id
        self.upload = upload
        self.download = download
        self.start = start
        self.startTimestamp = Self.parseTimestamp(start)
        self.rule = rule
        self.rulePayload = rulePayload
        self.chains = chains
        self.metadata = metadata
    }

    init(from decoder: Decoder) throws {
        try self.init(from: decoder, parseStartTimestamp: true)
    }

    init(from decoder: Decoder, parseStartTimestamp: Bool) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let dynamic = try decoder.container(keyedBy: ConnectionAnyCodingKey.self)

        self.id = try container.decode(String.self, forKey: .id)
        self.upload = try container.decodeIfPresent(Int64.self, forKey: .upload)
        self.download = try container.decodeIfPresent(Int64.self, forKey: .download)
        self.start = try container.decodeIfPresent(String.self, forKey: .start)
        self.startTimestamp = parseStartTimestamp ? Self.parseTimestamp(self.start) : nil
        self.rule = try container.decodeIfPresent(String.self, forKey: .rule)
        self.metadata = try container.decodeIfPresent(ConnectionMetadata.self, forKey: .metadata)
        self.rulePayload = ConnectionAnyCodingKey.decodeString(
            in: dynamic,
            keys: ["rulePayload", "rule_payload", "rulepayload", "payload"])
        self.chains = ConnectionAnyCodingKey.decodeStringArray(in: dynamic, keys: ["chains", "chain"])
    }
}

struct ConnectionMetadata: Codable, Equatable, Sendable {
    let network: String?
    let sourceIP: String?
    let sourcePort: Int?
    let destinationIP: String?
    let host: String?
    let sniffHost: String?
    let process: String?
    let processPath: String?
    /// v1.5 件L/F：连接类型（HTTPS/Inner 等，mihomo metadata 的 `type` 键）。
    let type: String?
    /// v1.5 件L/F：目标端口，隧道关联键之一。
    let destinationPort: Int?
    /// v1.5 件L/F：入站监听器名（如 DEFAULT-MIXED），隧道关联键之一。
    let inboundName: String?

    private enum CodingKeys: String, CodingKey {
        case network
        case sourceIP
        case sourcePort
        case destinationIP
        case host
        case sniffHost
        case process
        case processPath
        case type
        case destinationPort
        case inboundName
    }

    init(
        network: String?,
        sourceIP: String?,
        destinationIP: String?,
        host: String?,
        sniffHost: String? = nil,
        process: String? = nil,
        processPath: String? = nil,
        sourcePort: Int? = nil,
        type: String? = nil,
        destinationPort: Int? = nil,
        inboundName: String? = nil)
    {
        self.network = network
        self.sourceIP = sourceIP
        self.destinationIP = destinationIP
        self.host = host
        self.sniffHost = sniffHost
        self.process = process
        self.processPath = processPath
        self.sourcePort = sourcePort
        self.type = type
        self.destinationPort = destinationPort
        self.inboundName = inboundName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let dynamic = try decoder.container(keyedBy: ConnectionAnyCodingKey.self)

        self.network = try container.decodeIfPresent(String.self, forKey: .network).trimmedNonEmpty
            ?? ConnectionAnyCodingKey.decodeString(in: dynamic, keys: ["networkType", "type"])
        self.sourceIP = try container.decodeIfPresent(String.self, forKey: .sourceIP).trimmedNonEmpty
            ?? ConnectionAnyCodingKey.decodeString(in: dynamic, keys: ["source_ip", "source", "clientIP"])
        self.destinationIP = try container.decodeIfPresent(String.self, forKey: .destinationIP).trimmedNonEmpty
            ?? ConnectionAnyCodingKey.decodeString(
                in: dynamic,
                keys: ["destination_ip", "destination", "remoteIP", "remoteAddress"])
        self.host = try container.decodeIfPresent(String.self, forKey: .host).trimmedNonEmpty
            ?? ConnectionAnyCodingKey.decodeString(in: dynamic, keys: ["destinationHost", "remoteHost", "addr"])
        self.sniffHost = try container.decodeIfPresent(String.self, forKey: .sniffHost).trimmedNonEmpty
        self.process = try container.decodeIfPresent(String.self, forKey: .process).trimmedNonEmpty
        self.processPath = try container.decodeIfPresent(String.self, forKey: .processPath).trimmedNonEmpty
        self.sourcePort = ConnectionAnyCodingKey.decodeString(in: dynamic, keys: ["sourcePort", "source_port"])
            .flatMap(Int.init)
        self.type = try container.decodeIfPresent(String.self, forKey: .type).trimmedNonEmpty
        self.destinationPort = ConnectionAnyCodingKey.decodeString(
            in: dynamic,
            keys: ["destinationPort", "destination_port", "targetPort"])
            .flatMap(Int.init)
        self.inboundName = try container.decodeIfPresent(String.self, forKey: .inboundName).trimmedNonEmpty
            ?? ConnectionAnyCodingKey.decodeString(in: dynamic, keys: ["inbound_name", "inboundTag"])
    }
}

private struct ConnectionAnyCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }

    static func decodeString(
        in container: KeyedDecodingContainer<ConnectionAnyCodingKey>,
        keys: [String]) -> String?
    {
        for keyName in keys {
            guard let key = ConnectionAnyCodingKey(stringValue: keyName),
                  let value = container.decodeFlexibleString(forKey: key)
            else { continue }
            return value
        }
        return nil
    }

    static func decodeStringArray(
        in container: KeyedDecodingContainer<ConnectionAnyCodingKey>,
        keys: [String]) -> [String]?
    {
        for keyName in keys {
            guard let key = ConnectionAnyCodingKey(stringValue: keyName) else { continue }

            if let rawValues = try? container.decodeIfPresent([String].self, forKey: key) {
                let values = rawValues.compactMap(\.trimmedNonEmpty)
                if !values.isEmpty {
                    return values
                }
            }

            if let rawValue = try? container.decodeIfPresent(String.self, forKey: key),
               let value = rawValue.trimmedNonEmpty
            {
                return [value]
            }
        }
        return nil
    }
}
