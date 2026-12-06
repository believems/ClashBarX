import Foundation
import XCTest
@testable import ClashBar

/// 双平台发版线共用后，更新检查必须按平台资产过滤（回归：Windows 发版较新时
/// /releases/latest 会被 macOS 误报为新版本）。
final class AppReleaseInfoTests: XCTestCase {
    private func decode(_ json: String) throws -> AppReleaseInfo {
        try JSONDecoder().decode(AppReleaseInfo.self, from: Data(json.utf8))
    }

    func testHasMacInstallerRequiresDmgAsset() throws {
        let mac = try self.decode("""
        {"tag_name":"v1.0.1","name":"ClashBarX 1.0.1","html_url":"https://example.com/r",
         "draft":false,"prerelease":false,
         "assets":[{"name":"ClashBarX-1.0.1-apple-silicon.dmg","browser_download_url":"https://example.com/a.dmg"}]}
        """)
        XCTAssertTrue(mac.hasMacInstaller)

        let windows = try self.decode("""
        {"tag_name":"win-v1.0.0","name":"ClashBarX for Windows 1.0.0","html_url":"https://example.com/w",
         "draft":false,"prerelease":false,
         "assets":[{"name":"ClashBarX-1.0.0-setup.exe","browser_download_url":"https://example.com/a.exe"}]}
        """)
        XCTAssertFalse(windows.hasMacInstaller)
    }

    func testEmptyAssetsIsNotMacInstaller() throws {
        let empty = try self.decode("""
        {"tag_name":"v1.0.0","name":"n","html_url":"https://example.com",
         "draft":false,"prerelease":false,"assets":[]}
        """)
        XCTAssertFalse(empty.hasMacInstaller)
    }

    private func release(
        tag: String,
        draft: Bool = false,
        prerelease: Bool = false,
        mac: Bool = true
    ) -> AppReleaseInfo {
        AppReleaseInfo(
            tagName: tag,
            name: nil,
            releaseURL: URL(string: "https://example.com/r")!,
            isDraft: draft,
            isPrerelease: prerelease,
            assets: mac
                ? [AppReleaseAsset(
                    name: "ClashBarX-apple-silicon.dmg",
                    browserDownloadURL: URL(string: "https://example.com/a.dmg")!)]
                : [])
    }

    /// 回归：GitHub 发版列表按创建时间倒序而非版本号序——发版失败重跑、draft 转正式、
    /// 发版中途插热修都会让低版本排在高版本之前，取首个匹配会漏报新发版。
    func testPickLatestMacReleasePrefersHighestVersionNotListOrder() {
        let releases = [
            self.release(tag: "v1.1.1"),
            self.release(tag: "v1.2.0"),
        ]
        XCTAssertEqual(AppReleaseService.pickLatestMacRelease(from: releases)?.tagName, "v1.2.0")
    }

    func testPickLatestMacReleaseSkipsPrereleaseDraftAndNonMac() {
        let releases = [
            self.release(tag: "v1.3.0", prerelease: true),
            self.release(tag: "v1.2.5", draft: true),
            self.release(tag: "v1.2.2", mac: false),
            self.release(tag: "v1.2.0"),
        ]
        XCTAssertEqual(AppReleaseService.pickLatestMacRelease(from: releases)?.tagName, "v1.2.0")
    }

    func testPickLatestMacReleaseReturnsNilWhenNothingUsable() {
        XCTAssertNil(AppReleaseService.pickLatestMacRelease(from: [self.release(tag: "v1.2.0", prerelease: true)]))
        XCTAssertNil(AppReleaseService.pickLatestMacRelease(from: []))
    }

    /// tag 解析失败的发版不参与比较，保持列表序先者。
    func testPickLatestMacReleaseKeepsEarlierReleaseWhenTagUnparseable() {
        let releases = [
            self.release(tag: "v1.2.0"),
            self.release(tag: "nightly"),
        ]
        XCTAssertEqual(AppReleaseService.pickLatestMacRelease(from: releases)?.tagName, "v1.2.0")
    }
}
