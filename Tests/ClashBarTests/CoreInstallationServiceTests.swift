import CryptoKit
import Foundation
import XCTest
@testable import ClashBar

/// 件A：官方内核发布的资产选择、Alpha 哈希提取、供应链校验（地址／摘要／Mach-O 文件头）、
/// 带进度与取消的下载暂存。网络经 URLProtocol 桩驱动，gzip 与 Mach-O 用固定夹具。
final class CoreInstallationServiceTests: XCTestCase {
    private static let arm64Gz = Data(
        base64Encoded: "H4sIAAAAAAAC/+3LMQ4AEBBE0aF2yU2UktU6pZO4gELEFejkv+ZPMxIAAAAAAPhdn2MlKZwdL/7VWnHLj9nhO8+NhhAAAA==")!
    private static let arm64GzSHA256 = "fde7c77e83d24130f4b3efeb3c06b3dc288d4ac127c07624f05a7ef54af28490"
    /// 文件头位于开头的 arm64 可执行夹具（暂存流程用）。
    private static let exeGz = Data(
        base64Encoded: "H4sIAAAAAAAC/zv/6+0/HgYGRgYgYGIYBaNgFIwCBChIrMzJT0yhkAIALTngHWYEAAA=")!
    private static let exeGzSHA256 = "f2bc590dbd6a93321c5b5bc363c0529aa836fcbb2b1007ff246bac18db216679"
    private static let exeGzPayloadSize = 1126
    private static let amd64Gz = Data(
        base64Encoded: "H4sIAAAAAAAC/2NgQAXnf739x87AwAhiMzGQDgDlfe8WUAAAAA==")!
    private static let dylibGz = Data(
        base64Encoded: "H4sIAAAAAAAC/2NgQAXnf739x8PAwAhiMzKQDgAfh5bIUAAAAA==")!

    // MARK: - Asset selection

    func testStablePrefersGo122AssetOnArm64() throws {
        let release = Self.release(tag: "v1.19.36", assetNames: [
            "mihomo-darwin-arm64-v1.19.36.gz", "mihomo-darwin-arm64-go122-v1.19.36.gz",
            "mihomo-darwin-amd64-v1.19.36.gz",
        ])

        let candidate = try CoreInstallationService.makeCandidate(
            from: release, channel: .stable, architecture: .arm64)

        XCTAssertEqual(candidate.version, "v1.19.36")
        XCTAssertEqual(
            candidate.downloadURL.absoluteString,
            "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-go122-v1.19.36.gz")
        XCTAssertEqual(candidate.sha256, Self.digestOf(1))
    }

    func testStableFallsBackToBaselineAssetOnArm64() throws {
        let release = Self.release(tag: "v1.19.36", assetNames: ["mihomo-darwin-arm64-v1.19.36.gz"])

        let candidate = try CoreInstallationService.makeCandidate(
            from: release, channel: .stable, architecture: .arm64)

        XCTAssertTrue(candidate.downloadURL.absoluteString.hasSuffix("/mihomo-darwin-arm64-v1.19.36.gz"))
    }

    /// Intel 没有 `mihomo-darwin-amd64-go122-<tag>.gz`：基线版优先，其次兼容版。
    func testStableAmd64PrefersBaselineThenCompatible() throws {
        let both = Self.release(tag: "v1.19.36", assetNames: [
            "mihomo-darwin-amd64-compatible-v1.19.36.gz", "mihomo-darwin-amd64-v1.19.36.gz",
        ])
        XCTAssertEqual(
            try CoreInstallationService.makeCandidate(from: both, channel: .stable, architecture: .amd64)
                .downloadURL.absoluteString,
            "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-amd64-v1.19.36.gz")

        let compatibleOnly = Self.release(tag: "v1.19.36", assetNames: ["mihomo-darwin-amd64-compatible-v1.19.36.gz"])
        XCTAssertEqual(
            try CoreInstallationService.makeCandidate(from: compatibleOnly, channel: .stable, architecture: .amd64)
                .downloadURL.absoluteString,
            "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-amd64-compatible-v1.19.36.gz")
    }

    func testStableRejectsPrereleaseStyleTag() {
        let release = Self.release(tag: "v1.19.36-beta1", assetNames: ["mihomo-darwin-arm64-v1.19.36-beta1.gz"])

        XCTAssertThrowsError(try CoreInstallationService.makeCandidate(
            from: release, channel: .stable, architecture: .arm64))
        { error in
            XCTAssertEqual(error as? CoreInstallationError, .unexpectedTag("v1.19.36-beta1"))
        }
    }

