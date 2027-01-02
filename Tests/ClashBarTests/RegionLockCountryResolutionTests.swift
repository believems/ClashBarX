import Foundation
import XCTest
@testable import ClashBar

/// 件L 追加D：确认弹层期望国家解析契约——能推导的地区只读展示、canConfirm 不依赖
/// 输入；推导不出的地区国家为空时不可确认；同选项改锁只读沿用请求草稿（裁决点：
/// 保留「仅改期望国家」UI 路径）；国家展示文本按界面语言取系统地区名。
@MainActor
final class RegionLockCountryResolutionTests: XCTestCase {
    private func makeRequest(
        oldOption: String = "美国AI",
        oldCountry: String = "US",
        newOption: String = "日本AI",
        proposedCountry: String = "") -> RegionLockChangeRequest
    {
        RegionLockChangeRequest(
            group: "国外AI",
            oldOption: oldOption,
            oldCountry: oldCountry,
            newOption: newOption,
            proposedCountry: proposedCountry)
    }

    // MARK: - 解析结果

    func testDerivedCountryReadOnlyIgnoresDraft() {
        let resolution = RegionLockCountryResolution(displayedCountry: "US", draft: "")
        XCTAssertTrue(resolution.isReadOnly)
        XCTAssertTrue(resolution.isCountryFilled, "能推导的地区国家视为已填，不依赖输入")
        XCTAssertEqual(resolution.effectiveCountry, "US")
        let withDraft = RegionLockCountryResolution(displayedCountry: "US", draft: "JP")
        XCTAssertEqual(withDraft.effectiveCountry, "US", "只读态确认传推导值，不受草稿影响")
    }

    func testUndeterminedCountryRequiresNonEmptyDraft() {
        let empty = RegionLockCountryResolution(displayedCountry: nil, draft: "")
        XCTAssertFalse(empty.isReadOnly)
        XCTAssertFalse(empty.isCountryFilled, "推导不出的地区国家为空时不可确认")
        XCTAssertFalse(RegionLockCountryResolution(displayedCountry: nil, draft: "   ").isCountryFilled)
        let filled = RegionLockCountryResolution(displayedCountry: nil, draft: "jp")
        XCTAssertTrue(filled.isCountryFilled)
        XCTAssertEqual(filled.effectiveCountry, "jp")
    }

    // MARK: - 改锁确认解析

    func testChangeResolutionSameOptionReadsProposedCountry() {
        let request = self.makeRequest(newOption: "美国AI", proposedCountry: "JP")
        let resolution = AppViewModel.regionLockChangeCountryResolution(
            request: request, suggestedCountry: nil, draft: "")
        XCTAssertTrue(resolution.isReadOnly)
        XCTAssertEqual(resolution.effectiveCountry, "JP", "同选项只读沿用请求草稿（设置页已手填）")
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(
            request: request, country: resolution.effectiveCountry))
        // 复验 F2：只读展示值传已修剪的草稿，不带原串首尾空白。
        let padded = self.makeRequest(newOption: "美国AI", proposedCountry: " JP ")
        let paddedResolution = AppViewModel.regionLockChangeCountryResolution(
            request: padded, suggestedCountry: nil, draft: "")
        XCTAssertEqual(paddedResolution.displayedCountry, "JP")
        XCTAssertEqual(paddedResolution.effectiveCountry, "JP")
        // 防御：同选项请求草稿为空时退回输入态（正常流程不会出现）。
        let emptyProposed = self.makeRequest(newOption: "美国AI", proposedCountry: "")
        let fallback = AppViewModel.regionLockChangeCountryResolution(
            request: emptyProposed, suggestedCountry: nil, draft: "")
        XCTAssertFalse(fallback.isReadOnly)
        XCTAssertFalse(fallback.isCountryFilled)
    }

    func testChangeResolutionSwitchOptionUsesSuggestion() {
        let request = self.makeRequest(proposedCountry: "JP")
        let derived = AppViewModel.regionLockChangeCountryResolution(
            request: request, suggestedCountry: "JP", draft: "")
        XCTAssertTrue(derived.isReadOnly)
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(
            request: request, country: derived.effectiveCountry), "能推导的地区 canConfirm 不依赖输入")

        let undetermined = AppViewModel.regionLockChangeCountryResolution(
            request: request, suggestedCountry: nil, draft: "")
        XCTAssertFalse(undetermined.isReadOnly)
        XCTAssertFalse(AppViewModel.regionLockChangeConfirmable(
            request: request, country: undetermined.effectiveCountry), "推导不出的地区国家为空时不可确认")
        let typed = AppViewModel.regionLockChangeCountryResolution(
            request: request, suggestedCountry: nil, draft: "JP")
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(
            request: request, country: typed.effectiveCountry))
    }

    // MARK: - 展示文本

    func testCountryDisplayTextByLanguage() {
        XCTAssertEqual(AppViewModel.regionLockCountryDisplayText("US", language: .zhHans), "美国 (US)")
        XCTAssertEqual(AppViewModel.regionLockCountryDisplayText("US", language: .en), "United States (US)")
        // 取不到地区名回退纯代码（空码触发 nil 分支；未知码 ICU 会给「未知地区」文案，
        // 属系统行为不钉死）。
        XCTAssertEqual(AppViewModel.regionLockCountryDisplayText("", language: .zhHans), "")
    }

    // MARK: - 期望国家 help 文案 key 成对（复验 F3：长句挂输入行 help，与并行席共用）

    func testExpectedCountryHelpKeyPaired() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Resources/Localization", isDirectory: true)
        var tables: [String: [String: String]] = [:]
        for language in ["zh-Hans", "en"] {
            let url = root
                .appendingPathComponent("\(language).lproj", isDirectory: true)
                .appendingPathComponent("Localizable.strings")
            let data = try Data(contentsOf: url)
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            let table = try XCTUnwrap(plist as? [String: String])
            XCTAssertFalse(
                table["ui.settings.region_lock_expected_country.help"]?.isEmpty ?? true,
                "\(language) 缺期望国家 help key")
            // 评审 M5：manual 占位 key 已删除，两份语言包不得残留。
            XCTAssertNil(
                table["ui.settings.region_lock_country_manual_placeholder"],
                "\(language) 残留 manual 占位 key")
            tables[language] = table
        }
        // 评审 M5：zh 占位为短句（长句说明挂 help）；en 值合并时以并行席为准，不做精确断言。
        let zhPlaceholder = try XCTUnwrap(tables["zh-Hans"]?["ui.settings.region_lock_country_placeholder"])
        XCTAssertFalse(zhPlaceholder.contains("无法自动识别"), "zh 占位应为短句，长句说明在 help")
    }
}
