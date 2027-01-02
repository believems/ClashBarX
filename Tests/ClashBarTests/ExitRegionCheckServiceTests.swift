import Foundation
import XCTest
@testable import ClashBar

// MARK: - ExitRegionDecisionTests

/// 件E 判定纯函数：ChatGPT 支持地区清单、Claude 三态落点、Gemini 页面标志。
final class ExitRegionDecisionTests: XCTestCase {
    // MARK: ChatGPT

    func testChatGPTSupportedRegionIsAvailable() {
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "fl=abc\nloc=US\ncolo=LAX\n"),
            .available(region: "US"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=jp\n"),
            .available(region: "JP"))
    }

    /// 支持地区清单的补集＝受限（R8：清单外地区判受限，解析失败才归未知）。
    func testChatGPTUnsupportedRegionIsRestricted() {
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=CN\n"),
            .restricted(region: "CN"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=RU\n"),
            .restricted(region: "RU"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=HK\n"),
            .restricted(region: "HK"))
    }

    /// 取不到地区码（无 loc 行、占位值、长度不符）一律归「未知」而非「受限」。
    func testChatGPTTraceParsingFailuresAreUnknown() {
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: nil), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: ""), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "fl=abc\ncolo=LAX\n"), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "loc=XX\n"), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "loc=USA\n"), .unknown)
    }

    /// 支持地区清单与 OpenAI 官方支持国家与地区列表一致（2027-01 快照）。
    func testChatGPTSupportedRegionListCoversKnownRegions() {
        let regions = ExitRegionCheckConfig.chatgptSupportedRegions
        for expected in ["US", "GB", "JP", "DE", "TW", "SG", "AF", "AX"] {
            XCTAssertTrue(regions.contains(expected), "支持清单应包含 \(expected)")
        }
        for unexpected in ["CN", "RU", "HK", "MO", "BY", "IR", "KP", "SY", "CU"] {
            XCTAssertFalse(regions.contains(unexpected), "支持清单不应包含 \(unexpected)")
        }
        XCTAssertGreaterThanOrEqual(regions.count, 180)
    }

    // MARK: Claude（r20 修订 B：落点＋状态码＋验证标志三态细分）

    /// /login 落点 2xx＝可用（正常登录页即便内嵌验证组件也判可用，正文标志不参与）。
    func testClaudeLoginLandingWith2xxIsAvailable() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://claude.ai/login", statusCode: 200, body: "<html>login</html>")
        XCTAssertEqual(outcome.status, .available(region: nil))
        XCTAssertFalse(outcome.challengeRequired)
    }

    func testClaudeHomeLandingWith2xxIsAvailable() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://claude.ai/", statusCode: 200, body: nil)
        XCTAssertEqual(outcome.status, .available(region: nil))
        XCTAssertFalse(outcome.challengeRequired)
    }

    /// claude.ai 落点 403＋Cloudflare 验证标志＝可用且需人机验证（四个标志都识别）。
    func testClaude403WithChallengeMarkersIsAvailableWithChallenge() {
        for marker in ExitRegionCheckService.claudeChallengeMarkers {
            let outcome = ExitRegionCheckService.claudeStatus(
                landingURL: "https://claude.ai/login", statusCode: 403, body: "<html>\(marker)</html>")
            XCTAssertEqual(outcome.status, .available(region: nil), "标志 \(marker) 应判可用")
            XCTAssertTrue(outcome.challengeRequired, "标志 \(marker) 应判需人机验证")
        }
    }

    /// 403 无验证标志归未知。
    func testClaude403WithoutMarkersIsUnknown() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://claude.ai/login", statusCode: 403, body: "<html>Access denied</html>")
        XCTAssertEqual(outcome.status, .unknown)
        XCTAssertFalse(outcome.challengeRequired)
    }

    /// 429（限流≠人机验证）与 5xx 归未知，即便正文含验证标志。
    func testClaudeRateLimitAndServerErrorsAreUnknown() {
        for code in [429, 500, 503] {
            let outcome = ExitRegionCheckService.claudeStatus(
                landingURL: "https://claude.ai/", statusCode: code, body: "<html>cf-chl</html>")
            XCTAssertEqual(outcome.status, .unknown, "状态码 \(code) 应归未知")
            XCTAssertFalse(outcome.challengeRequired, "状态码 \(code) 不得判需人机验证")
        }
    }

    /// 官方受限页＝受限（challenge 恒为 false）。
    func testClaudeRestrictedLandingIsRestricted() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://www.anthropic.com/app-unavailable-in-region",
            statusCode: 200,
            body: nil)
        XCTAssertEqual(outcome.status, .restricted(region: nil))
        XCTAssertFalse(outcome.challengeRequired)
    }

    /// r20 修正批：受限页判定先于状态码（403 也判受限，不因状态码归未知）。
    func testClaudeRestrictedLandingWith403IsRestricted() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://www.anthropic.com/app-unavailable-in-region",
            statusCode: 403,
            body: "cf-chl")
        XCTAssertEqual(outcome.status, .restricted(region: nil))
        XCTAssertFalse(outcome.challengeRequired)
    }

    /// 其他域名落点（即便 2xx）与无响应归「未知」，不判成受限。
    func testClaudeOtherDomainOrMissingResponseIsUnknown() {
        let otherDomain = ExitRegionCheckService.claudeStatus(
            landingURL: "https://example.com/", statusCode: 200, body: nil)
        let missingLanding = ExitRegionCheckService.claudeStatus(
            landingURL: nil, statusCode: 200, body: nil)
        let missingStatus = ExitRegionCheckService.claudeStatus(
            landingURL: "https://claude.ai/", statusCode: nil, body: nil)
        XCTAssertEqual(otherDomain.status, .unknown)
        XCTAssertEqual(missingLanding.status, .unknown)
        XCTAssertEqual(missingStatus.status, .unknown)
        XCTAssertFalse(otherDomain.challengeRequired)
        XCTAssertFalse(missingLanding.challengeRequired)
        XCTAssertFalse(missingStatus.challengeRequired)
    }

    /// 2xx 正文含验证标志＝纯可用（标志只在 403 场景参与判定）。
    func testClaude2xxBodyWithMarkersStaysPlainAvailable() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://claude.ai/login", statusCode: 200, body: "<html>Just a moment</html>")
        XCTAssertEqual(outcome.status, .available(region: nil))
        XCTAssertFalse(outcome.challengeRequired)
    }

    /// r20 修正批：claude.ai 之外的子域落点（即便 2xx）归未知（锁主机精确匹配口径）。
    func testClaudeSubdomainLandingIsUnknown() {
        let outcome = ExitRegionCheckService.claudeStatus(
            landingURL: "https://www.claude.ai/", statusCode: 200, body: nil)
        XCTAssertEqual(outcome.status, .unknown)
        XCTAssertFalse(outcome.challengeRequired)
    }

    // MARK: Gemini（r20 修订 C：三字码归一为两字码）

    /// 三字码归一：已知对照归一两字码；未知三字码与非三字码原样返回。
    func testGeminiAlpha2CodeNormalization() {
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "USA"), "US")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "GBR"), "GB")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "TWN"), "TW")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "XYZ"), "XYZ", "未知三字码原样保留")
        let blockedNote = "blocked 清单三字码也入对照表"
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "CHN"), "CN", blockedNote)
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "RUS"), "RU")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "CUB"), "CU")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: "US"), "US", "非三字码原样返回")
        XCTAssertEqual(ExitRegionCheckService.geminiAlpha2Code(from: ""), "")
    }

    /// 页面三字码返回前归一为两字码（可用与受限行都归一）；
    /// blocked 判定用原始三字码。r20 修正批：对照表已覆盖 blocked
    /// 清单全部三字码（CHN→CN 等 8 项）。
    func testGeminiRegionFlagIsAlpha2() {
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: #"data=[,2,1,200,"USA",45631641,null,true,]"#),
            .available(region: "US"))
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: #"data=[,2,1,200,"HKG",45631641,null,true,]"#),
            .restricted(region: "HK"))
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: #"data=[,2,1,200,"XYZ",45631641,null,true,]"#),
            .available(region: "XYZ"), "未知三字码原样保留")
    }

    func testGeminiDenialTextIsRestricted() {
        let html = #"<div>Gemini isn't currently supported in your country</div>"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .restricted(region: nil))
    }

    /// r20 修正批：denial 文案分支同样走归一（页面三字码随受限返回两字码）。
    func testGeminiDenialTextWithRegionFlagIsRestrictedWithAlpha2() {
        let html = #"<div>Gemini isn't currently supported in your country</div>"#
            + #"data=[,2,1,200,"USA",45631641,null,true,]"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .restricted(region: "US"))
    }

    func testGeminiBlockedThreeLetterRegionIsRestricted() {
        let html = #"data=[,2,1,200,"CHN",45631641,null,true,]"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .restricted(region: "CN"))
        // blocked 判定用原始三字码、显示用两字码：RUS 命中 blocked 清单判受限，
        // 返回值归一为 RU（若实现误把归一后的两字码拿去判 blocked 会漏判受限）。
        let rusHTML = #"data=[,2,1,200,"RUS",45631641,null,true,]"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: rusHTML),
            .restricted(region: "RU"))
    }

    /// 取不到页面标志（空页、非 200）归「未知」，由视图层提示可能触发了 Google 验证。
    func testGeminiUnparseablePageIsUnknown() {
        XCTAssertEqual(ExitRegionCheckService.geminiStatus(statusCode: 200, html: nil), .unknown)
        XCTAssertEqual(ExitRegionCheckService.geminiStatus(statusCode: 200, html: ""), .unknown)
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 403, html: "<html>sorry</html>"),
            .unknown)
    }
}

