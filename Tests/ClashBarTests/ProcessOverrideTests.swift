import Foundation
import XCTest
import Yams
@testable import ClashBar

final class ProcessOverrideTests: XCTestCase {
    let yaml = """
    proxies: [{name: 香港节点, type: direct}]
    proxy-groups: [{name: 自动选择, type: select, proxies: [DIRECT]}]
    rules:
      - PROCESS-NAME,WeChat,DIRECT
      - PROCESS-NAME,Telegram,自动选择
      - DOMAIN-SUFFIX,example.org,代理
      - MATCH,默认
    """
    let chat = ProcessKey(.name, "WeChat")
    let telegram = ProcessKey(.name, "Telegram")
    let hongKong = ProcessTarget(.node, "香港节点")

    func testExampleAndSubscriptionChange() throws {
        let source = try ProcessSource(self.yaml)
        var book = ProcessBook(enabled: true, records: [
            ProcessEntry(original: self.chat, key: self.chat, target: nil),
            ProcessEntry(original: self.telegram, key: self.telegram, target: self.hongKong),
            ProcessEntry(key: ProcessKey(.name, "steam_osx"), target: .direct),
        ])
        let output = try source.merge(book)
        XCTAssertEqual(output.rules, [
            "PROCESS-NAME,Telegram,香港节点",
            "PROCESS-NAME,steam_osx,DIRECT",
            "DOMAIN-SUFFIX,example.org,代理",
            "MATCH,默认",
        ])
        XCTAssertEqual(try source.merge(book).yaml, output.yaml)
        let other = try ProcessSource(self.yaml.replacingOccurrences(of: "香港节点", with: "Other"))
        XCTAssertEqual(try other.merge(book).rules[1], "PROCESS-NAME,Telegram,自动选择")
        XCTAssertEqual(try other.merge(book).invalid, [book.records[1].id])
        book.records[0].enabled = false
        XCTAssertTrue(try source.merge(book).rules.contains(source.rules[0]))
        book.enabled = false
        XCTAssertEqual(try source.merge(book).yaml, self.yaml)
        XCTAssertEqual(try source.merge(ProcessBook()).yaml, self.yaml)
    }

    func testMergeForcesProcessDetectionWhenOverridden() throws {
        // BOSS 真机 2026-12-27：源配置 find-process-mode off＋覆写启用⇒合成输出必须 always，否则规则永不命中。
        let offYaml = "find-process-mode: 'off'\n" + self.yaml
        let source = try ProcessSource(offYaml)
        XCTAssertTrue(source.detectionOff)
        let book = ProcessBook(enabled: true, records: [
            ProcessEntry(key: ProcessKey(.name, "steam_osx"), target: .direct),
        ])
        let output = try source.merge(book)
        XCTAssertTrue(output.yaml.contains("find-process-mode: always"))
        XCTAssertFalse(output.yaml.contains("'off'"))
        // 账本关闭或无生效规则⇒不碰源配置的 off。
        XCTAssertEqual(try source.merge(ProcessBook(enabled: false, records: book.records)).yaml, offYaml)
        var paused = book
        paused.records[0].enabled = false
        XCTAssertEqual(try source.merge(paused).yaml, offYaml)
    }

    func testAnchorMergeForcesProcessDetection() throws {
        // anchor 配置走字符串级路径：强制 always 的同时 anchor 原样保留。
        let anchorYaml = """
        providers: &p
          a: {type: http, url: 'https://example.org/a.yaml'}
        find-process-mode: 'off'
        rules:
          - DOMAIN-SUFFIX,example.org,DIRECT
          - MATCH,DIRECT
        """
        let source = try ProcessSource(anchorYaml)
        let book = ProcessBook(enabled: true, records: [
            ProcessEntry(key: ProcessKey(.name, "steam_osx"), target: .direct),
        ])
        let output = try source.merge(book)
        XCTAssertTrue(output.yaml.contains("find-process-mode: always"))
        XCTAssertTrue(output.yaml.contains("&p"))
    }