    func testMissingAssetReportsNotFound() {
        let release = Self.release(tag: "v1.19.36", assetNames: ["mihomo-darwin-amd64-v1.19.36.gz"])

        XCTAssertThrowsError(try CoreInstallationService.makeCandidate(
            from: release, channel: .stable, architecture: .arm64))
        { error in
            XCTAssertEqual(error as? CoreInstallationError, .assetNotFound(channel: .stable, architecture: .arm64))
        }
    }

    /// Alpha 是固定的滚动发布 `Prerelease-Alpha`，版本哈希在资产名里。
    func testAlphaExtractsHashFromAssetName() throws {
        let release = Self.release(tag: "Prerelease-Alpha", assetNames: [
            "mihomo-darwin-amd64-alpha-65f9593.gz", "mihomo-darwin-arm64-alpha-65f9593.gz",
            "mihomo-darwin-arm64-go122-alpha-65f9593.gz",
        ])

        let candidate = try CoreInstallationService.makeCandidate(
            from: release, channel: .alpha, architecture: .arm64)

        XCTAssertEqual(candidate.version, "alpha-65f9593")
        XCTAssertEqual(
            candidate.downloadURL.absoluteString,
            "https://github.com/MetaCubeX/mihomo/releases/download/Prerelease-Alpha/mihomo-darwin-arm64-go122-alpha-65f9593.gz")
    }

    func testAlphaRejectsOtherReleaseTag() {
        let release = Self.release(tag: "Prerelease-Alpha2", assetNames: ["mihomo-darwin-arm64-alpha-65f9593.gz"])

        XCTAssertThrowsError(try CoreInstallationService.makeCandidate(
            from: release, channel: .alpha, architecture: .arm64))
        { error in
            XCTAssertEqual(error as? CoreInstallationError, .unexpectedTag("Prerelease-Alpha2"))
        }
    }

    // MARK: - Supply-chain checks

    func testDownloadAddressMustMatchOfficialReleaseExactly() {
        var release = Self.release(tag: "v1.19.36", assetNames: ["mihomo-darwin-arm64-v1.19.36.gz"])
        release = GitHubRelease(tagName: release.tagName, prerelease: false, assets: release.assets.map {
            GitHubReleaseAsset(
                name: $0.name, digest: $0.digest,
                browserDownloadURL: "https://mirror.example.com/mihomo-darwin-arm64-v1.19.36.gz")
        })

        XCTAssertThrowsError(try CoreInstallationService.makeCandidate(
            from: release, channel: .stable, architecture: .arm64))
        { error in
            XCTAssertEqual(error as? CoreInstallationError, .downloadURLMismatch)
        }
    }

    func testDigestMustBeSha256Hex() {
        for (digest, expected) in [
            (nil, CoreInstallationError.digestUnavailable("mihomo-darwin-arm64-v1.19.36.gz")),
            ("sha256:abc", CoreInstallationError.digestMalformed("sha256:abc")),
            ("md5:\(Self.digestOf(1))", CoreInstallationError.digestMalformed("md5:\(Self.digestOf(1))")),
        ] {
            let asset = GitHubReleaseAsset(
                name: "mihomo-darwin-arm64-v1.19.36.gz", digest: digest,
                browserDownloadURL: "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz")
            let release = GitHubRelease(tagName: "v1.19.36", prerelease: false, assets: [asset])

            XCTAssertThrowsError(try CoreInstallationService.makeCandidate(
                from: release, channel: .stable, architecture: .arm64))
            { error in
                XCTAssertEqual(error as? CoreInstallationError, expected)
            }
        }
    }

    // MARK: - Already current

    func testAlreadyCurrentComparesSemanticallyForStable() {
        let newer = Self.candidate(channel: .stable, version: "v1.19.36")
        let older = Self.candidate(channel: .stable, version: "v1.19.34")

        XCTAssertEqual(CoreInstallationService.isAlreadyCurrent(candidate: newer, runningVersion: "v1.19.34"), false)
        XCTAssertEqual(CoreInstallationService.isAlreadyCurrent(candidate: older, runningVersion: "v1.19.36"), true)
        XCTAssertEqual(CoreInstallationService.isAlreadyCurrent(candidate: older, runningVersion: "v1.19.34"), true)
    }

