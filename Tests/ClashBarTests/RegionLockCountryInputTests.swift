import Foundation
import XCTest
@testable import ClashBar

/// 期望国家「一个国家的多种写法」归一纯函数——单写法（两位码／中文名／英文名／
/// 大小写混合）、多写法同国（逗号／顿号／分号／斜杠／竖线／换行分隔）、多写法异国被拒、
/// 含无法识别段被拒（优先于多国报告）、含空格英文名不被切坏、空输入、表外两位码
/// （ISO 登记码放行／未登记串被拒）、表缺失退化。自由文本入口随国家选择器移除后，
/// resolveCountryInput 的调用方只剩搜索精确命中层（设计稿 §3.4），归一契约不变。
/// 另含随包数据表的抽验（繁体写法、表内码白名单守卫与本批补键）。
@MainActor
final class RegionLockCountryInputTests: XCTestCase {
    private let table = RegionCountryTable(regions: [
        "美国": "US",
        "美國": "US",
        "us": "US",
        "usa": "US",
        "unitedstates": "US",
        "america": "US",
        "日本": "JP",
        "jp": "JP",
        "japan": "JP",
        "新加坡": "SG",
        "sg": "SG",
        "singapore": "SG",
    ])

    private func resolve(_ input: String) -> RegionLockCountryInputResolution {
        RegionCountryTable.resolveCountryInput(input, table: self.table)
    }

    // MARK: - 单写法（规则的特例，必须通过）

    func testSingleSpellingResolvesAcrossForms() {
        for input in ["US", "us", "Us", "uS", "美国", "美國", "usa", "USA", "Usa"] {
            XCTAssertEqual(self.resolve(input), .resolved(country: "US"), "输入：\(input)")
        }
        for input in ["japan", "Japan", "JAPAN", "jp", "JP", "日本"] {
            XCTAssertEqual(self.resolve(input), .resolved(country: "JP"), "输入：\(input)")
        }
        XCTAssertEqual(self.resolve("Singapore"), .resolved(country: "SG"))
    }

    // MARK: - 多写法同国

    func testMultipleSpellingsOfSameCountryResolve() {
        let inputs = [
            "US, 美国",
            "美国、US",
            "us; usa",
            "US / america",
            "美国|美国",
            "us\nusa",
            "US，美国",
            "美国；us",
            "  us  ,  美国  ",
            "US, us, 美国, USA, america",
        ]
        for input in inputs {
            XCTAssertEqual(self.resolve(input), .resolved(country: "US"), "输入：\(input)")
        }
    }

    /// 游离分隔符（首尾／连续）不构成无效段。
    func testStraySeparatorsTolerated() {
        XCTAssertEqual(self.resolve("US,"), .resolved(country: "US"))
        XCTAssertEqual(self.resolve("、美国、"), .resolved(country: "US"))
        XCTAssertEqual(self.resolve("US,,美国"), .resolved(country: "US"))
    }

    // MARK: - 拒绝路径

    func testMultipleCountriesRejected() {
        XCTAssertEqual(self.resolve("US, JP"), .multipleCountries(countries: ["US", "JP"]))
        XCTAssertEqual(self.resolve("美国、日本"), .multipleCountries(countries: ["US", "JP"]))
        XCTAssertEqual(self.resolve("US; 新加坡"), .multipleCountries(countries: ["US", "SG"]))
        XCTAssertEqual(self.resolve("jp / sg"), .multipleCountries(countries: ["JP", "SG"]))
    }

    func testUnrecognizedSegmentsRejected() {
        XCTAssertEqual(self.resolve("US, 火星"), .unrecognized(segments: ["火星"]))
        XCTAssertEqual(self.resolve("美利坚"), .unrecognized(segments: ["美利坚"]))
        XCTAssertEqual(self.resolve("USX"), .unrecognized(segments: ["USX"]))
        XCTAssertEqual(
            self.resolve("火星, 木星"), .unrecognized(segments: ["火星", "木星"]))
    }

    /// 无法识别优先报告：先修正写法，仍多国时再报多国。
    func testUnrecognizedTakesPriorityOverMultipleCountries() {
        XCTAssertEqual(
            self.resolve("US, JP, 火星"), .unrecognized(segments: ["火星"]))
    }

    // MARK: - 分隔与空白口径

    /// 不按空格切分：英文名含空格仍按整段归一。
    func testEnglishNameWithSpacesNotSplit() {
        XCTAssertEqual(self.resolve("United States"), .resolved(country: "US"))
        XCTAssertEqual(self.resolve("united   states"), .resolved(country: "US"))
    }

    func testEmptyAndSeparatorOnlyInput() {
        for input in ["", "  ", "\n", ", , 、", "；"] {
            XCTAssertEqual(self.resolve(input), .empty, "输入：\(input)")
        }
    }

    // MARK: - 表外两位码（ISO 登记码放行，未登记串被拒）

