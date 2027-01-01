import Compression
import CryptoKit
import Foundation

enum CoreReleaseChannel: String, CaseIterable, Codable, Sendable {
    case stable
    case alpha

    /// Alpha 是固定的滚动发布，稳定版走 `releases/latest`。
    static let alphaReleaseTag = "Prerelease-Alpha"
}

enum CoreArchitecture: String, Sendable {
    case arm64
    case amd64

    static var current: CoreArchitecture {
        #if arch(arm64)
        .arm64
        #else
        .amd64
        #endif
    }

    var machOCpuType: UInt32 {
        self == .arm64 ? 0x0100_000C : 0x0100_0007
    }

    /// 按运行架构逐序取首个存在者；不选 v2/v3 微架构版，兼顾 macOS 13 老机型。
    var assetNamePrefixes: [String] {
        switch self {
        case .arm64: ["mihomo-darwin-arm64-go122-", "mihomo-darwin-arm64-"]
        case .amd64: ["mihomo-darwin-amd64-", "mihomo-darwin-amd64-compatible-"]
        }
    }
}

/// 一次可下载的官方内核：版本标识、架构、官方下载地址与摘要。
struct CoreReleaseCandidate: Equatable, Sendable {
    let channel: CoreReleaseChannel
    /// 稳定版为 tag（`v1.19.36`），Alpha 为 `alpha-<hash>`。
    let version: String
    let architecture: CoreArchitecture
    let downloadURL: URL
    let sha256: String
}

enum CoreInstallationError: Error, Equatable, LocalizedError {
    case invalidResponse
    case statusCode(Int)
    case unexpectedTag(String)
    case assetNotFound(channel: CoreReleaseChannel, architecture: CoreArchitecture)
    case downloadURLMismatch
    case digestUnavailable(String)
    case digestMalformed(String)
    case digestMismatch(expected: String, actual: String)
    case decompressionFailed
    case invalidMachO(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "The GitHub release response could not be read."
        case let .statusCode(code):
            "GitHub returned HTTP \(code)."
        case let .unexpectedTag(tag):
            "Unexpected release tag: \(tag)."
        case let .assetNotFound(channel, architecture):
            "No mihomo \(channel.rawValue) asset for \(architecture.rawValue)."
        case .downloadURLMismatch:
            "The download address does not match the official release."
        case let .digestUnavailable(asset):
            "Release asset \(asset) has no SHA-256 digest."
        case let .digestMalformed(digest):
            "Release asset digest is not a SHA-256 value: \(digest)."
        case let .digestMismatch(expected, actual):
            "Downloaded file does not match the release digest (expected \(expected), got \(actual))."
        case .decompressionFailed:
            "The downloaded archive could not be decompressed."
        case let .invalidMachO(reason):
            "The downloaded file is not a usable mihomo executable: \(reason)."
        }
    }
}

/// 件A：从 mihomo 官方 GitHub Releases 查询、下载并校验内核，暂存到指定目录。
/// 只做可单测的原语；换芯、起核、回滚的编排在 AppViewModel+CoreTransaction。
struct CoreInstallationService {
    static let repository = "MetaCubeX/mihomo"
    static let downloadBase = "https://github.com/\(Self.repository)/releases/download"

    let session: URLSession
    let fileManager: FileManager

    init(
        session: URLSession = URLSessionFactory.makeEphemeralSession(options: .init(
            timeoutIntervalForRequest: 30,
            timeoutIntervalForResource: 600)),
        fileManager: FileManager = .default)
    {
        self.session = session
        self.fileManager = fileManager
    }

    // MARK: - Release lookup

    static func releaseAPIURL(channel: CoreReleaseChannel) -> URL {
        let path = channel == .alpha ? "tags/\(CoreReleaseChannel.alphaReleaseTag)" : "latest"
        return URL(string: "https://api.github.com/repos/\(Self.repository)/releases/\(path)")!
    }

