import Foundation
import Network
import Yams

struct ProcessRule: Identifiable, Sendable {
    let id: Int
    let key: ProcessKey
    let policy: String

    init?(_ index: Int, _ line: String) {
        let fields = line.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard fields.count >= 3, let kind = ProcessKind(rawValue: fields[0].uppercased()),
              !fields[2].isEmpty else { return nil }
        let key = ProcessKey(kind, fields[1], options: Array(fields.dropFirst(3)))
        guard key.valid else { return nil }
        self.id = index
        self.key = key
        self.policy = fields[2]
    }

    func agrees(with item: RuleItem) -> Bool {
        let kind = self.key.kind.rawValue.replacingOccurrences(of: "-", with: "").lowercased()
        return item.type?.replacingOccurrences(of: "-", with: "").lowercased() == kind
            && item.payload == self.key.value && item.proxy == self.policy
    }
}

struct ProcessReadback: Decodable, Sendable {
    let rules: [RuleItem]
}

struct UnsupportedRule: Error {
    let position: Int
    let type: String
}

struct ProcessOutput: Sendable {
    let yaml: String
    let rules: [String]
    let invalid: Set<UUID>

    func verify(_ summary: ProcessReadback) throws {
        guard summary.rules.count == self.rules.count else { throw ProcessIssue.unverified }
        for (index, line) in self.rules.enumerated() {
            let actual = summary.rules[index]
            if let rule = ProcessRule(index, line) {
                guard rule.agrees(with: actual) else { throw ProcessIssue.unverified }
            } else {
                try Self.verifyOrdinary(line, actual, position: index + 1)
            }
        }
    }

