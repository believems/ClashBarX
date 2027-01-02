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
}
