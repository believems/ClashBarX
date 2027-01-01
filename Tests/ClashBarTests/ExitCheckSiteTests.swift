import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O O2：自定义出口站点校验（https、无凭据、无片段、去重、上限）与响应解析三形态。
@MainActor
final class ExitCheckSiteTests: XCTestCase {
    // MARK: - 校验

    func testValidHTTPSURLPasses() {
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("https://ip.example.com/json", existing: []),
            .success("https://ip.example.com/json"))
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("  https://ip.example.com/json\r\n", existing: []),
            .success("https://ip.example.com/json"))
    }

    func testNormalizeEmptyPathAndCase() {
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("HTTPS://IP.EXAMPLE.COM", existing: []),
            .success("https://ip.example.com/"))
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("https://ip.example.com:443/json", existing: []),
            .success("https://ip.example.com/json"))
    }

    /// 只接受 https。
    func testRejectsNonHTTPS() {
        if case let .failure(error) = ExitCheckSiteValidator.validate("http://ip.example.com", existing: []) {
            XCTAssertEqual(error, .notHTTPS)
        } else {
            XCTFail("http 地址应被拒绝")
        }
        if case .failure = ExitCheckSiteValidator.validate("ftp://ip.example.com", existing: []) {} else {
            XCTFail("ftp 地址应被拒绝")
        }
    }

    /// 含用户名密码或片段的地址不保存。
    func testRejectsCredentialsAndFragment() {
        if case let .failure(error) = ExitCheckSiteValidator
            .validate("https://user:pass@ip.example.com", existing: [])
        {
            XCTAssertEqual(error, .containsCredentials)
        } else {
            XCTFail("带凭据的地址应被拒绝")
        }
        if case let .failure(error) = ExitCheckSiteValidator.validate("https://ip.example.com/ip#top", existing: []) {
            XCTAssertEqual(error, .containsFragment)
        } else {
            XCTFail("带片段的地址应被拒绝")
        }
    }

    /// 解析不了（空串、坏 URL、无主机）不保存。
    func testRejectsMalformedInput() {
        XCTAssertEqual(ExitCheckSiteValidator.validate("", existing: []).failureValue, .malformed)
        XCTAssertEqual(ExitCheckSiteValidator.validate("not a url", existing: []).failureValue, .malformed)
        XCTAssertEqual(ExitCheckSiteValidator.validate("https://", existing: []).failureValue, .malformed)
    }

    /// 与既有站点去重（归一化后同址即重复）。
    func testRejectsDuplicates() {
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("https://ip.example.com/json", existing: ["https://ip.example.com/json"])
                .failureValue,
            .duplicate)
        XCTAssertEqual(
            ExitCheckSiteValidator.validate("https://ip.example.com", existing: ["https://ip.example.com/"])
                .failureValue,
            .duplicate)
    }

    // MARK: - 响应解析（纯文本 / JSON ip / ip= 三形态）

    func testParsesPlainTextIP() {
        XCTAssertEqual(ExitCheckSiteResponseParser.ip(fromText: "203.0.113.7"), "203.0.113.7")
        XCTAssertEqual(ExitCheckSiteResponseParser.ip(fromText: " 203.0.113.7\r\n"), "203.0.113.7")
        XCTAssertEqual(ExitCheckSiteResponseParser.ip(fromText: "2001:db8::1"), "2001:db8::1")
    }

    func testParsesJSONIPField() {
        XCTAssertEqual(
            ExitCheckSiteResponseParser.ip(fromText: #"{"ip":"198.51.100.9","country":"SG"}"#),
            "198.51.100.9")
        XCTAssertEqual(
            ExitCheckSiteResponseParser.ip(fromText: #"{"ip": "198.51.100.9"}"#),
            "198.51.100.9")
    }

    func testParsesKeyValueIP() {
        XCTAssertEqual(ExitCheckSiteResponseParser.ip(fromText: "ip=203.0.113.7"), "203.0.113.7")
        XCTAssertEqual(
            ExitCheckSiteResponseParser.ip(fromText: "foo=bar\r\nip=198.51.100.9\r\nother=x"),
            "198.51.100.9")
    }

    /// 三形态之外的正文（非 IP 字符串、IP 缺失的 JSON）不产出，不猜测。
    func testUnparseableBodyYieldsNil() {
        XCTAssertNil(ExitCheckSiteResponseParser.ip(fromText: "Your IP address is hidden"))
        XCTAssertNil(ExitCheckSiteResponseParser.ip(fromText: #"{"origin":"example.com"}"#))
        XCTAssertNil(ExitCheckSiteResponseParser.ip(fromText: ""))
        XCTAssertNil(ExitCheckSiteResponseParser.ip(fromText: "999.999.999.999"))
    }

    /// 超过 16KB 上限的响应体直接不解析。
    func testOversizedBodyIsRejected() {
        let oversized = Data(repeating: 0x31, count: ExitCheckSiteResponseParser.maximumBodyBytes + 1)
        XCTAssertNil(ExitCheckSiteResponseParser.ip(from: oversized))
    }

    // MARK: - IP 字面量判定（同族统一入口）

    func testIPLiteralValidation() {
        XCTAssertTrue(IPLiteralValidator.isLiteral("203.0.113.7"))
        XCTAssertTrue(IPLiteralValidator.isLiteral("0.0.0.0"))
        XCTAssertTrue(IPLiteralValidator.isLiteral("2001:db8::1"))
        XCTAssertTrue(IPLiteralValidator.isLiteral("::1"))
        XCTAssertFalse(IPLiteralValidator.isLiteral("example.com"))
        XCTAssertFalse(IPLiteralValidator.isLiteral("999.1.1.1"))
        XCTAssertFalse(IPLiteralValidator.isLiteral(""))
        XCTAssertFalse(IPLiteralValidator.isLiteral("203.0.113.7:80"))
    }

    // MARK: - CONNECT 目标形态（M4 同族）

    func testConnectTargetFormatter() {
        XCTAssertEqual(ConnectTargetFormatter.target("::1", port: 443), "[::1]:443")
        XCTAssertEqual(ConnectTargetFormatter.target("2001:db8::1", port: 8443), "[2001:db8::1]:8443")
        XCTAssertEqual(ConnectTargetFormatter.target("example.com", port: 443), "example.com:443")
        XCTAssertEqual(ConnectTargetFormatter.target("203.0.113.7", port: 80), "203.0.113.7:80")
        XCTAssertEqual(ConnectTargetFormatter.hostField("::1"), "[::1]")
        XCTAssertEqual(ConnectTargetFormatter.hostField("example.com"), "example.com")
        XCTAssertEqual(ConnectTargetFormatter.hostField("203.0.113.7"), "203.0.113.7")
        // Host 头：非默认端口携带，默认端口（443／80）不带。
        XCTAssertEqual(ConnectTargetFormatter.hostHeader("example.com", port: 443), "example.com")
        XCTAssertEqual(ConnectTargetFormatter.hostHeader("example.com", port: 8443), "example.com:8443")
        XCTAssertEqual(ConnectTargetFormatter.hostHeader("203.0.113.7", port: 80), "203.0.113.7")
        XCTAssertEqual(ConnectTargetFormatter.hostHeader("203.0.113.7", port: 8080), "203.0.113.7:8080")
        XCTAssertEqual(ConnectTargetFormatter.hostHeader("::1", port: 8443), "[::1]:8443")
    }

    func testIPv6LiteralValidation() {
        XCTAssertTrue(IPLiteralValidator.isIPv6Literal("::1"))
        XCTAssertTrue(IPLiteralValidator.isIPv6Literal("2001:db8::1"))
        XCTAssertFalse(IPLiteralValidator.isIPv6Literal("203.0.113.7"), "IPv4 不是 IPv6 字面量")
        XCTAssertFalse(IPLiteralValidator.isIPv6Literal("example.com"))
        XCTAssertFalse(IPLiteralValidator.isIPv6Literal(""))
    }

    // MARK: - 存储

    /// 增删排序持久化到 clashbar.exitcheck.sites（字符串数组）。
    func testStorePersistsSitesAsArrayOfStrings() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExitCheckSiteStore(defaults: defaults)
        XCTAssertTrue(store.addSite(urlString: "https://ip.example.com/json"))
        XCTAssertTrue(store.addSite(urlString: "https://echo.example.com/"))
        XCTAssertEqual(store.siteURLStrings, ["https://ip.example.com/json", "https://echo.example.com/"])

        let persisted = try XCTUnwrap(defaults.stringArray(forKey: "clashbar.exitcheck.sites"))
        XCTAssertEqual(persisted, ["https://ip.example.com/json", "https://echo.example.com/"])

        store.moveSite(id: store.sites[1].id, up: true)
        XCTAssertEqual(store.siteURLStrings, ["https://echo.example.com/", "https://ip.example.com/json"])

        store.removeSite(id: store.sites[0].id)
        XCTAssertEqual(store.siteURLStrings, ["https://ip.example.com/json"])
        XCTAssertEqual(defaults.stringArray(forKey: "clashbar.exitcheck.sites"), ["https://ip.example.com/json"])
    }

    /// 非法输入不保存并给出错误类型；合法后清除提示。
    func testStoreRejectsInvalidInputWithLocalizedErrorKind() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExitCheckSiteStore(defaults: defaults)
        XCTAssertFalse(store.addSite(urlString: "http://ip.example.com"))
        XCTAssertEqual(store.validationError, .notHTTPS)
        XCTAssertEqual(store.sites.count, 0)

        XCTAssertTrue(store.addSite(urlString: "https://ip.example.com"))
        XCTAssertNil(store.validationError)
    }

    /// 上限 10 个：满员后再加提示 limitReached 且不保存。
    func testStoreEnforcesCustomSiteLimit() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExitCheckSiteStore(defaults: defaults)
        for index in 0..<10 {
            XCTAssertTrue(store.addSite(urlString: "https://site\(index).example.com"))
        }
        XCTAssertFalse(store.addSite(urlString: "https://extra.example.com"))
        XCTAssertEqual(store.validationError, .limitReached)
        XCTAssertEqual(store.sites.count, 10)
    }

    /// 重复添加去重。
    func testStoreRejectsDuplicateSite() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExitCheckSiteStore(defaults: defaults)
        XCTAssertTrue(store.addSite(urlString: "https://ip.example.com"))
        XCTAssertFalse(store.addSite(urlString: "https://ip.example.com/"))
        XCTAssertEqual(store.validationError, .duplicate)
        XCTAssertEqual(store.sites.count, 1)
    }

    /// 损坏／非法的持久化条目在装载时被丢弃。
    func testStoreDropsInvalidPersistedEntries() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(
            ["https://ip.example.com", "http://bad.example.com", "not-a-url"],
            forKey: "clashbar.exitcheck.sites")
        let store = ExitCheckSiteStore(defaults: defaults)
        XCTAssertEqual(store.siteURLStrings, ["https://ip.example.com/"])
    }

    // MARK: - 隐私确认（O3）

    func testPrivacyAcknowledgementPersistenceAndReset() throws {
        let suiteName = "exit-check-site-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExitCheckSiteStore(defaults: defaults)
        XCTAssertFalse(store.isPrivacyAcknowledged)
        store.acknowledgePrivacy()
        XCTAssertTrue(store.isPrivacyAcknowledged)
        XCTAssertTrue(defaults.bool(forKey: "clashbar.exitcheck.privacy_acknowledged"))

        store.resetPrivacyAcknowledgement()
        XCTAssertFalse(store.isPrivacyAcknowledged)
        XCTAssertNil(defaults.object(forKey: "clashbar.exitcheck.privacy_acknowledged"))
    }
}

extension Result where Failure == ExitCheckSiteValidationError {
    fileprivate var failureValue: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
