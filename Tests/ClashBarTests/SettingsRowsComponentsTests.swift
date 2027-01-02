import Foundation
import SwiftUI
import XCTest
@testable import ClashBar

/// 共享设置行组件契约：从 SystemTabView 抽出的菜单控件默认宽度须与设置页公式逐字一致
/// （地区锁定确认弹层复用同一宽度，防止设置页与独立 sheet 的控件宽度漂移）。
@MainActor
final class SettingsRowsComponentsTests: XCTestCase {
    func testSharedMenuControlWidthMatchesSettingsPage() {
        let contentWidth = MenuBarLayoutTokens.panelWidth - (MenuBarLayoutTokens.space8 * 2)
        let expected = min(152, max(118, contentWidth * 0.43))
        XCTAssertEqual(SettingsRowMetrics.menuControlWidth, expected)
        XCTAssertEqual(SystemTabView(scope: .appSettings).settingsMenuControlWidth, expected)
        XCTAssertEqual(SystemTabView(scope: .network).settingsMenuControlWidth, expected)
    }

    /// 弹层透传参数缺省值（国家选择器设计稿 §1.1）：既有调用点行为不变——不接键盘
    /// 焦点、自带滚动、无高度上限。
    func testMenuRowPopoverDefaults() {
        let row = SettingsMenuRow(title: "t", symbol: "flag", valueText: "v") { _ in EmptyView() }
        XCTAssertFalse(row.allowsKeyFocus)
        XCTAssertTrue(row.scrollsContent)
        XCTAssertNil(row.maxHeight)
    }
}