    /// 表外但 ISO 登记的两位码通过（表外国家不断供）；未登记两位串按无法识别报告
    /// （手误如 `XA`／`SU` 不得静默入策略）；用户自分配码 XK 在登记集合内照常放行。
    func testTwoLetterCodeOutsideTableAccepted() {
        XCTAssertEqual(self.resolve("nz"), .resolved(country: "NZ"))
        XCTAssertEqual(self.resolve("NZ"), .resolved(country: "NZ"))
        XCTAssertEqual(self.resolve("Nz"), .resolved(country: "NZ"))
    }

    func testUnregisteredTwoLetterCodeRejected() {
        XCTAssertEqual(self.resolve("xa"), .unrecognized(segments: ["xa"]))
        XCTAssertEqual(self.resolve("SU"), .unrecognized(segments: ["SU"]))
        XCTAssertEqual(self.resolve("xk"), .resolved(country: "XK"))
    }

    /// ISO 3166-1 异常保留码（UN／EU／EZ／QO／AC／CP／DG／EA／IC／TA）在系统登记
    /// 集合内但不是国家：按无法识别报告，不得静默入策略。
    func testExceptionallyReservedCodesRejected() {
        XCTAssertEqual(self.resolve("UN"), .unrecognized(segments: ["UN"]))
        XCTAssertEqual(self.resolve("EU"), .unrecognized(segments: ["EU"]))
        XCTAssertEqual(self.resolve("EZ"), .unrecognized(segments: ["EZ"]))
        XCTAssertEqual(self.resolve("QO"), .unrecognized(segments: ["QO"]))
        XCTAssertEqual(self.resolve("AC"), .unrecognized(segments: ["AC"]))
        XCTAssertEqual(self.resolve("CP"), .unrecognized(segments: ["CP"]))
        XCTAssertEqual(self.resolve("DG"), .unrecognized(segments: ["DG"]))
        XCTAssertEqual(self.resolve("EA"), .unrecognized(segments: ["EA"]))
        XCTAssertEqual(self.resolve("IC"), .unrecognized(segments: ["IC"]))
        XCTAssertEqual(self.resolve("TA"), .unrecognized(segments: ["TA"]))
    }

    // MARK: - 表缺失退化（仅两位码）

    func testMissingTableDegradesToCodeOnly() {
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("US", table: nil), .resolved(country: "US"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("美国", table: nil),
            .unrecognized(segments: ["美国"]))
    }

    // MARK: - 随包数据表抽验（含本批补齐的繁体写法）

    func testBundledTableResolvesCountrySpellings() throws {
        let live = try XCTUnwrap(RegionCountryTable.load(), "随包 region-country-codes.json 应可装载")
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("US, 美国", table: live),
            .resolved(country: "US"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("United Kingdom", table: live),
            .resolved(country: "GB"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("韓國", table: live), .resolved(country: "KR"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("荷蘭", table: live), .resolved(country: "NL"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("澳大利亞", table: live),
            .resolved(country: "AU"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("台灣, 台湾", table: live),
            .resolved(country: "TW"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("香港", table: live), .resolved(country: "HK"))
        // 表内全部两位码都须在 ISO 登记集合内（经回退路径逐一放行，TW/HK 为正式登记码）。
        for code in Set(live.regions.values) {
            XCTAssertEqual(
                RegionCountryTable.resolveCountryInput(code.lowercased(), table: nil),
                .resolved(country: code), "表内码应可经回退归一：\(code)")
        }
    }

    /// 随包表补键（国家选择器设计稿 §5.1）：中国／阿联酋／乌克兰整体补入，英国／韩国／
    /// 俄罗斯补常用别名；补入键同时服务精确归一与选项名推导。
    func testBundledTableSupplementedKeys() throws {
        let live = try XCTUnwrap(RegionCountryTable.load())
        for input in ["china", "中国", "cn", "中国大陆", "prc"] {
            XCTAssertEqual(
                RegionCountryTable.resolveCountryInput(input, table: live),
                .resolved(country: "CN"), "输入：\(input)")
        }
        for input in ["uae", "united arab emirates", "阿联酋", "阿拉伯联合酋长国"] {
            XCTAssertEqual(
                RegionCountryTable.resolveCountryInput(input, table: live),
                .resolved(country: "AE"), "输入：\(input)")
        }
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("england", table: live), .resolved(country: "GB"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("greatbritain", table: live), .resolved(country: "GB"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("republicofkorea", table: live), .resolved(country: "KR"))
        XCTAssertEqual(
            RegionCountryTable.resolveCountryInput("russianfederation", table: live), .resolved(country: "RU"))
        for input in ["ukraine", "乌克兰", "ua"] {
            XCTAssertEqual(
                RegionCountryTable.resolveCountryInput(input, table: live),
                .resolved(country: "UA"), "输入：\(input)")
        }
        XCTAssertEqual(live.suggestedCountryCode(forOption: "china 01"), "CN")
        XCTAssertEqual(live.suggestedCountryCode(forOption: "United Arab Emirates"), "AE")
    }
}
