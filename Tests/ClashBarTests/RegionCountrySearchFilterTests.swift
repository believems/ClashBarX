import Foundation
import XCTest
@testable import ClashBar

/// 国家搜索分层纯函数契约（设计稿 §3.3）：条目由调用方注入（localizedName 作界面
/// 语言名、otherLanguageName 作另一语言名），不依赖系统 Locale。覆盖代码／别名精确、
/// 并列写法、前缀优先、另一语言名、多词全命中、归一、空输入与同层稳定排序。
final class RegionCountrySearchFilterTests: XCTestCase {
    private func entry(
        _ code: String, zh: String, en: String, aliases: [String] = []) -> RegionCountrySearchEntry
    {
        RegionCountrySearchEntry(code: code, localizedName: zh, otherLanguageName: en, aliases: aliases)
    }

    private func codes(_ entries: [RegionCountrySearchEntry]) -> [String] {
        entries.map(\.code)
    }

    private var sampleEntries: [RegionCountrySearchEntry] {
        [
            self.entry("US", zh: "美国", en: "United States", aliases: ["us", "usa", "america", "unitedstates"]),
            self.entry("JP", zh: "日本", en: "Japan", aliases: ["jp", "japan"]),
            self.entry("CN", zh: "中国", en: "China", aliases: ["cn", "china"]),
        ]
    }

    // MARK: - 精确命中层

    func testCodeExactHitRankOne() {
        let entries = self.sampleEntries
        for input in ["us", "US", " us "] {
            let tokens = RegionCountrySearchFilter.tokenize(input)
            XCTAssertEqual(
                self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: tokens)),
                ["US"],
                "输入：\(input)")
            XCTAssertEqual(
                RegionCountrySearchFilter.rank(entry: entries[0], tokens: tokens), 1, "代码精确层级 1")
        }
    }

    func testAliasExactHitRankOne() {
        let entries = [self.entry("US", zh: "美国", en: "United States", aliases: ["america"])]
        let tokens = RegionCountrySearchFilter.tokenize("America")
        XCTAssertEqual(RegionCountrySearchFilter.rank(entry: entries[0], tokens: tokens), 1)
        XCTAssertEqual(self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: tokens)), ["US"])
    }

    func testParallelSpellingHit() {
        let entries = self.sampleEntries
        let tokens = RegionCountrySearchFilter.tokenize("US, 美国")
        XCTAssertEqual(self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: tokens)), ["US"])
    }

    // MARK: - 层级与排序

    func testChineseExactNameBeforePrefix() {
        // 注入顺序 UM 在前；「美国」整名精确命中 US（层级 1）先于 UM 的前缀（层级 2）。
        let entries = [
            self.entry("UM", zh: "美国本土外小岛屿", en: "United States Minor Outlying Islands"),
            self.entry("US", zh: "美国", en: "United States"),
        ]
        let result = RegionCountrySearchFilter.filter(entries: entries, tokens: ["美国"])
        XCTAssertEqual(self.codes(result), ["US", "UM"], "两条都命中且 US 在前")
    }

    func testOtherLanguageNameMatch() {
        let entries = [
            self.entry("US", zh: "美国", en: "United States"),
            self.entry("GB", zh: "英国", en: "United Kingdom"),
            self.entry("JP", zh: "日本", en: "Japan"),
        ]
        let result = self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: ["united"]))
        XCTAssertTrue(result.contains("US"))
        XCTAssertTrue(result.contains("GB"))
        XCTAssertFalse(result.contains("JP"))
    }

    func testMultiWordAllMustHit() {
        let entries = [
            self.entry("US", zh: "美国", en: "United States", aliases: ["usa"]),
            self.entry("GB", zh: "英国", en: "United Kingdom"),
            self.entry("JP", zh: "日本", en: "Japan"),
        ]
        XCTAssertEqual(
            self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: ["united", "states"])), ["US"])
        XCTAssertTrue(RegionCountrySearchFilter.filter(entries: entries, tokens: ["us", "jp"]).isEmpty)
    }

    func testSameRankKeepsInjectionOrder() {
        let entries = [
            self.entry("GB", zh: "英国", en: "United Kingdom"),
            self.entry("US", zh: "美国", en: "United States"),
        ]
        let result = RegionCountrySearchFilter.filter(entries: entries, tokens: ["united"])
        XCTAssertEqual(self.codes(result), ["GB", "US"], "同层保持注入顺序")
    }

    // MARK: - 归一

    func testNormalizationFullwidthDiacriticSpaces() {
        let us = self.entry("US", zh: "美国", en: "United States", aliases: ["us"])
        XCTAssertEqual(
            self.codes(RegionCountrySearchFilter.filter(entries: [us], tokens: ["ＵＳ"])), ["US"], "全角转半角")
        XCTAssertEqual(
            self.codes(RegionCountrySearchFilter.filter(entries: [us], tokens: ["  us  "])), ["US"], "多余空格")
        let aland = self.entry("AX", zh: "奥兰群岛", en: "Åland Islands")
        XCTAssertEqual(
            self.codes(RegionCountrySearchFilter.filter(entries: [aland], tokens: ["aland"])), ["AX"], "去变音符号")
    }

    // MARK: - 空输入

    func testEmptyInputReturnsAllInOrder() {
        let entries = self.sampleEntries
        for input in ["", "   ", "\t\n"] {
            let tokens = RegionCountrySearchFilter.tokenize(input)
            XCTAssertTrue(tokens.isEmpty)
            XCTAssertEqual(
                self.codes(RegionCountrySearchFilter.filter(entries: entries, tokens: tokens)),
                ["US", "JP", "CN"], "空输入返回全部且保持原序")
        }
    }
}