    func testTypesDuplicatesAndAmbiguity() throws {
        let rules = ProcessKind.allCases.map { "  - \($0.rawValue),Foo,DIRECT" }
        let source = try ProcessSource("rules:\n" + rules.joined(separator: "\n")
            + "\n  - PROCESS-NAME,Foo,REJECT\n  - PROCESS-NAME,X,Y,Z\n  - MATCH,DIRECT")
        XCTAssertEqual(source.items.count, 7)
        let key = ProcessKey(.name, "Foo")
        let entry = ProcessEntry(original: key, key: key, target: nil)
        XCTAssertEqual(try source.merge(ProcessBook(enabled: true, records: [entry])).rules.count, 7)
        XCTAssertThrowsError(try source.merge(ProcessBook(enabled: true, records: [entry, entry])))
    }

    func testAppBoundaryAndEmptyConfig() throws {
        let key = ProcessKey.application("/A + (B).app")
        XCTAssertTrue(key.matches("/A + (B).app/Contents/Helper"))
        XCTAssertFalse(key.matches("/A + (B).app2/Contents/Helper"))
        let book = ProcessBook(enabled: true, records: [ProcessEntry(key: key, target: .direct)])
        XCTAssertEqual(try ProcessSource("{}").merge(book).rules.count, 1)
        XCTAssertThrowsError(try ProcessSource("rules: {}").merge(book))
    }
}

extension ProcessOverrideTests {
    func testStorageProtectsCorruptionAndOldRevision() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ProcessStorage(directory: root)
        let initial = try store.read()
        XCTAssertFalse(initial.enabled)
        let first = try store.stage(initial)
        defer { first.cleanup() }
        XCTAssertEqual(try store.read(), initial)
        try first.commit()
        XCTAssertEqual(try store.read().revision, 1)
        XCTAssertThrowsError(try store.stage(initial))
        for content in ["bad", #"{"version":2,"revision":2,"enabled":false,"records":[]}"#] {
            try Data(content.utf8).write(to: store.file)
            XCTAssertThrowsError(try store.read())
            XCTAssertThrowsError(try store.stage(initial))
            XCTAssertEqual(try Data(contentsOf: store.file), Data(content.utf8))
        }
    }

    @MainActor
    func testFailedWriteRollsBackAndReportsUnconfirmedRecovery() async {
        for failRecovery in [false, true] {
            var events = [String]()
            do {
                try await ProcessTransaction.run {
                    events.append("load")
                } commit: {
                    events.append("write")
                    throw ProcessIssue.storage
                } recover: {
                    events.append("recover")
                    if failRecovery { throw ProcessIssue.unverified }
                }
                XCTFail("Transaction should not succeed")
            } catch {
                XCTAssertEqual(error as? ProcessIssue, failRecovery ? .recovery : .storage)
                XCTAssertEqual(events, ["load", "write", "recover"])
            }
        }
    }

    func testProcessMetadataOptional() throws {
        let json = #"{"process":"Helper","processPath":"/app/Helper"}"#
        let metadata = try JSONDecoder().decode(ConnectionMetadata.self, from: Data(json.utf8))
        XCTAssertEqual(metadata.processPath, "/app/Helper")
        XCTAssertEqual(metadata.process, "Helper")
        let missing = try JSONDecoder().decode(ConnectionMetadata.self, from: Data("{}".utf8))
        XCTAssertNil(missing.process)
    }
}

extension ProcessOverrideTests {
    func testChangeScopeKeepsOriginalKeyAndOtherRules() throws {
        let source = try ProcessSource("""
        proxy-providers:
          shared: {type: file, path: ./local.yaml}
        find-process-mode: off
        rules:
          - PROCESS-NAME,Foo,First,tcp
          - PROCESS-NAME,Foo,Second,tcp
          - PROCESS-NAME,Foo,Third,udp
          - PROCESS-PATH,/opt/Foo,DIRECT
          - AND,((NETWORK,TCP),(PROCESS-NAME,Foo)),REJECT
          - RULE-SET,test,DIRECT
          - MATCH,Final
        """)
        XCTAssertTrue(source.detectionOff)
        XCTAssertTrue(source.providers)
        let entry = ProcessEntry(original: source.items[0].key, key: .init(.path, "/opt/Foo"), target: .reject)
        var book = ProcessBook(enabled: true, records: [entry])
        let output = try source.merge(book)
        XCTAssertEqual(output.rules, ["PROCESS-PATH,/opt/Foo,REJECT"] + Array(source.rules.dropFirst(2)))
        XCTAssertTrue(output.yaml.contains("./local.yaml"))
        let missing = try ProcessSource("rules: ['MATCH,DIRECT']")
        XCTAssertEqual(try missing.merge(book).rules.first, "PROCESS-PATH,/opt/Foo,REJECT")
        book.records.removeAll()
        XCTAssertEqual(try source.merge(book).yaml, source.yaml)
    }

