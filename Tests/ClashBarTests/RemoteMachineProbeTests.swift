import Foundation
import Testing
import XCTest
@testable import ClashBar

/// v1.4.0 件A A14a：远程机器 probe 的 /version 响应严格解析（401/非 200/解码失败三分类，不再宽松兜底 "OK"）。
@MainActor
struct RemoteMachineProbeTests {
    private static let validBody = Data(#"{"version":"1.19.34"}"#.utf8)

    @Test func `valid version decodes to connected`() {
        let status = RemoteMachineStore.parseVersionProbeResponse(data: Self.validBody, statusCode: 200)
        #expect(status == .connected(version: "1.19.34"))
    }

    @Test func `malformed body fails instead of ok fallback`() {
        let status = RemoteMachineStore.parseVersionProbeResponse(data: Data("not json".utf8), statusCode: 200)
        #expect(status == .failed(reason: "Invalid /version response"))
    }

    @Test func `body without version field fails`() {
        let status = RemoteMachineStore.parseVersionProbeResponse(
            data: Data(#"{"foo":"bar"}"#.utf8), statusCode: 200)
        #expect(status == .failed(reason: "Invalid /version response"))
    }

    @Test func `unauthorized classifies as auth failure`() {
        let status = RemoteMachineStore.parseVersionProbeResponse(data: Self.validBody, statusCode: 401)
        #expect(status == .failed(reason: "Auth failed (401)"))
    }

    @Test func `other non 200 carries status code`() {
        let status = RemoteMachineStore.parseVersionProbeResponse(data: Self.validBody, statusCode: 503)
        #expect(status == .failed(reason: "HTTP 503"))
    }

    @Test func `probe timeout is four seconds`() {
        #expect(RemoteMachineStore.probeTimeoutInterval == 4)
    }

    @Test func `startup mode persists across store instances`() {
        let suiteName = "test.startup.mode.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("startup-mode-\(UUID().uuidString).json")

        let store = RemoteMachineStore(
            session: URLSession(configuration: .ephemeral),
            defaults: suite,
            storageURL: url)
        #expect(store.startupMode == nil)
        store.startupMode = .dashboard

        let reloaded = RemoteMachineStore(
            session: URLSession(configuration: .ephemeral),
            defaults: suite,
            storageURL: url)
        #expect(reloaded.startupMode == .dashboard)
        reloaded.startupMode = .local

        let cleared = RemoteMachineStore(
            session: URLSession(configuration: .ephemeral),
            defaults: suite,
            storageURL: url)
        #expect(cleared.startupMode == .local)
    }
}

/// v1.4.0 件C：直连探测响应判定（gstatic 204／captive 200+Success）。
final class NetworkRecoveryProbeTests: XCTestCase {
    func testGstatic204CountsAsSuccess() {
        XCTAssertTrue(NetworkRecoveryProbe.isSuccessful(status: 204, data: Data()))
    }

    func testCaptiveSuccessBodyCounts() {
        let body = Data("<HTML><HEAD><TITLE>Success</TITLE></HEAD><Body>Success</Body></HTML>".utf8)
        XCTAssertTrue(NetworkRecoveryProbe.isSuccessful(status: 200, data: body))
    }

    func testOtherBodiesFail() {
        XCTAssertFalse(NetworkRecoveryProbe.isSuccessful(status: 200, data: Data("redirect html".utf8)))
        XCTAssertFalse(NetworkRecoveryProbe.isSuccessful(status: 302, data: Data()))
        XCTAssertFalse(NetworkRecoveryProbe.isSuccessful(status: 500, data: Data("oops".utf8)))
    }

    func testProbeEndpointsAreDirectCheckURLs() {
        XCTAssertTrue(NetworkRecoveryProbe.endpoints.contains("https://www.gstatic.com/generate_204"))
        XCTAssertTrue(NetworkRecoveryProbe.endpoints.contains("https://captive.apple.com/hotspot-detect.html"))
    }
}
