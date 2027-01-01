import CryptoKit
import Foundation
import XCTest
@testable import ClashBar

/// 件A 接入件B 的下载约束（CORE_UPGRADE_SPEC r10）：限制响应体与解压大小、
/// 不信任 Content-Length 做无界预分配、进度按显示变化合并、不明长度不定进度。
final class CoreInstallationDownloadLimitsTests: XCTestCase {
    private static let exeGz = Data(
        base64Encoded: "H4sIAAAAAAAC/zv/6+0/HgYGRgYgYGIYBaNgFIwCBChIrMzJT0yhkAIALTngHWYEAAA=")!
    private static let exeGzSHA256 = "f2bc590dbd6a93321c5b5bc363c0529aa836fcbb2b1007ff246bac18db216679"

    private func candidate(sha256: String) -> CoreReleaseCandidate {
        CoreReleaseCandidate(
            channel: .stable, version: "v1.19.36", architecture: .arm64,
            downloadURL: URL(
                string: "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz")!,
            sha256: sha256)
    }

    private func stageDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("limits-\(UUID().uuidString)")
    }

    /// 响应体超过上限立即拒绝并清理暂存目录。
    func testOversizedResponseBodyIsRejected() async {
        let stub = InstallationLimitsStubProtocol()
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: Data(repeating: 0x41, count: 4096),
            contentLength: 4096)
        let directory = self.stageDirectory()
        let service = CoreInstallationService(
            session: stub.makeSession(), fileManager: .default, maxArchiveBytes: 1024)

        do {
            _ = try await service.stage(self.candidate(sha256: "whatever"), in: directory)
            XCTFail("响应体超限应抛错")
        } catch {
            guard case CoreInstallationError.responseTooLarge = error else {
                return XCTFail("错误类型不符：\(error)")
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path), "失败后清理暂存目录")
    }

    /// 解压产物超过上限拒绝。
    func testOversizedDecompressedPayloadIsRejected() throws {
        // 夹具解压后约 1.1KB：把解压上限压到 256 字节。
        XCTAssertThrowsError(
            try CoreInstallationService.gunzip(
                Self.exeGz, maxOutputBytes: 256))
        { error in
            guard case CoreInstallationError.decompressedTooLarge = error else {
                return XCTFail("错误类型不符：\(error)")
            }
        }
        XCTAssertNoThrow(try CoreInstallationService.gunzip(Self.exeGz, maxOutputBytes: 4096))
    }

    /// 进度回调按显示进度变化合并：逐字节读取不逐次投递。
    func testProgressCallbacksAreCoalesced() async {
        let stub = InstallationLimitsStubProtocol()
        let body = Data(repeating: 0x42, count: 2048)
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: body, contentLength: 2048)
        let directory = self.stageDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let recorder = LimitsProgressRecorder()

        // 摘要不符也无妨：进度在下载阶段已投递，失败路径照清暂存。
        _ = try? await CoreInstallationService(session: stub.makeSession())
            .stage(self.candidate(sha256: Self.digestOf(9)), in: directory) { recorder.record($0) }

        // 2048 字节逐字节读取：按 2% 显示进度合并后回调次数应远小于字节数，且末次 fraction 为 1。
        XCTAssertLessThan(recorder.values.count * 20, 2048, "进度应按显示变化合并投递")
        XCTAssertEqual(recorder.values.last?.fraction, 1)
    }

    /// 不明长度（无可信 Content-Length）：不定进度，不显示伪百分比。
    func testUnknownLengthReportsIndeterminateProgress() async throws {
        let stub = InstallationLimitsStubProtocol()
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: Self.exeGz,
            contentLength: nil,
            declaredContentLength: -1)
        let directory = self.stageDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let recorder = LimitsProgressRecorder()

        let binary = try await CoreInstallationService(session: stub.makeSession())
            .stage(self.candidate(sha256: Self.exeGzSHA256), in: directory) { recorder.record($0) }

        XCTAssertNotNil(binary)
        XCTAssertFalse(recorder.values.isEmpty)
        XCTAssertTrue(
            recorder.values.allSatisfy { $0.totalBytes == nil },
            "不明长度不得显示伪百分比")
        XCTAssertNil(recorder.values.first?.fraction)
    }

    /// Content-Length 报超大值：不做无界预分配，按实际字节收口。
    func testUntrustedContentLengthDoesNotBlowUp() async throws {
        let stub = InstallationLimitsStubProtocol()
        let body = Data(repeating: 0x43, count: 512)
        stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: body,
            contentLength: 512,
            declaredContentLength: Int64.max)
        let directory = self.stageDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        // 摘要不符 → 拒绝；关键是超大 Content-Length 不导致崩溃或无界分配。
        do {
            _ = try await CoreInstallationService(session: stub.makeSession())
                .stage(self.candidate(sha256: Self.digestOf(9)), in: directory)
            XCTFail("摘要不符应抛错")
        } catch {
            guard case CoreInstallationError.digestMismatch = error else {
                return XCTFail("错误类型不符：\(error)")
            }
        }
    }

    private static func digestOf(_ index: Int) -> String {
        String(repeating: String(index), count: 64)
    }
}

private final class LimitsProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [CoreDownloadProgress] = []

    var values: [CoreDownloadProgress] {
        self.lock.withLock { self.stored }
    }

    func record(_ value: CoreDownloadProgress) {
        self.lock.withLock { self.stored.append(value) }
    }
}

/// 可指定响应头形态（真实 Content-Length／声明值分离）的拦截桩。
private final class InstallationLimitsStubProtocol: URLProtocol {
    private struct Route {
        let status: Int
        let data: Data
        let contentLength: Int?
        let declaredContentLength: Int64?
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var routes: [String: Route] = [:]

    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [InstallationLimitsStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    func route(
        _ hostAndPath: String,
        status: Int = 200,
        data: Data,
        contentLength: Int?,
        declaredContentLength: Int64? = nil)
    {
        Self.lock.withLock {
            Self.routes[hostAndPath] = Route(
                status: status, data: data, contentLength: contentLength, declaredContentLength: declaredContentLength)
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let key = "\(url.host ?? "")\(url.path)"
        let route = Self.lock.withLock { Self.routes[key] }
        var headers = ["Content-Type": "application/octet-stream"]
        if let length = route?.declaredContentLength ?? route?.contentLength.map(Int64.init) {
            headers["Content-Length"] = String(length)
        }
        let response = HTTPURLResponse(
            url: url, statusCode: route?.status ?? 404, httpVersion: "HTTP/1.1", headerFields: headers)!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if let data = route?.data, !data.isEmpty {
            client.urlProtocol(self, didLoad: data)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