    func testUnsafeYAMLOrInvalidInputCannotBecomeCandidate() throws {
        var book = ProcessBook(enabled: true, records: [ProcessEntry(key: self.chat, target: .direct)])
        for yaml in ["base: &x {key: 1}\nother: {<<: *x}", "rules: [1, {}]", "rules: []\nrules: []"] {
            XCTAssertThrowsError(try ProcessSource(yaml).merge(book))
        }
        for value in ["", "[", "Foo,Bad", "a\nb"] {
            book.records[0].key = ProcessKey(.nameRegex, value)
            XCTAssertThrowsError(try book.validate())
        }
        book.records[0] = ProcessEntry(key: self.chat, target: nil)
        XCTAssertThrowsError(try book.validate())
    }

    func testBatchRecordsStayIndependent() throws {
        let first = ProcessChoice(name: "A", path: "/one/A.app", bundleID: "a", app: true)
        let second = ProcessChoice(name: "A", path: "/two/A.app", bundleID: "a", app: true)
        var records = ProcessChoice.distinct([first, first, second]).map(\.entry)
        XCTAssertEqual(records.count, 2)
        XCTAssertNotEqual(records[0].id, records[1].id)
        XCTAssertNil(records[0].target)
        for index in records.indices { records[index].target = .direct }
        records[0].target = .reject
        records.swapAt(0, 1)
        let book = ProcessBook(enabled: true, records: records)
        let result = try ProcessSource("{}").merge(book)
        XCTAssertEqual(result.rules, records.map { $0.key.rule($0.target?.name ?? "") })
        XCTAssertEqual(records.removeLast().target, .reject)
        XCTAssertEqual(records.first?.target, .direct)
    }

    func testCandidateIsolationAndProtection() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("original.yaml")
        try self.yaml.write(to: file, atomically: true, encoding: .utf8)
        let book = ProcessBook(enabled: true, records: [ProcessEntry(key: self.chat, target: .reject)])
        let result = try ProcessCandidate(path: file.path, source: self.yaml, book: book)
        let staged = try XCTUnwrap(result.file)
        XCTAssertEqual(staged.deletingLastPathComponent().path, folder.path)
        let attrs = try FileManager.default.attributesOfItem(atPath: staged.path)
        XCTAssertEqual(attrs[.posixPermissions] as? Int, 0o600)
        XCTAssertEqual(ConfigDirectoryManager.scanConfigFiles(in: folder).map(\.lastPathComponent), ["original.yaml"])
        result.cleanup()
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.path))
        XCTAssertEqual(try Data(contentsOf: file), Data(self.yaml.utf8))
    }

    func testReadbackMismatchFailsClosed() throws {
        let result = try ProcessSource("rules: ['PROCESS-NAME,Foo,DIRECT']").merge(ProcessBook())
        for data in [#"{"rules":[]}"#, #"{"rules":[{"type":"ProcessName","payload":"Foo","proxy":"REJECT"}]}"#] {
            let summary = try JSONDecoder().decode(ProcessReadback.self, from: Data(data.utf8))
            XCTAssertThrowsError(try result.verify(summary))
        }
    }

    @MainActor
    func testTimeoutNeverCommits() async {
        var restored = false
        do {
            try await ProcessTransaction.run {
                throw URLError(.timedOut)
            } commit: {
                XCTFail("Commit must not run after load failure")
            } recover: {
                restored = true
            }
            XCTFail("Transaction should not succeed")
        } catch {
            XCTAssertTrue(restored)
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        }
    }
}

extension ProcessOverrideTests {
    func testLastInvalidationRequiresReadbackEvenWithoutFile() throws {
        let book = ProcessBook(enabled: true, records: [
            ProcessEntry(original: self.chat, key: self.chat, target: self.hongKong),
        ])
        for yaml in ["rules: []", "rules: ['PROCESS-NAME,WeChat,DIRECT']", "rules: ['MATCH,DIRECT']"] {
            let candidate = try ProcessCandidate(path: "/unused", source: yaml, book: book)
            XCTAssertNil(candidate.file)
            XCTAssertEqual(candidate.verificationYAML, yaml)
            let json = #"{"rules":[{"type":"ProcessName","payload":"WeChat","proxy":"香港节点"}]}"#
            let old = try JSONDecoder().decode(ProcessReadback.self, from: Data(json.utf8))
            XCTAssertThrowsError(try XCTUnwrap(candidate.output).verify(old))
        }
    }

