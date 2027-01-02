import Foundation
import XCTest

/// BOSS 2027-01-02 真机目检拍板的文案契约：升级入口重排（升级内核／更新面板）与
/// 出口检测面板标注（通用出口 IP、AI 出口小标题）。key 名不变只改值；新增 key 须成对。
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

    /// BOSS 2027-01-02 真机目检修正的样式契约：AI 出口小标题字号与通用出口行标签一致
    /// （body semibold、次要色），通用出口块与 AI 块之间有发丝分隔（沿用 RulesTabView hairline 写法）。
    func testExitRegionAISubtitleStyleAndBlockSeparation() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        let text = try String(contentsOf: source, encoding: .utf8)

        guard let hostingRange = text.range(of: "ui.exit_region.label.hosting"),
              let subtitleRange = text.range(of: "ui.exit_region.ai_subtitle"),
              hostingRange.upperBound < subtitleRange.lowerBound
        else {
            return XCTFail("hosting row must precede AI subtitle")
        }

        let between = text[hostingRange.upperBound..<subtitleRange.lowerBound]
        XCTAssertTrue(between.contains("Rectangle()"), "通用出口块与 AI 块之间须有发丝分隔")
        XCTAssertTrue(between.contains(".fill(nativeSeparator)"), "分隔须用 nativeSeparator 发丝线")
        XCTAssertTrue(between.contains(".frame(height: T.stroke)"), "分隔高度须为 T.stroke")

        let tail = text[subtitleRange.upperBound...]
        guard let nextFont = tail.range(of: ".font(") else {
            return XCTFail("AI subtitle must declare a font")
        }
        let fontDecl = tail[nextFont.lowerBound...]
        XCTAssertTrue(
            fontDecl.hasPrefix(".font(.app(size: T.FontSize.body, weight: .semibold))"),
            "AI 小标题字号须与行标签一致（body semibold）")
        guard let nextStyle = tail.range(of: ".foregroundStyle(") else {
            return XCTFail("AI subtitle must declare a foreground style")
        }
        XCTAssertTrue(
            tail[nextStyle.lowerBound...].hasPrefix(".foregroundStyle(nativeSecondaryLabel)"),
            "AI 小标题颜色须沿用次要文字色")
    }
}