    private static func conditionEnd(in text: Substring) throws -> String.Index {
        var closing: [Character] = []
        var escaped = false
        for index in text.indices {
            let character = text[index]
            if escaped {
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == closing.last {
                closing.removeLast()
            } else if closing.last != "]" {
                switch character {
                case "(": closing.append(")")
                case "[": closing.append("]")
                case "{": closing.append("}")
                case "," where closing.isEmpty: return index
                default: break
                }
            }
        }
        throw ProcessIssue.unverified
    }

    private static func verifyOrdinary(_ line: String, _ actual: RuleItem, position: Int) throws {
        guard let first = line.firstIndex(of: ","), let type = actual.type, let proxy = actual.proxy,
              let payload = actual.payload else { throw ProcessIssue.unverified }
        let name = line[..<first].trimmingCharacters(in: .whitespaces)
        let kind = name.lowercased().replacingOccurrences(of: "-", with: "")
        let observed = type.lowercased().replacingOccurrences(of: "-", with: "")
        let rest = line[line.index(after: first)...]
        let end = try kind == "match" ? first : Self.conditionEnd(in: rest)
        let fields = line[line.index(after: end)...].components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let options = fields.dropFirst()
        guard !proxy.isEmpty, fields.first == proxy,
              options.allSatisfy({ ["no-resolve", "src", "tcp", "udp"].contains($0) })
        else { throw ProcessIssue.unverified }
        if kind == "match" {
            guard observed == kind, payload.isEmpty else { throw ProcessIssue.unverified }
            return
        }
        try Self.verifyCondition(.init(
            kind: kind,
            condition: rest[..<end].trimmingCharacters(in: .whitespaces),
            source: options.contains("src"),
            observed: observed,
            payload: payload,
            depth: 0,
            position: position))
    }

    private struct ConditionCheck {
        let kind: String
        let condition: String
        let source: Bool
        let observed: String
        let payload: String
        let depth: Int
        let position: Int
    }

    private static func verifyCondition(_ check: ConditionCheck) throws {
        let kind = check.kind
        let condition = check.condition
        let payload = check.payload
        let position = check.position
        guard check.depth < 48, !condition.isEmpty, !payload.isEmpty else { throw ProcessIssue.unverified }
        var expected = kind == "ipcidr6" ? "ipcidr" : kind
        if check.source, ["ipcidr", "geoip", "ipasn"].contains(expected) { expected = "src" + expected }
        let ipv6Alias = kind == "ipcidr6" && expected == "ipcidr" && check.observed == kind
        let subRuleAlias = kind == "subrule" && check.observed == "subrules"
        guard check.observed == expected || ipv6Alias || subRuleAlias else { throw ProcessIssue.unverified }
        switch expected {
        case "and", "or", "not":
            let left = try Self.children(condition, kind: kind, rendered: false)
            let right = try Self.children(payload, kind: kind, rendered: true)
            guard left.count == right.count else { throw ProcessIssue.unverified }
            for (a, b) in zip(left, right) {
                try Self.verifyCondition(.init(
                    kind: a.kind,
                    condition: a.value,
                    source: false,
                    observed: b.kind,
                    payload: b.value,
                    depth: check.depth + 1,
                    position: position))
            }
        case "domain", "domainsuffix", "domainkeyword", "domainwildcard", "network", "geoip", "srcgeoip":
            guard payload.lowercased() == condition.lowercased() else { throw ProcessIssue.unverified }
        case "ipcidr", "srcipcidr":
            if payload == condition { return }
            let source = condition.split(separator: "/")
            let live = payload.split(separator: "/")
            guard source.count == 2, live.count == 2, source[1] == live[1],
                  let address = IPv6Address(String(source[0])),
                  address == IPv6Address(String(live[0])) else { throw ProcessIssue.unverified }
        case "domainregex", "dstport", "srcport", "inport", "inname", "intype", "ruleset", "uid", "ipsuffix":
            guard condition == payload else { throw ProcessIssue.unverified }
        case "subrule", "geosite", "ipasn", "srcipasn", "inuser", "dscp", "srcipsuffix":
            guard condition == payload else { throw ProcessIssue.unverified }
        default:
            guard ProcessKind.allCases.contains(where: {
                $0.rawValue.lowercased().replacingOccurrences(of: "-", with: "") == kind
            }) else { throw UnsupportedRule(position: position, type: kind) }
            guard condition == payload else { throw ProcessIssue.unverified }
        }
    }

    private static func children(
        _ expression: String, kind: String, rendered: Bool) throws -> [(kind: String, value: String)]
    {
        guard expression.first == "(", expression.last == ")" else { throw ProcessIssue.unverified }
        var rest = expression.dropFirst().dropLast()
        if rendered, kind == "not" {
            guard rest.first == "!" else { throw ProcessIssue.unverified }
            rest.removeFirst()
        }
        let separator = rendered ? (kind == "and" ? " && " : " || ") : ","
        var nodes: [(String, String)] = []
        while !rest.isEmpty {
            guard rest.first == "(" else { throw ProcessIssue.unverified }
            var depth = 0
            var escaped = false
            var bracket = false
            let end = rest.firstIndex { character in
                if escaped {
                    escaped = false
                    return false
                }
                if character == "\\" {
                    escaped = true
                    return false
                }
                if character == "[" { bracket = true }
                if character == "]" { bracket = false }
                if bracket { return false }
                if character == "(" { depth += 1 }
                if character == ")" { depth -= 1 }
                return depth == 0
            }
            guard let end else { throw ProcessIssue.unverified }
            let pair = rest[..<end].dropFirst().split(separator: ",", maxSplits: 1)
            guard pair.count == 2 else { throw ProcessIssue.unverified }
            let type = pair[0].trimmingCharacters(in: .whitespaces).lowercased()
            nodes.append((type.replacingOccurrences(of: "-", with: ""), String(pair[1])))
            rest = rest[rest.index(after: end)...]
            if rest.isEmpty { break }
            guard rest.hasPrefix(separator), kind != "not" else { throw ProcessIssue.unverified }
            rest = rest.dropFirst(separator.count)
            guard !rest.isEmpty else { throw ProcessIssue.unverified }
        }
        guard !nodes.isEmpty else { throw ProcessIssue.unverified }
        return nodes
    }
}

struct ProcessSource: Sendable {
    let yaml: String
    let rules: [String]
    let items: [ProcessRule]
    let readOnly: [Int]
    let targets: [ProcessTarget]
    let detectionOff: Bool
    var providers: Bool { !self.providerNames.isEmpty }
    let providerNames: Set<String>