// MARK: - ExitRegionCheckServiceTests

/// 件E 服务主体：网络经协议注入替身驱动，不访问真实网络。
final class ExitRegionCheckServiceTests: XCTestCase {
    /// 任何请求失败：三项 AI 判定与出口信息全部归「未知」（R8 失败不判受限）。
    func testAllFetchFailuresYieldUnknown() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.fail(host: "ipinfo.io")
        fetcher.fail(host: "chatgpt.com")
        fetcher.fail(host: "claude.ai")
        fetcher.fail(host: "gemini.google.com")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.chatgpt, .unknown)
        XCTAssertEqual(report.claude, .unknown)
        XCTAssertEqual(report.gemini, .unknown)
        XCTAssertEqual(report.exitInfo, .empty)
    }

    func testExitInfoParsesIPAPIPayload() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(
                #"{"status":"success","query":"203.0.113.7","countryCode":"US","city":"Los Angeles","as":"AS14061 DigitalOcean","hosting":true}"#
                    .utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(
            report.exitInfo,
            ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: "Los Angeles",
                org: "AS14061 DigitalOcean",
                isHosting: true))
        // 四项探测并行发起，主机顺序不定；主源成功时不得请求回退源。
        XCTAssertFalse(fetcher.requestedHosts.contains("ipinfo.io"))
    }

    /// ip-api 失败时回退 ipinfo.io；ipinfo 无机房字段。
    func testExitInfoFallsBackToIPInfoWhenPrimaryFails() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.route(
            host: "ipinfo.io",
            body: Data(#"{"ip":"198.51.100.9","country":"SG","city":"Singapore","org":"AS9 Example Corp"}"#.utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(
            report.exitInfo,
            ExitRegionCheckReport.ExitInfo(
                ip: "198.51.100.9",
                country: "SG",
                city: "Singapore",
                org: "AS9 Example Corp",
                isHosting: nil))
        XCTAssertEqual(fetcher.requestedHosts.filter { $0 == "ipinfo.io" }.count, 1, "主源失败后应恰好回退一次")
    }

    func testExitInfoIsEmptyWhenBothProvidersFail() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.fail(host: "ipinfo.io")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.exitInfo, .empty)
    }

    /// ChatGPT 与 Claude 判定接通服务主体（含受限与未知路径）。
    func testServiceYieldsChatGPTAndClaudeStatuses() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(host: "chatgpt.com", body: Data("loc=CN\n".utf8))
        fetcher.route(host: "claude.ai", body: Data("<html></html>".utf8), finalURL: "https://claude.ai/")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.chatgpt, .restricted(region: "CN"))
        XCTAssertEqual(report.claude, .available(region: nil))
        XCTAssertFalse(report.claudeChallengeRequired)
    }

    /// r20 修订 B：/login 落点＋403＋Cloudflare 验证标志接通服务主体（真机形态）。
    func testServiceYieldsClaudeChallengeOutcome() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(
            host: "claude.ai",
            body: Data(#"<script src="/cdn-cgi/challenge-platform/h/b/orchestrate/challenge_page/"></script>"#.utf8),
            finalURL: "https://claude.ai/login",
            statusCode: 403)

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.claude, .available(region: nil))
        XCTAssertTrue(report.claudeChallengeRequired)
    }

    /// 无可用本地代理端口：整项置为「未知」，不发起任何请求。
    func testNoLocalPortYieldsAllUnknownReport() {
        let report = ExitRegionCheckReport.allUnknown()
        XCTAssertEqual(report.chatgpt, .unknown)
        XCTAssertEqual(report.claude, .unknown)
        XCTAssertEqual(report.gemini, .unknown)
        XCTAssertEqual(report.exitInfo, .empty)
    }

    /// 结果复制文本生成：出口信息、三项 AI 状态与时间戳全部进入文本。
    func testCopyableTextContainsAllFields() {
        let report = ExitRegionCheckReport(
            exitInfo: ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: "Los Angeles",
                org: "AS14061 DigitalOcean",
                isHosting: true),
            chatgpt: .available(region: "US"),
            claude: .restricted(region: nil),
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000))

        let text = report.copyableText(t: { $0 }, timestamp: "T0")

        XCTAssertTrue(text.contains("203.0.113.7"))
        XCTAssertTrue(text.contains("US · Los Angeles"))
        XCTAssertTrue(text.contains("AS14061 DigitalOcean"))
        XCTAssertTrue(text.contains("ui.exit_region.label.ip"))
        XCTAssertTrue(text.contains("ui.exit_region.label.hosting"))
        XCTAssertTrue(text.contains("ui.exit_region.hosting.yes"))
        XCTAssertTrue(text.contains("ui.exit_region.label.chatgpt"))
        XCTAssertTrue(text.contains("ui.exit_region.status.available"))
        XCTAssertTrue(text.contains("ui.exit_region.label.claude"))
        XCTAssertTrue(text.contains("ui.exit_region.status.restricted"))
        XCTAssertTrue(text.contains("ui.exit_region.label.gemini"))
        XCTAssertTrue(text.contains("ui.exit_region.status.unknown"))
        XCTAssertTrue(text.contains("ui.exit_region.gemini.hint"))
        XCTAssertTrue(text.contains("T0"))
    }

    /// 复制文本的地区锁定阻断行：被阻断主机的未知行改显「已被地区锁定阻断」，
    /// 其余行不受影响。
    func testCopyableTextMarksRegionLockedHosts() {
        let chatgptHost = ExitRegionCheckConfig.chatgptHost ?? ""
        let report = ExitRegionCheckReport(
            exitInfo: ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: nil,
                org: "AS64512 Example",
                isHosting: false),
            chatgpt: .unknown,
            claude: .available(region: "US"),
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000))

        let text = report.copyableText(
            t: { $0 },
            timestamp: "T0",
            regionLockedHosts: [chatgptHost])

        XCTAssertTrue(text.contains("ui.exit_region.status.region_locked"), "阻断行应改显阻断文案")
        XCTAssertTrue(text.contains("ui.exit_region.status.available"), "有结论的行不受影响")
        // 出口信息各行有值（不贡献 unknown）；仅未入集合的 gemini 行保持未知文案。
        XCTAssertEqual(
            text.components(separatedBy: "ui.exit_region.status.unknown").count - 1, 1,
            "仅未入集合的 gemini 行保持未知文案")
    }

    /// r20 修订 B：challenge 行的复制文本用「可用（需人机验证）」文案
    /// （与面板同源 key）。
    func testCopyableTextUsesChallengeWordingForClaude() {
        let report = ExitRegionCheckReport(
            exitInfo: .empty,
            chatgpt: .unknown,
            claude: .available(region: nil),
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000),
            claudeChallengeRequired: true)

        let text = report.copyableText(t: { $0 }, timestamp: "T0")

        XCTAssertTrue(
            text.contains("ui.exit_region.status.available_challenge"),
            "Claude challenge 行应用验证文案 key")
        let withoutChallenge = text.replacingOccurrences(
            of: "ui.exit_region.status.available_challenge", with: "")
        XCTAssertFalse(
            withoutChallenge.contains("ui.exit_region.status.available"),
            "challenge 行不得回落到普通可用文案")
    }

    /// Gemini 跳转地址携带的出口 IP 不得出现在报告任何输出文本里（出口信息自身的 IP 允许展示）。
    func testGeminiRedirectAddressIPNeverAppearsInOutputs() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"198.51.100.1","countryCode":"US"}"#.utf8))
        // 模拟 Gemini 反复跳转后落在带出口 IP 的地址且页面无地区标志。
        fetcher.route(
            host: "gemini.google.com",
            body: Data("<html>consent</html>".utf8),
            finalURL: "https://gemini.google.com/unavailable?ip=203.0.113.99")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.gemini, .unknown)
        let text = report.copyableText(t: { $0 }, timestamp: "T0")
        XCTAssertTrue(text.contains("198.51.100.1"), "出口信息 IP 应允许展示")
        XCTAssertFalse(text.contains("203.0.113.99"), "Gemini 跳转地址里的出口 IP 不得外泄")
        if case .available = report.gemini { XCTFail("Gemini 应归未知") }
        if case let .restricted(payload) = report
            .gemini { XCTFail("Gemini 应归未知，实际受限载荷：\(String(describing: payload))") }
    }
}