    func testAlreadyCurrentIsNotComparableAcrossChannels() {
        let stable = Self.candidate(channel: .stable, version: "v1.19.36")
        let alpha = Self.candidate(channel: .alpha, version: "alpha-65f9593")

        XCTAssertNil(CoreInstallationService.isAlreadyCurrent(candidate: stable, runningVersion: "alpha-65f9593"))
        XCTAssertNil(CoreInstallationService.isAlreadyCurrent(candidate: alpha, runningVersion: "v1.19.36"))
    }

    func testAlreadyCurrentComparesHashForAlpha() {
        let alpha = Self.candidate(channel: .alpha, version: "alpha-65f9593")

        XCTAssertEqual(
            CoreInstallationService.isAlreadyCurrent(candidate: alpha, runningVersion: "alpha-65f9593"),
            true)
        XCTAssertEqual(
            CoreInstallationService.isAlreadyCurrent(candidate: alpha, runningVersion: "alpha-aaaaaaa"),
            false)
    }

    // MARK: - gzip & Mach-O

    func testGunzipRestoresPayloadAndVerifiesChecksum() throws {
        let payload = try CoreInstallationService.gunzip(Self.arm64Gz)

        XCTAssertEqual(payload.count, 4096 + 64 + 70)
        try CoreInstallationService.validateMachO(payload[4096..<4096 + 64], architecture: .arm64)
    }

    func testGunzipRejectsCorruptedArchive() {
        var corrupted = Self.arm64Gz
        corrupted[corrupted.count - 6] ^= 0xFF

        XCTAssertThrowsError(try CoreInstallationService.gunzip(corrupted)) { error in
            XCTAssertEqual(error as? CoreInstallationError, .decompressionFailed)
        }
        XCTAssertThrowsError(try CoreInstallationService.gunzip(Data("not gzip".utf8)))
    }

    func testMachOValidationChecksArchitectureAndExecutableType() throws {
        let amd64Payload = try CoreInstallationService.gunzip(Self.amd64Gz)[16...]
        let dylibPayload = try CoreInstallationService.gunzip(Self.dylibGz)[16...]

        try CoreInstallationService.validateMachO(amd64Payload, architecture: .amd64)
        XCTAssertThrowsError(try CoreInstallationService.validateMachO(amd64Payload, architecture: .arm64))
        XCTAssertThrowsError(try CoreInstallationService.validateMachO(dylibPayload, architecture: .arm64))
        XCTAssertThrowsError(try CoreInstallationService.validateMachO(Data([0x00, 0x01]), architecture: .arm64))
    }

    // MARK: - Staging through the network stub