    init(_ yaml: String) throws {
        guard let root = try Yams.compose(yaml: yaml), root.mapping != nil,
              root["rules"] == nil || root["rules"]?.sequence != nil
        else { throw ProcessIssue.source }
        let rules = try (root["rules"]?.array() ?? []).map { node -> String in
            guard case let .scalar(value) = node else { throw ProcessIssue.source }
            return value.string
        }
        self.yaml = yaml
        self.rules = rules
        let items = rules.enumerated().compactMap { ProcessRule($0.offset, $0.element) }
        self.items = items
        let safe = Set(items.map(\.id))
        self.readOnly = rules.indices.filter {
            !safe.contains($0) && rules[$0].uppercased().hasPrefix("PROCESS-")
        }
        self.detectionOff = root["find-process-mode"]?.string?.lowercased() == "off"
        self.providerNames = Set(root["proxy-providers"]?.mapping?.compactMap(\.key.string) ?? [])
        var targets: [ProcessTarget] = [.direct, .reject]
        for (section, kind) in [("proxy-groups", ProcessTarget.Kind.group), ("proxies", .node)] {
            for node in root[section]?.array() ?? [] {
                guard let name = node["name"]?.string, !name.isEmpty, !name.contains(","),
                      !name.contains(where: \.isNewline) else { continue }
                targets.append(ProcessTarget(kind, name))
            }
        }
        self.targets = targets
    }

    static func runtimeYAML(_ yaml: String, mode: ConfigPatchValue, ordinary: Bool = false) throws -> String {
        // Yams nodes reference anchors weakly. The parser owns them through the safety check.
        let parser = try Yams.Parser(yaml: yaml)
        defer { withExtendedLifetime(parser) {} }
        guard case let .string(value) = mode, CoreMode(rawValue: value) != nil,
              var root = try parser.singleRoot(), root.mapping != nil else { throw ProcessIssue.source }
        if root["mode"]?.string?.lowercased() == value { return yaml }
        if ordinary, root["mode"] == nil, value == "rule",
           try ProcessConfigProbe.mode(in: yaml) == nil { return yaml }
        guard Self.safe(root) else {
            guard ordinary else { throw ProcessIssue.source }
            return try Self.ordinaryMode(yaml, root: root, value: value)
        }
        root["mode"] = Node(value)
        let output = try Yams.serialize(node: root, width: -1, allowUnicode: true)
        guard try Yams.compose(yaml: output) == root else { throw ProcessIssue.source }
        return output
    }

    private static func position(_ mark: Mark, in yaml: String) throws -> String.Index {
        let lines = yaml.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.indices.contains(mark.line - 1) else { throw ProcessIssue.source }
        let line = lines[mark.line - 1]
        guard let start = line.index(line.startIndex, offsetBy: mark.column - 1, limitedBy: line.endIndex)
        else { throw ProcessIssue.source }
        return start
    }

    private static func modeEnd(_ mode: String, in yaml: String, at start: String.Index) throws -> String.Index {
        guard CoreMode(rawValue: mode.lowercased()) != nil,
              let token = [mode, "'\(mode)'", "\"\(mode)\""].first(where: { yaml[start...].hasPrefix($0) })
        else { throw ProcessIssue.source }
        return yaml.index(start, offsetBy: token.count)
    }

    /// Without the definition, Yams identifies the first real alias, ignoring comments and quoted text.
    private static func moveDefinition(_ definition: String, name: String, in yaml: inout String) throws {
        do {
            _ = try Yams.compose(yaml: yaml)
        } catch let YamlError.composer(_, _, mark, _) {
            let start = try Self.position(mark, in: yaml)
            let alias = "*" + name
            guard yaml[start...].hasPrefix(alias) else { throw ProcessIssue.source }
            yaml.replaceSubrange(start..<yaml.index(start, offsetBy: alias.count), with: definition)
        }
    }