    func latestCandidate(
        channel: CoreReleaseChannel, architecture: CoreArchitecture = .current) async throws -> CoreReleaseCandidate
    {
        var request = URLRequest(url: Self.releaseAPIURL(channel: channel))
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("ClashBar", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await self.session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw CoreInstallationError.invalidResponse }
        guard 200..<300 ~= httpResponse.statusCode
        else { throw CoreInstallationError.statusCode(httpResponse.statusCode) }
        let release: GitHubRelease
        do {
            release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        } catch {
            throw CoreInstallationError.invalidResponse
        }
        return try Self.makeCandidate(from: release, channel: channel, architecture: architecture)
    }

    static func makeCandidate(
        from release: GitHubRelease, channel: CoreReleaseChannel, architecture: CoreArchitecture) throws
        -> CoreReleaseCandidate
    {
        switch channel {
        case .stable:
            guard release.tagName.wholeMatch(of: /^v\d+\.\d+\.\d+$/) != nil else {
                throw CoreInstallationError.unexpectedTag(release.tagName)
            }
            let asset = try Self.stableAsset(assets: release.assets, tag: release.tagName, architecture: architecture)
            return try Self.candidate(
                channel: channel,
                version: release.tagName,
                releaseTag: release.tagName,
                asset: asset,
                architecture: architecture)
        case .alpha:
            guard release.tagName == CoreReleaseChannel.alphaReleaseTag else {
                throw CoreInstallationError.unexpectedTag(release.tagName)
            }
            let (asset, hash) = try Self.alphaAsset(assets: release.assets, architecture: architecture)
            return try Self.candidate(
                channel: channel,
                version: "alpha-\(hash)",
                releaseTag: release.tagName,
                asset: asset,
                architecture: architecture)
        }
    }

    private static func stableAsset(assets: [GitHubReleaseAsset], tag: String, architecture: CoreArchitecture)
        throws -> GitHubReleaseAsset
    {
        for prefix in architecture.assetNamePrefixes {
            let name = "\(prefix)\(tag).gz"
            if let asset = assets.first(where: { $0.name == name }) { return asset }
        }
        throw CoreInstallationError.assetNotFound(channel: .stable, architecture: architecture)
    }

    private static func alphaAsset(assets: [GitHubReleaseAsset], architecture: CoreArchitecture)
        throws -> (GitHubReleaseAsset, String)
    {
        for prefix in architecture.assetNamePrefixes {
            for asset in assets where asset.name.hasPrefix(prefix) && asset.name.hasSuffix(".gz") {
                let middle = asset.name.dropFirst(prefix.count).dropLast(".gz".count)
                guard middle.hasPrefix("alpha-") else { continue }
                let hash = middle.dropFirst("alpha-".count)
                guard !hash.isEmpty, hash.allSatisfy(\.isHexDigit) else { continue }
                return (asset, String(hash))
            }
        }
        throw CoreInstallationError.assetNotFound(channel: .alpha, architecture: architecture)
    }

    private static func candidate(
        channel: CoreReleaseChannel,
        version: String,
        releaseTag: String,
        asset: GitHubReleaseAsset,
        architecture: CoreArchitecture) throws -> CoreReleaseCandidate
    {
        let officialURL = "\(Self.downloadBase)/\(releaseTag)/\(asset.name)"
        guard asset.browserDownloadURL == officialURL else { throw CoreInstallationError.downloadURLMismatch }
        guard let digest = asset.digest else { throw CoreInstallationError.digestUnavailable(asset.name) }
        guard digest.hasPrefix("sha256:"), digest.count == "sha256:".count + 64,
              digest.dropFirst("sha256:".count).allSatisfy(\.isHexDigit)
        else {
            throw CoreInstallationError.digestMalformed(digest)
        }
        let sha256 = String(digest.dropFirst("sha256:".count)).lowercased()
        guard let url = URL(string: officialURL) else { throw CoreInstallationError.downloadURLMismatch }
        return CoreReleaseCandidate(
            channel: channel, version: version, architecture: architecture, downloadURL: url, sha256: sha256)
    }

