import AppKit
import Foundation
import XCTest
@testable import ClashBar

private typealias Fixture = RegionLockLinkGraphFixture

/// 国家选择器状态契约（设计稿 §2.2）：提示行三态 × 已选／未选的 key 表逐格、额外
/// 约束 E（地区可选）／C（改锁可确认）／S（设置页行可用）、国家展示文本、新增 key
/// 成对与旧 key 删除。替代原只读／输入双态解析测试（自由文本入口随选择器移除）。
@MainActor
final class RegionLockCountryPickerStateTests: XCTestCase {
    // MARK: - 提示行选择（§2.2 表逐格）

    func testHintKeyMatchesStateTable() {
        let derived = RegionLockCountrySuggestion.derived(code: "US")
        XCTAssertEqual(
            RegionLockCountryPickerState.hintKey(suggestion: derived, selection: "US"),
            "ui.settings.region_lock_country_pick_hint_derived")
        XCTAssertNil(
            RegionLockCountryPickerState.hintKey(suggestion: derived, selection: "JP"),
            "derived 改选其它国家无提示")
        XCTAssertNil(RegionLockCountryPickerState.hintKey(suggestion: derived, selection: nil))

        let ambiguous = RegionLockCountrySuggestion.ambiguous(codes: ["JP", "US"])
        XCTAssertEqual(
            RegionLockCountryPickerState.hintKey(suggestion: ambiguous, selection: nil),
            "ui.settings.region_lock_country_pick_hint_ambiguous")
        XCTAssertNil(
            RegionLockCountryPickerState.hintKey(suggestion: ambiguous, selection: "US"),
            "ambiguous 用户已选无提示")

        XCTAssertEqual(
            RegionLockCountryPickerState.hintKey(suggestion: .unresolved, selection: nil),
            "ui.settings.region_lock_country_pick_hint_unresolved")
        XCTAssertNil(RegionLockCountryPickerState.hintKey(suggestion: .unresolved, selection: "US"))
        // 空串／纯空白按未选处理。
        XCTAssertEqual(
            RegionLockCountryPickerState.hintKey(suggestion: .unresolved, selection: "  "),
            "ui.settings.region_lock_country_pick_hint_unresolved")
    }

    func testAmbiguousCandidateTextLimitedToThree() {
        let text = RegionLockCountryPickerState.ambiguousCandidateText(
            codes: ["US", "JP", "CN", "AE"], language: .zhHans)
        let parts = text.components(separatedBy: "、")
        XCTAssertEqual(parts.count, 3, "最多列 3 个")
        XCTAssertTrue(parts[0].hasSuffix("(US)"))
        XCTAssertTrue(parts[2].hasSuffix("(CN)"))
        XCTAssertFalse(text.contains("(AE)"), "第 4 个不列出")
    }

    // MARK: - 额外约束

    /// 约束 E：地区空池或不可判定即不可选（启用弹层「开启」可用的地区前提）。
    func testRegionOptionSelectableConstraintE() {
        XCTAssertFalse(RegionLockRegionOption(name: "x", candidateCount: 0).isSelectable, "空池不可选")
        XCTAssertFalse(RegionLockRegionOption(name: "x", candidateCount: nil).isSelectable, "不可判定不可选")
        XCTAssertTrue(RegionLockRegionOption(name: "x", candidateCount: 2).isSelectable)
    }

    /// 约束 C：国家为空不可确认；同选项同国家不可确认；换选项同国家可确认。
    func testChangeConfirmableConstraintC() {
        let same = RegionLockChangeRequest(
            group: "g", oldOption: "美国AI", oldCountry: "US", newOption: "美国AI", proposedCountry: "JP")
        XCTAssertFalse(AppViewModel.regionLockChangeConfirmable(request: same, country: ""))
        XCTAssertFalse(AppViewModel.regionLockChangeConfirmable(request: same, country: "US"))
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(request: same, country: "JP"))
        let switched = RegionLockChangeRequest(
            group: "g", oldOption: "美国AI", oldCountry: "US", newOption: "日本AI", proposedCountry: "US")
        XCTAssertTrue(
            AppViewModel.regionLockChangeConfirmable(request: switched, country: "US"),
            "换选项同国家仍是有效改锁")
    }

    /// 约束 S：远程或未启用时设置页期望国家行不可用（请求入口守卫同口径）。
    func testSettingsRowAvailabilityConstraintS() throws {
        let environment = try Fixture.makeEnvironment()
        let model = Fixture.makeModel(environment: environment)
        model.configService.setConfigDirectory(environment.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(environment.configURL)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
            for machine in model.remoteMachineStore.machines {
                model.remoteMachineStore.removeMachine(id: machine.id)
            }
            model.remoteMachineStore.resetActiveTarget()
        }

        // 未启用：请求入口守卫拦截。
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = false
        policy.group = "国外AI"
        policy.option = "美国"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.requestRegionLockChange(option: "日本")
        XCTAssertNil(model.regionLockChangeRequest, "未启用设置页行不可用")

        // 已启用本地：请求可发。
        policy.enabled = true
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.requestRegionLockChange(option: "日本")
        XCTAssertNotNil(model.regionLockChangeRequest)
        model.cancelRegionLockChange()

        // 远程：请求入口守卫拦截。
        let machine = RemoteMachine(name: "远端", host: "remote.example.com", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.selectTarget(.remote(machine))
        model.requestRegionLockChange(option: "日本")
        XCTAssertNil(model.regionLockChangeRequest, "远程设置页行不可用")
    }

    // MARK: - 展示文本

    func testCountryDisplayTextByLanguage() {
        let zh = AppViewModel.regionLockCountryDisplayText("US", language: .zhHans)
        XCTAssertTrue(zh.hasSuffix("(US)"))
        XCTAssertNotEqual(zh, "US", "非纯代码")
        XCTAssertEqual(AppViewModel.regionLockCountryDisplayText("", language: .zhHans), "")
    }

    // MARK: - 文案 key 成对与旧 key 删除

    func testPickerLocalizationKeysPairedAndRemovedKeysAbsent() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Resources/Localization", isDirectory: true)
        func table(_ language: String) throws -> [String: String] {
            let url = root
                .appendingPathComponent("\(language).lproj", isDirectory: true)
                .appendingPathComponent("Localizable.strings")
            let data = try Data(contentsOf: url)
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            return try XCTUnwrap(plist as? [String: String])
        }
        let zh = try table("zh-Hans")
        let en = try table("en")
        let newKeys = [
            "ui.settings.region_lock_country_pick_placeholder",
            "ui.settings.region_lock_country_pick_search_placeholder",
            "ui.settings.region_lock_country_pick_clear_search",
            "ui.settings.region_lock_country_pick_no_match",
            "ui.settings.region_lock_country_pick_current",
            "ui.settings.region_lock_country_pick_none",
            "ui.settings.region_lock_country_pick_hint_derived",
            "ui.settings.region_lock_country_pick_hint_ambiguous",
            "ui.settings.region_lock_country_pick_hint_unresolved",
        ]
        for key in newKeys {
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "zh-Hans 缺 key：\(key)")
            XCTAssertFalse(en[key]?.isEmpty ?? true, "en 缺 key：\(key)")
        }
        for removed in [
            "ui.settings.region_lock_country_placeholder",
            "ui.settings.region_lock_country_unrecognized",
            "ui.settings.region_lock_country_multiple",
        ] {
            XCTAssertNil(zh[removed], "zh-Hans 残留旧 key：\(removed)")
            XCTAssertNil(en[removed], "en 残留旧 key：\(removed)")
        }
    }
}