    private static func ordinaryMode(_ yaml: String, root: Node, value: String) throws -> String {
        let keys = root.mapping?.filter { $0.key.string == "mode" } ?? []
        guard keys.count <= 1, var expected = try Yams.load(yaml: yaml) as? [String: Any]
        else { throw ProcessIssue.source }
        var output = yaml
        if let pair = keys.first {
            guard let mark = pair.value.mark, let mode = pair.value.string else { throw ProcessIssue.source }
            let scalar = try Self.position(mark, in: yaml)
            if let name = pair.value.anchor?.rawValue {
                // An alias inherits the definition's mark. Inspect the token after the actual root key.
                guard let keyMark = pair.key.mark else { throw ProcessIssue.source }
                let key = try Self.position(keyMark, in: yaml)
                guard let colon = yaml[key...].firstIndex(of: ":"),
                      let start = yaml[yaml.index(after: colon)...].firstIndex(where: { !$0.isWhitespace })
                else { throw ProcessIssue.source }
                let end = yaml.index(start, offsetBy: 1 + name.count, limitedBy: yaml.endIndex)
                guard let end else { throw ProcessIssue.source }
                if yaml[start..<end] == "*" + name {
                    output.replaceSubrange(start..<end, with: value)
                } else {
                    guard start == scalar, yaml[start..<end] == "&" + name,
                          let literal = yaml[end...].firstIndex(where: { !$0.isWhitespace })
                    else { throw ProcessIssue.source }
                    let stop = try Self.modeEnd(mode, in: yaml, at: literal)
                    output.replaceSubrange(start..<stop, with: value)
                    try Self.moveDefinition(String(yaml[start..<stop]), name: name, in: &output)
                }
            } else {
                let stop = try Self.modeEnd(mode, in: yaml, at: scalar)
                output.replaceSubrange(scalar..<stop, with: value)
            }
        } else {
            guard let mark = root.mark else { throw ProcessIssue.source }
            let start = try Self.position(mark, in: yaml)
            let indent = String(repeating: " ", count: mark.column - 1)
            output.insert(contentsOf: "mode: \(value)\n\(indent)", at: start)
        }
        expected["mode"] = value
        guard let actual = try Yams.load(yaml: output) as? [String: Any],
              NSDictionary(dictionary: expected).isEqual(to: actual) else { throw ProcessIssue.source }
        return output
    }

    func merge(_ book: ProcessBook, dynamic: Set<ProcessTarget> = []) throws -> ProcessOutput {
        try book.validate()
        var prefix: [String] = []
        var removed = Set<ProcessKey>()
        var invalid = Set<UUID>()
        let keys = Set(self.items.map(\.key))
        let targets = Set(self.targets).union(dynamic)
        for entry in book.records {
            if let target = entry.target {
                guard targets.contains(target) else {
                    invalid.insert(entry.id)
                    continue
                }
                if book.enabled, entry.enabled { prefix.append(entry.key.rule(target.name)) }
            } else if !keys.contains(entry.key) {
                invalid.insert(entry.id)
                continue
            }
            if book.enabled, entry.enabled, let key = entry.original { removed.insert(key) }
        }
        let offsets = Set(self.items.filter { removed.contains($0.key) }.map(\.id))
        let rules = prefix + self.rules.indices.filter { !offsets.contains($0) }.map { self.rules[$0] }
        guard rules != self.rules else { return ProcessOutput(yaml: self.yaml, rules: rules, invalid: invalid) }
        let parser = try Yams.Parser(yaml: self.yaml)
        defer { withExtendedLifetime(parser) {} }
        guard var root = try parser.singleRoot() else { throw ProcessIssue.source }
        guard Self.safe(root) else {
            // anchor/merge key 型配置（lsr 产物常态）：不重写 YAML 树，字符串级增删 rules 行。
            guard Self.noDuplicateKeys(root) else { throw ProcessIssue.source }
            return try self.mergePreservingAnchors(prefix: prefix, removed: removed, invalid: invalid)
        }
        root["rules"] = Node(rules.map { Node($0, .implicit, .singleQuoted) })
        // 覆写生效（rules 有变更⇒book.enabled）⇒内核必须做进程匹配：源配置 off 会让规则永不命中
        // （BOSS 真机 2026-12-27 抓出）。与流量统计的 always 口径一致。
        root["find-process-mode"] = Node("always")
        let yaml = try Yams.serialize(node: root, width: -1, allowUnicode: true)
        guard try Yams.compose(yaml: yaml) == root else { throw ProcessIssue.source }
        return ProcessOutput(yaml: yaml, rules: rules, invalid: invalid)
    }

