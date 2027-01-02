import Foundation
import XCTest

/// BOSS 2027-01-02 真机目检拍板的文案契约：升级入口重排（升级内核／更新面板）与
/// 出口检测面板标注（通用出口 IP、AI 出口小标题）。key 名不变只改值；新增 key 须成对。
/// 另含出口面板 AI 小标题样式契约（源码扫描式回归锁）。
final class UpgradeAndExitRegionWordingTests: XCTestCase {
    private static let localizationRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Sources/ClashBar/Resources/Localization", isDirectory: true)

    private func loadTable(_ language: String) throws -> [String: String] {
        let url = Self.localizationRoot
            .appendingPathComponent("\(language).lproj", isDirectory: true)
            .appendingPathComponent("Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }

    func testUpgradeEntryWording() throws {
        let zh = try self.loadTable("zh-Hans")
        let en = try self.loadTable("en")
        XCTAssertEqual(zh["ui.action.upgrade_core"], "升级内核")
        XCTAssertEqual(zh["ui.action.upgrade_dashboard_ui"], "更新面板")
        XCTAssertFalse(en["ui.action.upgrade_core"]?.isEmpty ?? true)
        XCTAssertFalse(en["ui.action.upgrade_dashboard_ui"]?.isEmpty ?? true)
    }

    func testExitRegionLabelWording() throws {
        let zh = try self.loadTable("zh-Hans")
        let en = try self.loadTable("en")
        XCTAssertEqual(zh["ui.exit_region.label.ip"], "通用出口 IP")
        XCTAssertFalse(en["ui.exit_region.label.ip"]?.isEmpty ?? true)
        XCTAssertFalse(zh["ui.exit_region.ai_subtitle"]?.isEmpty ?? true)
        XCTAssertFalse(en["ui.exit_region.ai_subtitle"]?.isEmpty ?? true)
        XCTAssertTrue(zh["ui.exit_region.ai_subtitle"]?.contains("AI") == true)
    }

    /// BOSS 2027-01-02 真机目检修正的样式契约：AI 出口小标题字号与行标签一致（body）；
    /// 字重沿用卡内小标题惯例 semibold；颜色为次要色不变。通用出口块与 AI 块之间有发丝分隔
    /// （公共组件 HairlineSeparator：默认色与 nativeSeparator 同源、高度与 T.stroke 同值）。
    func testExitRegionAISubtitleStyleAndBlockSeparation() throws {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = repoRoot
            .appendingPathComponent("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        let text = try String(contentsOf: source, encoding: .utf8)

        guard let hostingRange = text.range(of: "ui.exit_region.label.hosting"),
              let subtitleRange = text.range(of: "ui.exit_region.ai_subtitle"),
              hostingRange.upperBound < subtitleRange.lowerBound
        else {
            return XCTFail("hosting row must precede AI subtitle")
        }

        let between = text[hostingRange.upperBound..<subtitleRange.lowerBound]
        XCTAssertTrue(between.contains("HairlineSeparator()"), "通用出口块与 AI 块之间须有发丝分隔")

        let component = repoRoot
            .appendingPathComponent("Sources/ClashBar/Core/UI/Components/HairlineSeparator.swift")
        let componentText = try String(contentsOf: component, encoding: .utf8)
        XCTAssertTrue(componentText.contains(".separatorColor"), "分隔须用 nativeSeparator 同源发丝线")
        XCTAssertTrue(componentText.contains(".frame(height: MenuBarLayoutTokens.stroke)"), "分隔高度须为 T.stroke")

        // 只在小标题调用后的有限窗口内找修饰符，避免命中远处代码造成误报。
        let window = text[subtitleRange.upperBound...].prefix(256)
        guard let nextFont = window.range(of: ".font(") else {
            return XCTFail("AI subtitle must declare a font")
        }
        XCTAssertTrue(
            window[nextFont.lowerBound...].hasPrefix(".font(.app(size: T.FontSize.body, weight: .semibold))"),
            "AI 小标题字号须与行标签一致（body），字重沿用小标题惯例 semibold")
        guard let nextStyle = window.range(of: ".foregroundStyle(") else {
            return XCTFail("AI subtitle must declare a foreground style")
        }
        XCTAssertTrue(
            window[nextStyle.lowerBound...].hasPrefix(".foregroundStyle(nativeSecondaryLabel)"),
            "AI 小标题颜色须沿用次要文字色")
    }

    /// r20 修订 B：Claude 验证状态文案与提示行成对新增（zh-Hans／en），
    /// 面板与复制报告同源。
    func testExitRegionClaudeChallengeWording() throws {
        let zh = try self.loadTable("zh-Hans")
        let en = try self.loadTable("en")
        XCTAssertEqual(zh["ui.exit_region.status.available_challenge"], "可用（需人机验证）")
        XCTAssertEqual(
            en["ui.exit_region.status.available_challenge"],
            "Available (human verification required)")
        XCTAssertTrue(
            zh["ui.exit_region.claude.challenge_hint"]?.contains("人机验证") == true,
            "提示行须说明人机验证")
        XCTAssertTrue(
            zh["ui.exit_region.claude.challenge_hint"]?.contains("换节点") == true,
            "提示行须给出换节点建议")
        XCTAssertEqual(
            en["ui.exit_region.claude.challenge_hint"],
            "The AI exit is being challenged with a human verification page when reaching Claude "
                + "(an exit IP reputation signal). The region verdict is unaffected; "
                + "consider switching nodes within the locked region.")

        // 面板与复制报告同源：视图与服务层的状态文案引用同一 key，提示行由视图渲染。
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let view = try String(
            contentsOf: repoRoot
                .appendingPathComponent("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift"),
            encoding: .utf8)
        let service = try String(
            contentsOf: repoRoot
                .appendingPathComponent("Sources/ClashBar/Services/ExitRegionCheckService.swift"),
            encoding: .utf8)
        XCTAssertTrue(view.contains("ui.exit_region.status.available_challenge"))
        XCTAssertTrue(view.contains("ui.exit_region.claude.challenge_hint"))
        XCTAssertTrue(service.contains("ui.exit_region.status.available_challenge"))
    }

    /// l4-probe-dns（BOSS 2027-01-02 反馈）：检测进行中占位——`isExitRegionChecking` 为真时
    /// 检测块行值用 `ui.exit_region.checking` 占位旧值（旧 IP／AI 出口／检测时间不得残留），
    /// 完成后恢复显示新结果；新增 key 须 zh-Hans／en 成对。
    func testExitRegionCheckingPlaceholderWhileCheckRunning() throws {
        let zh = try self.loadTable("zh-Hans")
        let en = try self.loadTable("en")
        XCTAssertEqual(zh["ui.exit_region.checking"], "正在检测中…")
        XCTAssertFalse(en["ui.exit_region.checking"]?.isEmpty ?? true)
        // 预检失败 WARNING 与剔除键数 info 的文案格式：占位符携带内核错误行／键数。
        let preflightFormat = try XCTUnwrap(zh["log.region_lock.probe_preflight_failed"])
        XCTAssertTrue(preflightFormat.contains("%@"), "预检失败文案须携带内核错误行占位符")
        let sampleErrorLine = #"level=error msg="not found rule-set: ai""#
        XCTAssertTrue(
            String(format: preflightFormat, sampleErrorLine).contains(sampleErrorLine),
            "WARNING 文案格式化后须含内核错误行")
        XCTAssertTrue(zh["log.region_lock.probe_ruleset_policy_dropped"]?.contains("%d") == true)
        XCTAssertFalse(en["log.region_lock.probe_preflight_failed"]?.isEmpty ?? true)
        XCTAssertFalse(en["log.region_lock.probe_ruleset_policy_dropped"]?.isEmpty ?? true)

        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = repoRoot
            .appendingPathComponent("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        let text = try String(contentsOf: source, encoding: .utf8)

        // reportRows 函数体：占位由 isExitRegionChecking 驱动，key 在其后被使用。
        guard let bodyStart = text.range(of: "private func reportRows(")?.lowerBound,
              let bodyEnd = text.range(of: "private func valueRow(")?.lowerBound,
              bodyStart < bodyEnd
        else {
            return XCTFail("ExitRegionSectionView 须有 reportRows 与 valueRow")
        }
        let body = text[bodyStart..<bodyEnd]
        guard let checkingFlag = body.range(of: "isExitRegionChecking"),
              let placeholderKey = body.range(of: "ui.exit_region.checking"),
              checkingFlag.lowerBound < placeholderKey.lowerBound
        else {
            return XCTFail("reportRows 须以 isExitRegionChecking 驱动 ui.exit_region.checking 占位")
        }
        // 通用出口与 AI 出口两块的值行都吃占位：占位 key 至少覆盖 IP 行与三个 AI 行。
        XCTAssertEqual(body.components(separatedBy: "ui.exit_region.checking").count - 1, 1, "占位 key 读取一次、按行复用")
        XCTAssertTrue(body.contains("ui.exit_region.label.ip"), "通用出口行在占位范围内")
        XCTAssertTrue(body.contains("ui.exit_region.label.gemini"), "AI 出口行在占位范围内")
        // M2（复验）：检测进行中「复制结果」「查看连接」两按钮禁用（不得操作旧报告）。
        XCTAssertEqual(
            body.components(separatedBy: ".disabled(checking)").count - 1, 2,
            "两个操作按钮须在检测中禁用")
    }
}