    func testRuntimeModeIsPartOfPayload() throws {
        for mode in ["global", "direct", "rule"] {
            let prepared = try ProcessSource.runtimeYAML("mode: rule\n" + self.yaml, mode: .string(mode))
            XCTAssertEqual(try ProcessConfigProbe.mode(in: prepared), mode)
            XCTAssertEqual(try ProcessSource(prepared).rules, try ProcessSource(self.yaml).rules)
        }
        XCTAssertEqual(try ProcessSource.runtimeYAML("mode: rule", mode: .string("rule")), "mode: rule")
    }

    func testBatchOverlapUsesFinalOrder() {
        let app = ProcessEntry(key: .application("/A.app"), target: .direct)
        let helper = ProcessEntry(key: ProcessKey(.path, "/A.app/Helper"), target: .reject)
        let other = ProcessEntry(key: self.chat, target: .direct)
        let book = ProcessBook(enabled: true, records: [other, app, helper])
        XCTAssertEqual(book.overlapIndices(changed: [app.id, helper.id]), [1, 2])
        XCTAssertEqual(book.overlapIndices(changed: [other.id]), [])
    }

    func testDynamicTargetsDisappearAndReturn() throws {
        let source = try ProcessSource("proxy-providers: {fleet: {type: file, path: ./fleet.yaml}}\nrules: []")
        let book = ProcessBook(enabled: true, records: [ProcessEntry(key: self.chat, target: self.hongKong)])
        for targets: Set<ProcessTarget> in [[], [self.hongKong], [], [self.hongKong]] {
            let output = try source.merge(book, dynamic: targets)
            XCTAssertEqual(output.rules.count, targets.count)
            XCTAssertEqual(output.invalid.isEmpty, !targets.isEmpty)
        }
    }
}

extension ProcessOverrideTests {
    func testModeAnchorDefinition() throws {
        let minimal = "mode: &m rule\nrules:\n  - MATCH,DIRECT\n"
        XCTAssertNoThrow(try ProcessSource.runtimeYAML(minimal, mode: .string("global"), ordinary: true))
        let examples = [
            "mode: &m rule\n",
            "mode: &m 'rule' # *m\nliteral: '*m'\nitems: [*m, {nested: *m}]\n",
            "mode: &m \"rule\"\nlonger: &more global\nlist: [*more, *m, *m]\n",
            "default: &m rule\nmode: *m\nother: *m\n",
            "mode: rule\n",
        ]
        for prefix in examples {
            let yaml = prefix + "rules: ['MATCH,DIRECT']\n"
            var expected = try XCTUnwrap(Yams.load(yaml: yaml) as? [String: Any])
            expected["mode"] = "direct"
            let output = try ProcessSource.runtimeYAML(yaml, mode: .string("direct"), ordinary: true)
            let actual = try XCTUnwrap(Yams.load(yaml: output) as? [String: Any])
            XCTAssertTrue(NSDictionary(dictionary: expected).isEqual(to: actual), prefix)
            XCTAssertEqual(try ProcessSource.runtimeYAML(yaml, mode: .string("rule"), ordinary: true), yaml)
        }
        XCTAssertThrowsError(try ProcessSource.runtimeYAML(minimal, mode: .string("global")))
        // v1.4.0 真机返工语义演进：block 风格 anchor 配置走字符串路径（不重写 YAML 树，
        // mode anchor 原样保留），merge 可用；上游原断言「anchor 一律拒」在此演进为保真断言。
        let merged = try ProcessSource(minimal).merge(ProcessBook(enabled: true, records: [
            ProcessEntry(key: self.chat, target: .reject),
        ]))
        XCTAssertTrue(merged.yaml.contains("mode: &m rule"))
        XCTAssertTrue(merged.rules.first?.hasPrefix("PROCESS-") == true)
    }