    /// 「已是最新」：稳定版比语义版本；Alpha 比资产名哈希与运行中内核自报的哈希；跨通道不做比较（返回 nil）。
    static func isAlreadyCurrent(candidate: CoreReleaseCandidate, runningVersion: String) -> Bool? {
        switch candidate.channel {
        case .stable:
            guard !runningVersion.hasPrefix("alpha-"),
                  let candidateVersion = AppSemanticVersion(candidate.version),
                  let runningSemVersion = AppSemanticVersion(runningVersion)
            else { return nil }
            return !(candidateVersion > runningSemVersion)
        case .alpha:
            guard let match = runningVersion.wholeMatch(of: /^alpha-([0-9a-f]+)$/) else { return nil }
            return String(match.1) == String(candidate.version.dropFirst("alpha-".count))
        }
    }

    // MARK: - Download & verify

    /// 下载候选内核到暂存目录，校验后写出可执行文件并返回其路径；任一步失败都清掉整个暂存目录。
    func stage(
        _ candidate: CoreReleaseCandidate,
        in directory: URL,
        progress: (@Sendable (Double) -> Void)? = nil) async throws -> URL
    {
        try self.fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let archive = try await self.download(candidate, to: directory, progress: progress)
            let payload = try Self.gunzip(archive)
            try Self.validateMachO(payload, architecture: candidate.architecture)
            let binary = directory.appendingPathComponent("mihomo")
            try payload.write(to: binary, options: .atomic)
            try self.fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
            return binary
        } catch {
            try? self.fileManager.removeItem(at: directory)
            throw error
        }
    }

    private func download(
        _ candidate: CoreReleaseCandidate, to directory: URL, progress: (@Sendable (Double) -> Void)?) async throws
        -> Data
    {
        var request = URLRequest(url: candidate.downloadURL)
        request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await self.session.bytes(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw CoreInstallationError.invalidResponse }
        guard 200..<300 ~= httpResponse.statusCode
        else { throw CoreInstallationError.statusCode(httpResponse.statusCode) }
        let expected = max(0, httpResponse.expectedContentLength)
        var data = Data()
        data.reserveCapacity(Int(expected))
        for try await byte in bytes {
            data.append(byte)
            try Task.checkCancellation()
            if let progress, expected > 0 {
                progress(min(1, Double(data.count) / Double(expected)))
            }
        }
        let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard actual == candidate.sha256 else {
            throw CoreInstallationError.digestMismatch(expected: candidate.sha256, actual: actual)
        }
        return data
    }

    // MARK: - gzip

    /// 按 RFC 1952 解 gzip：校验头、跳过可选字段、原始 deflate 解压、校验 CRC32 与长度。
    static func gunzip(_ data: Data) throws -> Data {
        let start = data.startIndex
        guard data.count >= 18, data[start] == 0x1F, data[start + 1] == 0x8B, data[start + 2] == 8 else {
            throw CoreInstallationError.decompressionFailed
        }
        let flags = data[start + 3]
        var offset = start + 10
        let end = data.endIndex
        if flags & 0x04 != 0 {
            guard offset + 2 <= end else { throw CoreInstallationError.decompressionFailed }
            let extraLength = Int(data[offset]) | Int(data[offset + 1]) << 8
            offset += 2 + extraLength
        }
        for flag in [UInt8(0x08), UInt8(0x10)] where flags & flag != 0 {
            while offset < end, data[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flags & 0x02 != 0 { offset += 2 }
        guard offset <= end - 8 else { throw CoreInstallationError.decompressionFailed }
        let trailer = end - 8
        let expectedCRC = Self.readLE32(data, at: trailer)
        let expectedSize = Self.readLE32(data, at: trailer + 4)
        // Data 切片的 withUnsafeBytes 给出的是整段存储的指针，须先拷成独立数据再解压。
        let payload = try Self.inflateRaw(Data(data[offset..<trailer]))
        guard Self.crc32(payload) == expectedCRC, UInt32(truncatingIfNeeded: payload.count) == expectedSize else {
            throw CoreInstallationError.decompressionFailed
        }
        return payload
    }

    private static func inflateRaw(_ input: Data) throws -> Data {
        // C 结构体的指针字段不可为空，先给占位指针；紧随其后的 stream_init 会整体重写。
        let placeholder = UnsafeMutablePointer<UInt8>.allocate(capacity: 1)
        defer { placeholder.deallocate() }
        var stream = compression_stream(
            dst_ptr: placeholder, dst_size: 0, src_ptr: UnsafePointer(placeholder), src_size: 0, state: nil)
        guard compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK
        else {
            throw CoreInstallationError.decompressionFailed
        }
        defer { compression_stream_destroy(&stream) }

        let outputCapacity = 1 << 16
        var buffer = [UInt8](repeating: 0, count: outputCapacity)
        var output = Data()
        return try input.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Data in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return Data() }
            var consumed = 0
            while true {
                let available = input.count - consumed
                stream.src_ptr = base + consumed
                stream.src_size = available
                let finalize = available == 0
                let status = buffer
                    .withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) -> compression_status in
                        guard let destinationBase = destination.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
                            return COMPRESSION_STATUS_ERROR
                        }
                        stream.dst_ptr = destinationBase
                        stream.dst_size = outputCapacity
                        return compression_stream_process(
                            &stream,
                            finalize ? Int32(COMPRESSION_STREAM_FINALIZE.rawValue) : 0)
                    }
                // 接口返回后两个长度字段都是「剩余量」：已消费＝可用−剩余，已写出＝容量−剩余。
                let consumedNow = available - Int(stream.src_size)
                let written = outputCapacity - Int(stream.dst_size)
                consumed += consumedNow
                output.append(buffer, count: written)
                if status == COMPRESSION_STATUS_END { break }
                guard status == COMPRESSION_STATUS_OK else { throw CoreInstallationError.decompressionFailed }
                guard consumedNow > 0 || written > 0 else { break }
            }
            return output
        }
    }

    private static let crcTable: [UInt32] = (0..<256).map { index -> UInt32 in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = value & 1 != 0 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1
        }
        return value
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            for byte in raw.bindMemory(to: UInt8.self) {
                crc = Self.crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
            }
        }
        return crc ^ 0xFFFF_FFFF
    }

    // MARK: - Mach-O

    private static let machOHeaderSize = 32
    private static let machOMagic64: UInt32 = 0xFEED_FACF
    private static let machOExecuteType: UInt32 = 2

    static func validateMachO(_ data: Data, architecture: CoreArchitecture) throws {
        guard data.count >= self.machOHeaderSize else { throw CoreInstallationError.invalidMachO("file too small") }
        guard self.readLE32(data, at: data.startIndex) == self.machOMagic64 else {
            throw CoreInstallationError.invalidMachO("not a 64-bit Mach-O executable")
        }
        let cpuType = Self.readLE32(data, at: data.startIndex + 4)
        guard cpuType == architecture.machOCpuType else {
            throw CoreInstallationError.invalidMachO("built for a different architecture")
        }
        guard Self.readLE32(data, at: data.startIndex + 12) == Self.machOExecuteType else {
            throw CoreInstallationError.invalidMachO("not an executable")
        }
    }

    private static func readLE32(_ data: Data, at index: Int) -> UInt32 {
        (0..<4).reduce(UInt32(0)) { $0 | UInt32(data[index + $1]) << (8 * UInt32($1)) }
    }
}

// MARK: - GitHub release payloads

struct GitHubReleaseAsset: Decodable, Equatable, Sendable {
    let name: String
    let digest: String?
    let browserDownloadURL: String

    enum CodingKeys: String, CodingKey {
        case name, digest
        case browserDownloadURL = "browser_download_url"
    }
}

struct GitHubRelease: Decodable, Equatable, Sendable {
    let tagName: String
    let prerelease: Bool
    let assets: [GitHubReleaseAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name", prerelease, assets
    }
}
