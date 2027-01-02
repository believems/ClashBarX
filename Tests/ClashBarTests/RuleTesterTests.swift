import Foundation
import XCTest
@testable import ClashBar

final class RuleTesterTests: XCTestCase {
    func testTestURLPersistsAndOldRecordsDecode() throws {
        let old = Data(
            #"{"operation":"add","original":"","value":"DOMAIN,example.com,DIRECT","id":"00000000-0000-0000-0000-000000000001"}"#
                .utf8)
        let decoded = try JSONDecoder().decode(CustomRuleChange.self, from: old)
        XCTAssertNil(decoded.testURL)
        XCTAssertTrue(decoded.isEnabled)
        var change = decoded
        change.testURL = "https://example.com/path"
        XCTAssertEqual(try JSONDecoder().decode(CustomRuleChange.self, from: JSONEncoder().encode(change)), change)
    }

    func testDisabledRulePersistsAndIsExcludedFromTesting() throws {
        var change = CustomRuleChange(
            operation: .add,
            original: "",
            value: "DOMAIN,example.com,DIRECT",
            testURL: "https://example.com/path")
        XCTAssertTrue(RuleTester.canTest(change))
        change.isEnabled = false
        let restored = try JSONDecoder().decode(CustomRuleChange.self, from: JSONEncoder().encode(change))
        XCTAssertEqual(restored, change)
        XCTAssertFalse(RuleTester.canTest(restored))
    }

    func testRuleTestValidationAndConnectionEvidence() throws {
        XCTAssertNotNil(RuleTester.validURL("https://example.com/test"))
        XCTAssertNil(RuleTester.validURL("example.com"))
        XCTAssertNil(RuleTester.validURL("https://user:pass@example.com"))
        let json = Data(
            #"{"id":"abc","rule":"DomainSuffix","rulePayload":"example.com","chains":["node","Proxy"],"metadata":{"sourceIP":"127.0.0.1","sourcePort":"54321","host":"www.example.com"}}"#
                .utf8)
        let connection = try JSONDecoder().decode(ConnectionSummary.self, from: json)
        XCTAssertEqual(connection.metadata?.sourcePort, 54321)
        XCTAssertEqual(RuleTester.match(rule: "DOMAIN-SUFFIX,example.com,Proxy", connection: connection), .matched)
        XCTAssertEqual(RuleTester.match(rule: "DOMAIN-SUFFIX,example.com,DIRECT", connection: connection), .other)
        XCTAssertEqual(RuleTester.match(rule: "DOMAIN,example.com,Proxy", connection: connection), .other)
        XCTAssertEqual(RuleTester.match(rule: "DOMAIN,example.com,Proxy", connection: nil), .unknown)
        XCTAssertFalse(RuleTester.supports(CustomRuleChange(
            operation: .add,
            original: "",
            value: "PROCESS-NAME,app,DIRECT")))
        XCTAssertFalse(RuleTester.supports(CustomRuleChange(
            operation: .delete,
            original: "DOMAIN,example.com,DIRECT",
            value: "")))
    }

    @MainActor
    func testRuleBatchRunsTwentyAndRefillsAfterAnIndividualFailure() async {
        let rules = (1...21).map { index in
            CustomRuleChange(operation: .add, original: "", value: "DOMAIN,rule-\(index).example,DIRECT")
        }
        let gate = RuleMeasurementGate()
        var startedIDs: [UUID] = []
        var results: [UUID: RuleTestResult] = [:]
        let batch = Task {
            await RuleTester.runBatch(rules, measure: { rule in
                await gate.wait(for: rule.id)
                if rule.id == rules[0].id { throw RuleTestError.noProxyPort }
                return RuleTestResult(
                    match: .matched,
                    rule: rule.value,
                    chain: ["DIRECT"],
                    statusCode: 200,
                    requestError: nil)
            }, started: { startedIDs.append($0) }, finished: { results[$0] = $1 })
        }

        let initialIDs = Set(rules.prefix(20).map(\.id))
        // 上限 30 秒：高负载下避免假失败
        for _ in 0..<3000 {
            if await gate.activeIDs == initialIDs { break }
            try? await Task.sleep(for: .milliseconds(10))
        }
        let activeIDs = await gate.activeIDs
        XCTAssertEqual(activeIDs, initialIDs)
        XCTAssertEqual(startedIDs, Array(rules.prefix(20).map(\.id)))
        XCTAssertTrue(results.isEmpty)

        await gate.release(rules[0].id)
        let lastID = rules[20].id
        // 上限 30 秒：高负载下避免假失败
        for _ in 0..<3000 {
            if await gate.activeIDs.contains(lastID) { break }
            try? await Task.sleep(for: .milliseconds(10))
        }
        let refilledIDs = await gate.activeIDs
        XCTAssertEqual(refilledIDs, Set(rules.dropFirst().map(\.id)))
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[rules[0].id]?.requestError, RuleTestError.noProxyPort.localizedDescription)

        await gate.releaseAll()
        await batch.value
        XCTAssertEqual(results.count, 21)
        XCTAssertEqual(results[lastID]?.rule, rules[20].value)
    }
}

private actor RuleMeasurementGate {
    private var waiting: [UUID: CheckedContinuation<Void, Never>] = [:]
    private var released: Set<UUID> = []
    private var isOpen = false

    var activeIDs: Set<UUID> { Set(self.waiting.keys) }

    func wait(for id: UUID) async {
        guard !self.isOpen, !self.released.contains(id) else { return }
        await withCheckedContinuation { self.waiting[id] = $0 }
    }

    func release(_ id: UUID) {
        self.released.insert(id)
        self.waiting.removeValue(forKey: id)?.resume()
    }

    func releaseAll() {
        self.isOpen = true
        for continuation in self.waiting.values { continuation.resume() }
        self.waiting.removeAll()
    }
}