    func testAnchorSafetyWithoutMergeKey() throws {
        let book = ProcessBook(enabled: true, records: [ProcessEntry(key: self.chat, target: .reject)])
        let yaml = "base: &a [DIRECT]\nlist: *a\nrules: ['MATCH,DIRECT']\n"
        XCTAssertThrowsError(try ProcessSource(yaml).merge(book))
        XCTAssertThrowsError(try ProcessSource.runtimeYAML(yaml, mode: .string("direct")))
        let copy = try ProcessSource.runtimeYAML(yaml, mode: .string("direct"), ordinary: true)
        XCTAssertEqual(copy, "mode: direct\n" + yaml)
    }

    func testOrdinaryModeOnlyChangesTheRootValue() throws {
        let base = "base: &base {mode: rule}\nother: {<<: *base}\nrules: ['MATCH,DIRECT']\n"
        for header in ["", "mode: rule # keep\n", "mode: 'rule'\n", "default: &m rule\nmode: *m\n"] {
            let yaml = "---\n" + header + base
            let runtime = try ProcessSource.runtimeYAML(yaml, mode: .string("direct"), ordinary: true)
            XCTAssertTrue(runtime.hasSuffix(base))
            XCTAssertEqual(try ProcessConfigProbe.mode(in: runtime), "direct")
            XCTAssertThrowsError(try ProcessSource.runtimeYAML(yaml, mode: .string("direct")))
        }
    }

    func testNativeGlobalIsNeverSynthesizedOrReordered() throws {
        for yaml in [self.yaml, "proxy-groups: [{name: GLOBAL, type: select, proxies: [DIRECT, REJECT]}]"] {
            let payload = try ProcessSource.runtimeYAML(yaml, mode: .string("global"))
            let old = try Yams.compose(yaml: yaml)
            let new = try Yams.compose(yaml: payload)
            XCTAssertEqual(new?["proxy-groups"], old?["proxy-groups"])
        }
    }
}

extension ProcessOverrideTests {
    func testOrdinaryReadback() throws {
        let process = RuleItem(type: "ProcessName", payload: "Helper", proxy: "REJECT")
        let match = RuleItem(type: "Match", payload: "", proxy: "DIRECT")
        let wrong = RuleItem(type: "Match", payload: "", proxy: "REJECT")
        let domain = RuleItem(type: "DomainSuffix", payload: "example.org", proxy: "DIRECT")
        let output = ProcessOutput(
            yaml: "",
            rules: ["PROCESS-NAME,Helper,REJECT", "DOMAIN-SUFFIX,example.org,DIRECT", "MATCH,DIRECT"],
            invalid: [])
        try output.verify(ProcessReadback(rules: [process, domain, match]))
        for rows in [
            [process, domain, wrong],
            [process, match, domain],
            [process, RuleItem(type: "Domain", payload: "example.org", proxy: "DIRECT"), match],
            [process, RuleItem(type: "DomainSuffix", payload: "other.org", proxy: "DIRECT"), match],
        ] {
            XCTAssertThrowsError(try output.verify(ProcessReadback(rules: rows)))
        }
        let plain = ProcessOutput(yaml: "", rules: ["MATCH,DIRECT"], invalid: [])
        XCTAssertThrowsError(try plain.verify(ProcessReadback(rules: [wrong])))
    }

    @MainActor
    func testIncorrectRecoveryReadback() async {
        do {
            try await ProcessTransaction.run {
                throw ProcessIssue.storage
            } commit: {
                XCTFail("Commit must not run after load failure")
            } recover: {
                let actual = RuleItem(type: "Match", payload: "", proxy: "REJECT")
                try ProcessOutput(yaml: "", rules: ["MATCH,DIRECT"], invalid: [])
                    .verify(ProcessReadback(rules: [actual]))
            }
            XCTFail("Transaction should not succeed")
        } catch {
            XCTAssertEqual(error as? ProcessIssue, .recovery)
        }
    }
}