// MARK: - ExitRegionEntryTests

/// 入口判定：仅本机且有本地端口时才发起检测。
final class ExitRegionEntryTests: XCTestCase {
    func testResolveActionRequiresLocalPort() {
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: true, isRemoteTarget: false),
            .run)
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: false, isRemoteTarget: false),
            .unavailableNoLocalPort)
    }

    /// 远程目标下不可用（检测的是本机出口）。
    func testResolveActionRejectsRemoteTarget() {
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: true, isRemoteTarget: true),
            .unavailableRemoteTarget)
    }
}

// MARK: - ExitRegionEmptyStateTests

/// B40：无报告分支的占位判定——首次检测（无报告）＋检测中必须用「正在检测中…」
/// 占位 key 且 isChecking 语义为真（视图据此取三级色），不得停留在「尚未检测」提示；
/// 非检测中保持原文；有报告或远程不显示。
final class ExitRegionEmptyStateTests: XCTestCase {
    func testNoReportWhileCheckingUsesCheckingPlaceholder() {
        let display = ExitRegionEmptyState.display(hasReport: false, isChecking: true, isRemoteTarget: false)
        XCTAssertEqual(display, ExitRegionEmptyState.Display(key: "ui.exit_region.checking", isChecking: true))
        XCTAssertEqual(display?.isChecking, true, "检测中语义须随值返回，视图取色不比对 key 字符串")
    }