    func testStageDownloadsVerifiesAndWritesExecutable() async throws {
        let stub = InstallationStubProtocol()
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: Self.exeGz)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("stage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let progress = ProgressRecorder()

        let binary = try await Self.service(stub).stage(
            Self.candidate(channel: .stable, version: "v1.19.36", sha256: Self.exeGzSHA256),
            in: directory, progress: { progress.record($0) })

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: binary.path))
        XCTAssertEqual(binary.lastPathComponent, "mihomo")
        XCTAssertEqual(try Data(contentsOf: binary).count, Self.exeGzPayloadSize)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("mihomo.gz").path))
        XCTAssertEqual(progress.values.last?.fraction, 1)
    }

    func testStageRejectsDigestMismatchAndCleansDirectory() async {
        let stub = InstallationStubProtocol()
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: Self.arm64Gz)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("stage-\(UUID().uuidString)")

        do {
            _ = try await Self.service(stub).stage(
                Self.candidate(channel: .stable, version: "v1.19.36", sha256: Self.digestOf(9)), in: directory)
            XCTFail("摘要不符应抛错")
        } catch {
            guard case let CoreInstallationError.digestMismatch(expected, _) = error else {
                return XCTFail("错误类型不符：\(error)")
            }
            XCTAssertEqual(expected, Self.digestOf(9))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path), "失败后暂存目录应清理")
    }

    func testStageRejectsPayloadForOtherArchitecture() async {
        let stub = InstallationStubProtocol()
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: Self.amd64Gz)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("stage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }

        do {
            _ = try await Self.service(stub).stage(
                Self.candidate(channel: .stable, version: "v1.19.36", sha256: Self.sha256Hex(Self.amd64Gz)),
                in: directory)
            XCTFail("架构不符应抛错")
        } catch {
            guard case CoreInstallationError.invalidMachO = error else { return XCTFail("错误类型不符：\(error)") }
        }
    }

    func testLatestCandidateFetchesAlphaReleaseFromFixedTag() async throws {
        let stub = InstallationStubProtocol()
        stub.route(
            "api.github.com/repos/MetaCubeX/mihomo/releases/tags/Prerelease-Alpha",
            json: ["tag_name": "Prerelease-Alpha", "prerelease": true, "assets": [
                [
                    "name": "mihomo-darwin-arm64-alpha-65f9593.gz",
                    "digest": "sha256:\(Self.digestOf(3))",
                    "browser_download_url":
                        "https://github.com/MetaCubeX/mihomo/releases/download/Prerelease-Alpha/mihomo-darwin-arm64-alpha-65f9593.gz",
                ],
            ]])

        let candidate = try await Self.service(stub).latestCandidate(channel: .alpha, architecture: .arm64)

        XCTAssertEqual(candidate.version, "alpha-65f9593")
        XCTAssertEqual(stub.requestedPaths, ["/repos/MetaCubeX/mihomo/releases/tags/Prerelease-Alpha"])
    }

    func testLatestCandidateSurfacesHTTPFailure() async {
        let stub = InstallationStubProtocol()
        stub.route("api.github.com/repos/MetaCubeX/mihomo/releases/latest", status: 403, data: Data())

        do {
            _ = try await Self.service(stub).latestCandidate(channel: .stable, architecture: .arm64)
            XCTFail("接口失败应抛错")
        } catch {
            XCTAssertEqual(error as? CoreInstallationError, .statusCode(403))
        }
    }

    // MARK: - Helpers

    private static func service(_ stub: InstallationStubProtocol) -> CoreInstallationService {
        CoreInstallationService(session: stub.makeSession())
    }

    private static func digestOf(_ index: Int) -> String {
        String(repeating: String(index), count: 64)
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func candidate(
        channel: CoreReleaseChannel,
        version: String,
        sha256: String) -> CoreReleaseCandidate
    {
        let name = "mihomo-darwin-arm64-\(version).gz"
        let tag = channel == .alpha ? CoreReleaseChannel.alphaReleaseTag : version
        return CoreReleaseCandidate(
            channel: channel, version: version, architecture: .arm64,
            downloadURL: URL(string: "https://github.com/MetaCubeX/mihomo/releases/download/\(tag)/\(name)")!,
            sha256: sha256)
    }

    private static func candidate(channel: CoreReleaseChannel, version: String) -> CoreReleaseCandidate {
        self.candidate(channel: channel, version: version, sha256: self.digestOf(0))
    }

    private static func release(tag: String, assetNames: [String]) -> GitHubRelease {
        GitHubRelease(
            tagName: tag,
            prerelease: tag == CoreReleaseChannel.alphaReleaseTag,
            assets: assetNames.enumerated()
                .map { index, name in
                    GitHubReleaseAsset(
                        name: name, digest: "sha256:\(Self.digestOf(index))",
                        browserDownloadURL: "https://github.com/MetaCubeX/mihomo/releases/download/\(tag)/\(name)")
                })
    }
}

private final class ProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [CoreDownloadProgress] = []

    var values: [CoreDownloadProgress] {
        self.lock.withLock { self.stored }
    }

    func record(_ value: CoreDownloadProgress) {
        self.lock.withLock { self.stored.append(value) }
    }
}

/// 按「主机＋路径」路由的拦截桩。
private final class InstallationStubProtocol: URLProtocol {
    private struct Route {
        let status: Int
        let data: Data
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var routes: [String: Route] = [:]
    private nonisolated(unsafe) static var requested: [String] = []

    var requestedPaths: [String] {
        Self.lock.withLock { Self.requested }
    }

    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [InstallationStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    func route(_ hostAndPath: String, status: Int = 200, data: Data) {
        Self.lock.withLock { Self.routes[hostAndPath] = Route(status: status, data: data) }
    }

    func route(_ hostAndPath: String, json: [String: Any]) {
        // swiftlint:disable:next force_try
        self.route(hostAndPath, data: try! JSONSerialization.data(withJSONObject: json))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let key = "\(url.host ?? "")\(url.path)"
        let route = Self.lock.withLock { () -> Route? in
            Self.requested.append(url.path)
            return Self.routes[key]
        }
        let response = HTTPURLResponse(
            url: url, statusCode: route?.status ?? 404, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Length": String(route?.data.count ?? 0)])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if let data = route?.data, !data.isEmpty {
            client.urlProtocol(self, didLoad: data)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
