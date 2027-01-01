import Foundation

enum AppReleaseServiceError: Error {
    case invalidResponse
    case statusCode(Int)
}

enum AppReleaseService {
    /// 用列表端点而非 /releases/latest：latest 只排除 prerelease/draft，不区分平台——
    /// Windows 发版（win-v*，含 exe/zip 资产）较新时会被误报为 macOS 的新版本。
    /// 这里按 DMG 资产过滤出 macOS 可用的最新稳定发版。列表按创建时间倒序，beta 通道
    /// 的 prerelease 会占列表位，per_page 拉满 100 防正式发版被挤出首页。
    private static let releasesURL =
        URL(string: "https://api.github.com/repos/believems/ClashBarX/releases?per_page=100")!

    static func fetchLatestRelease(currentVersion: String) async throws -> AppReleaseInfo {
        var request = URLRequest(url: Self.releasesURL)
        request.timeoutInterval = 8
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("ClashBar/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let session = Self.makeSession()
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppReleaseServiceError.invalidResponse
        }
        guard 200..<300 ~= httpResponse.statusCode else {
            throw AppReleaseServiceError.statusCode(httpResponse.statusCode)
        }

        let releases = try JSONDecoder().decode([AppReleaseInfo].self, from: data)
        guard let latest = Self.pickLatestMacRelease(from: releases) else {
            throw AppReleaseServiceError.invalidResponse
        }
        return latest
    }

    /// 列表顺序是创建时间倒序而非版本号序——发版失败重跑、draft 转正式、发版中途插
    /// 热修都会让低版本排在高版本之前，取首个匹配会漏报新发版（提示停留在旧版本）；
    /// 过滤后在候选里取版本号最高。tag 解析失败的发版不参与比较（保持列表序先者）。
    static func pickLatestMacRelease(from releases: [AppReleaseInfo]) -> AppReleaseInfo? {
        releases
            .filter { !$0.isDraft && !$0.isPrerelease && $0.hasMacInstaller }
            .max { lhs, rhs in
                guard let left = AppSemanticVersion(lhs.tagName),
                      let right = AppSemanticVersion(rhs.tagName)
                else {
                    return false
                }
                return left < right
            }
    }

    private static func makeSession() -> URLSession {
        URLSessionFactory.makeEphemeralSession(options: .init(
            timeoutIntervalForRequest: 8,
            timeoutIntervalForResource: 15))
    }
}