    func testNoReportIdleKeepsEmptyPrompt() {
        let display = ExitRegionEmptyState.display(hasReport: false, isChecking: false, isRemoteTarget: false)
        XCTAssertEqual(display, ExitRegionEmptyState.Display(key: "ui.exit_region.empty", isChecking: false))
        XCTAssertEqual(display?.isChecking, false)
    }

    func testReportOrRemoteSuppressesEmptyState() {
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: true, isChecking: true, isRemoteTarget: false))
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: false, isChecking: true, isRemoteTarget: true))
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: false, isChecking: false, isRemoteTarget: true))
    }
}

// MARK: - URLSessionExitRegionFetcherTests

/// URLSession 实现层：跳转次数限制（Gemini 反复跳转场景），经 URLProtocol 桩驱动。
final class URLSessionExitRegionFetcherTests: XCTestCase {
    /// 跳转次数超限必须抛错（上层归「未知」），不得无限跟随。
    func testFetchThrowsWhenRedirectChainExceedsLimit() async throws {
        RedirectChainStubProtocol.configure(hopLimit: 20)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectChainStubProtocol.self]
        let fetcher = URLSessionExitRegionFetcher(configuration: configuration)

        let request = try URLRequest(url: XCTUnwrap(URL(string: "https://gemini.google.com/hop1")))
        do {
            _ = try await fetcher.fetch(request, redirectLimit: 2)
            XCTFail("跳转链超过限制应抛错")
        } catch {
            XCTAssertTrue(error is ExitRegionFetchError, "应抛 ExitRegionFetchError，实际 \(error)")
        }
    }
}