@MainActor
extension ProcessOverrideTests {
    func testLogicalReadbackMustProveEveryCondition() async throws {
        let output = ProcessOutput(yaml: "", rules: ["AND,((NETWORK,TCP),(DST-PORT,443)),DIRECT"], invalid: [])
        for payload in ["((Network,tcp) && (DstPort,80))", "((DstPort,443) && (Network,tcp))", nil, ""] {
            let actual = ProcessReadback(rules: [RuleItem(type: "AND", payload: payload, proxy: "DIRECT")])
            XCTAssertThrowsError(try output.verify(actual))
            do {
                try await ProcessTransaction.run {
                    try output.verify(actual)
                } commit: {
                    XCTFail("Committed an unverified condition")
                } recover: {
                    try output.verify(actual)
                }
                XCTFail("Transaction should not succeed")
            } catch {
                XCTAssertEqual(error as? ProcessIssue, .recovery)
            }
        }
        let unknown = ProcessOutput(yaml: "", rules: ["FUTURE,token,DIRECT"], invalid: [])
        for value in ["token", "wrong"] {
            let item = RuleItem(type: "Future", payload: value, proxy: "DIRECT")
            XCTAssertThrowsError(try unknown.verify(ProcessReadback(rules: [item]))) { error in
                XCTAssertEqual((error as? UnsupportedRule)?.position, 1)
                XCTAssertEqual((error as? UnsupportedRule)?.type, "future")
            }
        }
    }
}

extension ProcessOverrideTests {
    func testNestedConditionsAndSubRules() throws {
        let rule = "OR,((DOMAIN,EXAMPLE.org),(AND,((NETWORK,TCP),(DST-PORT,443)))),REJECT"
        let live = "((Domain,example.org) || (AND,((Network,tcp) && (DstPort,443))))"
        let output = ProcessOutput(yaml: "", rules: [rule], invalid: [])
        func verify(_ condition: String) throws {
            let item = RuleItem(type: "OR", payload: condition, proxy: "REJECT")
            try output.verify(ProcessReadback(rules: [item]))
        }
        try verify(live)
        for (old, new) in [("443", "80"), ("tcp", "udp"), ("AND", "OR"), ("&&", "||"), ("443", "")] {
            XCTAssertThrowsError(try verify(live.replacingOccurrences(of: old, with: new)))
        }
        let branch = ProcessOutput(yaml: "", rules: ["SUB-RULE,(NETWORK,TCP),branch"], invalid: [])
        let wrong = RuleItem(type: "SubRules", payload: "(NETWORK,UDP)", proxy: "branch")
        XCTAssertThrowsError(try branch.verify(ProcessReadback(rules: [wrong])))
        let missing = RuleItem(type: "Match", payload: nil, proxy: "DIRECT")
        XCTAssertThrowsError(try ProcessOutput(yaml: "", rules: ["MATCH,DIRECT"], invalid: [])
            .verify(ProcessReadback(rules: [missing])))
    }
}

extension ProcessOverrideTests {
    func testPoliciesNamedLikeOptions() throws {
        for name in ["tcp", "udp", "src", "no-resolve", "Normal"] {
            let examples = [
                ("AND,((NETWORK,TCP),(DST-PORT,443)),", "AND", "((Network,tcp) && (DstPort,443))", ""),
                ("NOT,((AND,((NETWORK,TCP),(DST-PORT,443)))),", "NOT", "(!(AND,((Network,tcp) && (DstPort,443))))", ""),
                ("SUB-RULE,(NETWORK,TCP),", "SubRules", "(NETWORK,TCP)", ""),
                ("IP-CIDR,192.0.2.0/24,", "SrcIPCIDR", "192.0.2.0/24", ",src,no-resolve"),
                ("DOMAIN,test.invalid,", "Domain", "test.invalid", ",tcp"),
                ("DOMAIN-REGEX,^a{1,3}$,", "DomainRegex", "^a{1,3}$", ""),
            ]
            for (prefix, type, payload, options) in examples {
                let output = ProcessOutput(yaml: "", rules: [prefix + name + options], invalid: [])
                let good = RuleItem(type: type, payload: payload, proxy: name)
                XCTAssertNoThrow(try output.verify(ProcessReadback(rules: [good])), prefix + name)
                let bad = RuleItem(type: type, payload: payload, proxy: "wrong")
                XCTAssertThrowsError(try output.verify(ProcessReadback(rules: [bad])))
            }
        }
    }
}

/// v1.4.0 件H 接驳补回：worker 数据层批因接驳符号未落而剔的三例（ProcessSession/ReloadCoordinator）。
final class ProcessOverrideWiringTests: XCTestCase {
    private final class AtomicCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        var value: Int {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.count
        }