    /// 字符串级 rules 段增删：只动 rules 段行，anchor/merge key 及其余段落原样保留。
    /// 仅接受 block 风格 rules 段（flow 风格与重复键仍 fail-closed 拒，上游语义不变）。
    private func mergePreservingAnchors(
        prefix: [String], removed: Set<ProcessKey>, invalid: Set<UUID>) throws -> ProcessOutput
    {
        let offsets = Set(self.items.filter { removed.contains($0.key) }.map(\.id))
        let rules = prefix + self.rules.indices.filter { !offsets.contains($0) }.map { self.rules[$0] }
        guard rules != self.rules else { return ProcessOutput(yaml: self.yaml, rules: rules, invalid: invalid) }
        let lines = self.yaml.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { $0.hasPrefix("rules:") }),
              lines[start].dropFirst(6).trimmingCharacters(in: .whitespaces).isEmpty
        else { throw ProcessIssue.source }
        var end = start + 1
        var ruleLineIndices: [Int] = []
        var indent = "  "
        while end < lines.count {
            let line = lines[end]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                end += 1
                continue
            }
            guard line.hasPrefix(" ") || line.hasPrefix("\t") else { break }
            if trimmed.hasPrefix("- ") {
                if ruleLineIndices.isEmpty {
                    indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
                }
                ruleLineIndices.append(end)
            }
            end += 1
        }
        guard ruleLineIndices.count == self.rules.count else { throw ProcessIssue.source }
        var result = Array(lines[..<(start + 1)])
        result.append(contentsOf: prefix.map { indent + "- '" + $0 + "'" })
        for (index, lineIndex) in ruleLineIndices.enumerated() where !offsets.contains(index) {
            result.append(lines[lineIndex])
        }
        result.append(contentsOf: lines[end...])
        // 与 Yams 路径同语义：顶层标量行替换；缺失则插 rules: 行前（顶层位置安全，不碰 anchor）。
        if let fpm = result.firstIndex(where: { $0.hasPrefix("find-process-mode:") }) {
            result[fpm] = "find-process-mode: always"
        } else {
            result.insert("find-process-mode: always", at: start)
        }
        let yaml = result.joined(separator: "\n")
        guard try ProcessSource(yaml).rules == rules else { throw ProcessIssue.source }
        return ProcessOutput(yaml: yaml, rules: rules, invalid: invalid)
    }

    private static func safe(_ node: Node) -> Bool {
        guard node.anchor == nil else { return false }
        switch node {
        case .alias: return false
        case .scalar: return true
        case let .sequence(values): return values.allSatisfy(Self.safe)
        case let .mapping(pairs):
            var keys = Set<Node>()
            return pairs.allSatisfy { key, value in
                key.string != "<<" && keys.insert(key).inserted && Self.safe(key) && Self.safe(value)
            }
        }
    }

    /// 字符串路径的结构门：只拒重复键（YAML 语义未定义），anchor/alias/merge key 放行——
    /// 该路径不重写 YAML 树，anchor 原样保留，无展开歧义。
    private static func noDuplicateKeys(_ node: Node) -> Bool {
        switch node {
        case .alias, .scalar: return true
        case let .sequence(values): return values.allSatisfy(Self.noDuplicateKeys)
        case let .mapping(pairs):
            var keys = Set<Node>()
            return pairs.allSatisfy { key, value in
                keys.insert(key).inserted && Self.noDuplicateKeys(key) && Self.noDuplicateKeys(value)
            }
        }
    }
}

enum ProcessConfigProbe {
    /// Stands in for upstream ConfigReloadAction.fields(in:) until the config-application layer lands.
    /// Call sites only consume the "mode" key, so the bridge reproduces exactly that parse.
    static func mode(in yaml: String) throws -> String? {
        guard let mapping = try Yams.load(yaml: yaml) as? [String: Any] else {
            throw ConfigApplicationError.unverified
        }
        return mapping["mode"] as? String
    }
}