// MARK: - Stubs

/// 按主机路由的内存替身：记录请求顺序，按配置返回响应或抛错。
private final class StubExitRegionFetcher: ExitRegionFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: ExitRegionFetchResponse] = [:]
    private var failures: Set<String> = []
    private var requested: [String] = []

    func route(host: String, body: Data, finalURL: String, statusCode: Int = 200) {
        let response = ExitRegionFetchResponse(
            statusCode: statusCode,
            body: body,
            finalURL: URL(string: finalURL)!)
        self.lock.withLock { self.responses[host] = response }
    }

    func route(host: String, body: Data) {
        self.route(host: host, body: body, finalURL: "https://\(host)/")
    }

    func fail(host: String) {
        self.lock.withLock { _ = self.failures.insert(host) }
    }

    var requestedHosts: [String] {
        self.lock.withLock { self.requested }
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        guard let host = request.url?.host else { throw URLError(.badURL) }
        return try self.lock.withLock {
            self.requested.append(host)
            if self.failures.contains(host) { throw URLError(.notConnectedToInternet) }
            if let response = self.responses[host] { return response }
            throw URLError(.notConnectedToInternet)
        }
    }
}

/// 对 gemini.google.com 逐跳 302 的重定向链桩；其余主机返回 404。
private final class RedirectChainStubProtocol: URLProtocol {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var hopLimit = 20

    static func configure(hopLimit: Int) {
        self.lock.withLock { Self.hopLimit = hopLimit }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let hopLimit = Self.lock.withLock { Self.hopLimit }

        if url.host == "gemini.google.com", let number = Int(url.lastPathComponent.dropFirst(3)),
           number <= hopLimit
        {
            let next = URL(string: "https://gemini.google.com/hop\(number + 1)")!
            let response = HTTPURLResponse(
                url: url, statusCode: 302, httpVersion: "HTTP/1.1",
                headerFields: ["Location": next.absoluteString])!
            client.urlProtocol(self, wasRedirectedTo: URLRequest(url: next), redirectResponse: response)
            client.urlProtocolDidFinishLoading(self)
            return
        }

        let response = HTTPURLResponse(
            url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: ["Content-Length": "0"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
