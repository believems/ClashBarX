import Foundation
import XCTest
@testable import ClashBar

/// 选择器条目集契约（设计稿 §3.1／§3.2）：列表取系统国家码（只设数量下限、不写死
/// 名称），随包表作别名补充；排序按显式界面语言 locale、代码决胜；白名单同源；
/// 不在列表内的当前值插首位且任意搜索词下保留。
@MainActor
final class RegionCountryCatalogTests: XCTestCase {
    func testEntrySetStructure() throws {
        let entries = RegionCountryCatalog.entries(language: .zhHans)
        XCTAssertGreaterThanOrEqual(entries.count, 200, "只设下限，数量随系统 CLDR 数据")
        let codes = Set(entries.map(\.code))
        for code in ["US", "JP", "CN", "AE"] {
            XCTAssertTrue(codes.contains(code), "应含 \(code)")
        }
        for code in ["EU", "UN", "001"] {
            XCTAssertFalse(codes.contains(code), "异常保留码与数字区域码不入列表：\(code)")
        }
        for entry in entries {
            XCTAssertFalse(entry.localizedName.isEmpty, "\(entry.code) 界面语言名非空")
            XCTAssertFalse(entry.otherLanguageName.isEmpty, "\(entry.code) 另一语言名非空")
        }
        let us = try XCTUnwrap(entries.first { $0.code == "US" })
        XCTAssertTrue(us.aliases.contains("america"), "america 属于 US")
        let cn = try XCTUnwrap(entries.first { $0.code == "CN" })
        XCTAssertTrue(cn.aliases.contains("china"), "补键后 china 属于 CN")
    }

    func testEntryCodesMatchWhitelist() {
        let entries = RegionCountryCatalog.entries(language: .zhHans)
        XCTAssertEqual(Set(entries.map(\.code)), RegionCountryTable.countryCodes, "条目集与白名单同源")
    }

    func testTableEntriesCoverBundledCodes() {
        let entries = RegionCountryCatalog.tableEntries(language: .zhHans)
        let expected: Set<String> = if let table = RegionCountryTable.load() {
            Set(table.regions.values)
        } else {
            []
        }
        XCTAssertEqual(Set(entries.map(\.code)), expected, "精简列表＝随包表覆盖的国家码")
        let codes = Set(entries.map(\.code))
        for code in ["CN", "AE", "UA"] {
            XCTAssertTrue(codes.contains(code), "补键后精简列表含 \(code)")
        }
    }

    /// 排序比较器以注入名称验证（不取系统名称）：显式 zh-Hans locale 拼音序、代码决胜。
    func testSortComparatorUsesExplicitLocaleAndCodeTiebreak() {
        let entries = [
            RegionCountrySearchEntry(code: "JP", localizedName: "日本", otherLanguageName: "Japan", aliases: []),
            RegionCountrySearchEntry(code: "AR", localizedName: "阿根廷", otherLanguageName: "Argentina", aliases: []),
            RegionCountrySearchEntry(code: "US", localizedName: "美国", otherLanguageName: "United States", aliases: []),
        ]
        XCTAssertEqual(
            RegionCountryCatalog.sorted(entries, language: .zhHans).map(\.code), ["AR", "US", "JP"],
            "拼音序：阿 < 美 < 日")
        let tie = [
            RegionCountrySearchEntry(code: "US", localizedName: "同名", otherLanguageName: "X", aliases: []),
            RegionCountrySearchEntry(code: "CN", localizedName: "同名", otherLanguageName: "Y", aliases: []),
        ]
        XCTAssertEqual(
            RegionCountryCatalog.sorted(tie, language: .zhHans).map(\.code), ["CN", "US"], "同名以代码决胜")
    }

    func testCurrentCodeNotInListInsertedFirstAndAlwaysKept() throws {
        let entries = RegionCountryCatalog.entries(language: .zhHans)
        let extra = try XCTUnwrap(
            RegionCountryCatalog.extraEntry(selected: "ZZ", entries: entries, language: .zhHans))
        XCTAssertEqual(extra.code, "ZZ")
        XCTAssertTrue(extra.aliases.isEmpty, "额外条目别名为空")
        for tokens in [[], ["us"], ["nomatchxyz"]] {
            let result = RegionCountrySearchFilter.pickerFilter(entries: entries, current: extra, tokens: tokens)
            XCTAssertEqual(result.first?.code, "ZZ", "当前值始终保留首位")
        }
        XCTAssertNil(RegionCountryCatalog.extraEntry(selected: "US", entries: entries, language: .zhHans))
        XCTAssertNil(RegionCountryCatalog.extraEntry(selected: nil, entries: entries, language: .zhHans))
    }
}
