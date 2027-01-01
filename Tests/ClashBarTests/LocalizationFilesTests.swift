import Foundation
import XCTest

/// 文案文件本身必须是合法的旧式 plist：一条未转义的引号会让整个文件解析失败，
/// 该语言的所有文案退化为键名（2027-01-01 英文文件实证）。
final class LocalizationFilesTests: XCTestCase {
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
        return try XCTUnwrap(plist as? [String: String], "\(language) 的 Localizable.strings 不是字符串字典")
    }

    func testEnglishTableParses() throws {
        XCTAssertFalse(try self.loadTable("en").isEmpty)
    }

    func testChineseTableParses() throws {
        XCTAssertFalse(try self.loadTable("zh-Hans").isEmpty)
    }

    func testTablesShareTheSameKeys() throws {
        let english = try self.loadTable("en")
        let chinese = try self.loadTable("zh-Hans")
        XCTAssertEqual(Set(english.keys), Set(chinese.keys), "zh-Hans 与 en 的文案条目必须成对出现")
    }

    func testFormatArgumentsMatchAcrossLanguages() throws {
        let english = try self.loadTable("en")
        let chinese = try self.loadTable("zh-Hans")
        let placeholder = try NSRegularExpression(pattern: "%[0-9$]*[@dsf]")
        for (key, englishValue) in english {
            guard let chineseValue = chinese[key] else { continue }
            let englishCount = placeholder.numberOfMatches(
                in: englishValue, range: NSRange(englishValue.startIndex..., in: englishValue))
            let chineseCount = placeholder.numberOfMatches(
                in: chineseValue, range: NSRange(chineseValue.startIndex..., in: chineseValue))
            XCTAssertEqual(englishCount, chineseCount, "占位符数量不一致：\(key)")
        }
    }
}