        func increment() {
            self.lock.lock()
            self.count += 1
            self.lock.unlock()
        }
    }

    func testStaleDraftEvenWithIdenticalRecords() throws {
        let draft = ProcessBook(revision: 1)
        let session = try ProcessSession(identity: "A", path: "A", source: ProcessSource("{}"), draft: draft)
        XCTAssertTrue(session.isOutdated(comparedTo: ProcessBook(revision: 2)))
        XCTAssertFalse(session.isOutdated(comparedTo: draft))
    }

    func testProviderRetryAndCancellation() async {
        let coordinator = ProcessReloadCoordinator()
        let catalog = ProcessCatalog(path: "a", version: "1", available: [.direct], unavailable: [])
        let attempts = AtomicCounter()
        let first = await coordinator.run(catalog, now: 0) {
            attempts.increment()
            return .failed
        }
        XCTAssertEqual(first, .failed)
        let delayed = await coordinator.run(catalog, now: 1) {
            XCTFail("should not run")
            return .failed
        }
        XCTAssertEqual(delayed, .skipped)
        let caller = Task {
            await coordinator.run(catalog, now: 5) {
                attempts.increment()
                try? await Task.sleep(for: .milliseconds(30))
                XCTAssertFalse(Task.isCancelled)
                return .applied
            }
        }
        // 条件＋时间上限等待：闭包经主 actor 调度后才执行，固定次数 yield 与真实时间无关，
        // 高负载下主 actor 延迟即可耗尽预算；闭包首行递增 NSLock 计数即「已开始」信号。
        let clock = ContinuousClock()
        // 上限 30 秒：高负载下避免假失败
        let deadline = clock.now + .seconds(30)
        while attempts.value < 2, clock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        if attempts.value < 2 {
            XCTFail("后台闭包未在时限内开始")
        }
        XCTAssertEqual(attempts.value, 2)
        caller.cancel()
        let result = await caller.value
        XCTAssertEqual(result, .applied)
        XCTAssertEqual(attempts.value, 2)
        let before = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await coordinator.run(catalog, now: 100) {
                XCTFail("should not run")
                return .failed
            }
        }
        let skipped = await before.value
        XCTAssertEqual(skipped, .skipped)
    }

    func testSlowFailureCooldown() async {
        let reload = ProcessReloadCoordinator()
        let catalog = ProcessCatalog(path: "a", version: "1", available: [], unavailable: [])
        _ = await reload.run(catalog) {
            try? await Task.sleep(for: .milliseconds(2100))
            return .failed
        }
        let retry = await reload.run(catalog) { .applied }
        XCTAssertEqual(retry, .skipped)
    }
}

/// v1.4.0 件H 真机返工回归：anchor/merge key 型配置（lsr 产物常态）的合成保真。
/// 上游 safe() 一刀切拒 anchor 使此类配置永远合成失败（BOSS 2026-12-27 真机实证）。
final class ProcessAnchorConfigTests: XCTestCase {
    private let anchorYAML = """
    providers: &p { type: http, interval: 86400 }
    proxy-providers:
      link1: { <<: *p, url: 'https://example.com/sub', path: ./link1.yaml }
    proxy-groups:
      - { name: G1, type: select, use: [link1] }
    rules:
      - 'DOMAIN-SUFFIX,example.org,DIRECT'
      - 'MATCH,G1'
    """

    func testMergeKeepsAnchorsAndMergeKeys() throws {
        let source = try ProcessSource(self.anchorYAML)
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Helper"), target: ProcessTarget(.basic, "REJECT"))]
        let output = try source.merge(book)
        XCTAssertEqual(output.rules.count, 3)
        XCTAssertEqual(output.rules.first, "PROCESS-NAME,Helper,REJECT")
        XCTAssertTrue(output.yaml.contains("&p"))
        XCTAssertTrue(output.yaml.contains("<<:"))
        let reparsed = try ProcessSource(output.yaml)
        XCTAssertEqual(reparsed.rules, output.rules)
    }

    func testDuplicateKeysStillRejected() throws {
        let yaml = """
        mode: rule
        mode: global
        rules:
          - 'MATCH,DIRECT'
        """
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Helper"), target: ProcessTarget(.basic, "REJECT"))]
        // 重复键在 Yams parser 层（init compose）或结构门层拒均可（fail-closed 语义不变）。
        XCTAssertThrowsError(try ProcessSource(yaml).merge(book))
    }
}
