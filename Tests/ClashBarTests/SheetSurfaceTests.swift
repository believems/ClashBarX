import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// 弹层底色统一（SHEET_SURFACE_SPEC）的契约测试：表面策略的版本映射与命名常量、
/// 窗口透明化配置器，以及「新增弹层必须走 appSheet」的防漏闸门。
final class SheetSurfaceTests: XCTestCase {
    private static let sourcesRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Sources/ClashBar", isDirectory: true)

    private static let appSheetDefinitionFile = "Core/UI/AppMaterialStyle.swift"

    // MARK: - SheetSurfacePolicy

    func testResolveMapsGlassOnMacOS26AndLater() {
        let versions = [
            OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0),
            OperatingSystemVersion(majorVersion: 26, minorVersion: 3, patchVersion: 1),
            OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0),
        ]
        for version in versions {
            XCTAssertEqual(SheetSurfacePolicy.resolve(for: version), .glass, "\(version)")
        }
    }

    func testResolveMapsMaterialBeforeMacOS26() {
        let versions = [
            OperatingSystemVersion(majorVersion: 25, minorVersion: 4, patchVersion: 0),
            OperatingSystemVersion(majorVersion: 15, minorVersion: 2, patchVersion: 0),
            OperatingSystemVersion(majorVersion: 14, minorVersion: 0, patchVersion: 0),
            OperatingSystemVersion(majorVersion: 13, minorVersion: 3, patchVersion: 0),
            OperatingSystemVersion(majorVersion: 13, minorVersion: 0, patchVersion: 0),
        ]
        for version in versions {
            XCTAssertEqual(SheetSurfacePolicy.resolve(for: version), .material, "\(version)")
        }
    }

    func testForceMaterialFallbackOverridesGlass() {
        let version = OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)
        XCTAssertEqual(SheetSurfacePolicy.resolve(for: version, forceMaterial: true), .material)
    }

    func testPolicyConstantsMatchPanelTokens() {
        XCTAssertEqual(SheetSurfacePolicy.defaultCornerRadius, MenuBarLayoutTokens.panelCornerRadius)
        XCTAssertEqual(SheetSurfacePolicy.strokeWidth, MenuBarLayoutTokens.stroke)
    }

    // MARK: - SheetWindowConfigurator

    @MainActor
    func testConfiguratorMakesWindowTransparent() {
        let window = self.makeWindow()
        let probe = SheetWindowProbeView()
        window.contentView = probe

        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
    }

    @MainActor
    func testConfiguratorIsIdempotent() {
        let window = self.makeWindow()
        let probe = SheetWindowProbeView()
        window.contentView = probe
        probe.applyTransparentWindow()
        probe.applyTransparentWindow()

        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
    }

    @MainActor
    func testConfiguratorLeavesAlreadyTransparentWindowUnchanged() {
        let window = self.makeWindow()
        window.isOpaque = false
        window.backgroundColor = .clear
        let probe = SheetWindowProbeView()
        window.contentView = probe
        probe.applyTransparentWindow()

        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
    }

    @MainActor
    private func makeWindow() -> NSWindow {
        NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: true)
    }

    // MARK: - 防漏闸门

    func testNoBareSheetOutsideAppSheetDefinition() throws {
        let files = try FileManager.default
            .subpathsOfDirectory(atPath: Self.sourcesRoot.path)
            .filter { $0.hasSuffix(".swift") }
        XCTAssertFalse(files.isEmpty, "未找到 Sources/ClashBar 下的 Swift 源文件")

        var offenders: [String] = []
        for file in files {
            let source = try String(
                contentsOf: Self.sourcesRoot.appendingPathComponent(file), encoding: .utf8)
            let stripped = Self.strippingCommentsAndStringLiterals(source)
            XCTAssertTrue(stripped.balanced, "\(file) 存在未闭合的字符串或注释，防漏扫描结果不可信")
            if file != Self.appSheetDefinitionFile, stripped.code.contains(".sheet(") {
                offenders.append(file)
            }
        }
        XCTAssertTrue(
            offenders.isEmpty,
            "新增弹层请改用 appSheet(...) 以沿用统一底色；裸 .sheet( 出现在：\(offenders.joined(separator: "、"))")

        let wrapper = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent(Self.appSheetDefinitionFile), encoding: .utf8)
        XCTAssertTrue(wrapper.contains("func appSheet"), "appSheet 包装定义缺失，防漏闸门的排除项失去意义")
    }

    func testStrippingDropsCommentsAndStringLiterals() {
        let sample = """
        // .sheet(isPresented: $flag) { Commented() }
        let text = ".sheet(item: $item)"
        let url = "https://example.com"; view.sheet(isPresented: $a) { Real() }
        let quoted = "escaped \\" .sheet( still inside"
        view.sheet(item: $b) { AlsoReal() }
        """
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains("Commented()"))
        XCTAssertFalse(stripped.contains("item: $item"))
        XCTAssertFalse(stripped.contains("still inside"))
        XCTAssertFalse(stripped.contains("https://"))
        XCTAssertTrue(stripped.contains("view.sheet(isPresented: $a) { Real() }"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $b) { AlsoReal() }"))
    }

    func testStrippingHandlesRawStrings() {
        let sample = """
        let re = #"msg="([^"]+)""#
        view.sheet(isPresented: $a) { AfterRaw() }
        let re2 = ##"a"#b .sheet( fake"##
        view.sheet(item: $b) { AfterDoubleRaw() }
        let text = #"raw .sheet( inside"#
        view.sheet(item: $c) { AfterRawText() }
        """
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains("msg="))
        XCTAssertFalse(stripped.contains(".sheet( fake"))
        XCTAssertFalse(stripped.contains("raw .sheet( inside"))
        XCTAssertTrue(stripped.contains("view.sheet(isPresented: $a) { AfterRaw() }"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $b) { AfterDoubleRaw() }"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $c) { AfterRawText() }"))
    }

    func testStrippingHandlesMultilineStrings() {
        let sample = """
        let plist = \"""
        <key>quote " here</key>
        <key>.sheet( fake</key>
        \"""
        view.sheet(item: $d) { AfterMultiline() }
        """
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains(".sheet( fake"))
        XCTAssertFalse(stripped.contains("<key>"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $d) { AfterMultiline() }"))
    }

    func testStrippingHandlesBlockComments() {
        let sample = """
        /* .sheet( blocked */ view.sheet(isPresented: $e) { AfterBlock() }
        /* outer /* inner .sheet( nested */ still comment */ view.sheet(item: $f) { AfterNested() }
        """
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains("blocked"))
        XCTAssertFalse(stripped.contains("nested"))
        XCTAssertFalse(stripped.contains("still comment"))
        XCTAssertTrue(stripped.contains("view.sheet(isPresented: $e) { AfterBlock() }"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $f) { AfterNested() }"))
    }

    func testStrippingHandlesInterpolationWithNestedStrings() {
        let sample = """
        let s = "\\(t("ui.key"))"
        let shell = "'\\(f(of: "'", with: "'\\"'\\"'"))'"
        view.sheet(item: $g) { AfterInterpolation() }
        """
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains("ui.key"))
        XCTAssertFalse(stripped.contains("with:"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $g) { AfterInterpolation() }"))
    }

    func testStrippingKeepsNewlineAfterLineComment() {
        let sample = "let a = 1 // note\nlet b = 2"
        let result = Self.strippingCommentsAndStringLiterals(sample)
        XCTAssertTrue(result.balanced)
        let stripped = result.code

        XCTAssertFalse(stripped.contains("note"))
        XCTAssertTrue(stripped.contains("let a = 1 \nlet b = 2"))
    }

    func testStrippingFlagsUnterminatedLiterals() {
        XCTAssertFalse(Self.strippingCommentsAndStringLiterals("let s = \"unclosed").balanced)
        XCTAssertFalse(Self.strippingCommentsAndStringLiterals("let r = #\"unclosed").balanced)
        XCTAssertFalse(Self.strippingCommentsAndStringLiterals("let m = \"\"\"\nunclosed").balanced)
        XCTAssertFalse(Self.strippingCommentsAndStringLiterals("/* unclosed").balanced)
        XCTAssertTrue(Self.strippingCommentsAndStringLiterals("let s = \"closed\"").balanced)
    }

    /// 剥离行注释、块注释（含嵌套）与字符串字面量（普通／raw／多行；插值按嵌套代码追踪定界，
    /// 内容随字符串一并移除），供防漏闸门在纯代码上匹配 `.sheet(`。行注释保留行尾换行；字符串
    /// 与块注释的内容（含其中换行）整体移除。balanced 为 false 即存在未闭合的字符串或注释，
    /// 剥离结果不可信，调用方应判失败。
    private static func strippingCommentsAndStringLiterals(_ source: String) -> (code: String, balanced: Bool) {
        var output = ""
        var stack: [StripContext] = [.code]
        let characters = Array(source)
        var index = 0

        while index < characters.count {
            let character = characters[index]
            switch stack[stack.count - 1] {
            case .code, .interpolation:
                if character == "/", index + 1 < characters.count {
                    if characters[index + 1] == "/" {
                        while index < characters.count, characters[index] != "\n" {
                            index += 1
                        }
                        continue
                    }
                    if characters[index + 1] == "*" {
                        stack.append(.blockComment(depth: 1))
                        index += 2
                        continue
                    }
                }
                if character == "#" {
                    let hashes = Self.runLength(of: "#", at: index, in: characters)
                    if index + hashes < characters.count, characters[index + hashes] == "\"" {
                        let multiline = index + hashes + 2 < characters.count
                            && characters[index + hashes + 1] == "\""
                            && characters[index + hashes + 2] == "\""
                        stack.append(.string(hashes: hashes, multiline: multiline))
                        index += hashes + (multiline ? 3 : 1)
                    } else {
                        if case .code = stack[stack.count - 1] {
                            output.append(contentsOf: characters[index..<index + hashes])
                        }
                        index += hashes
                    }
                    continue
                }
                if character == "\"" {
                    let multiline = index + 2 < characters.count
                        && characters[index + 1] == "\"" && characters[index + 2] == "\""
                    stack.append(.string(hashes: 0, multiline: multiline))
                    index += multiline ? 3 : 1
                    continue
                }
                if case let .interpolation(depth) = stack[stack.count - 1] {
                    if character == "(" {
                        stack[stack.count - 1] = .interpolation(depth: depth + 1)
                    } else if character == ")" {
                        if depth == 1 {
                            stack.removeLast()
                        } else {
                            stack[stack.count - 1] = .interpolation(depth: depth - 1)
                        }
                        index += 1
                        continue
                    }
                }
                if case .code = stack[stack.count - 1] {
                    output.append(character)
                }
                index += 1

            case let .string(hashes, multiline):
                if character == "\\" {
                    let isEscape = hashes == 0
                        || Self.hasRun(of: "#", count: hashes, at: index + 1, in: characters)
                    if isEscape {
                        let afterPrefix = index + 1 + hashes
                        if afterPrefix < characters.count, characters[afterPrefix] == "(" {
                            stack.append(.interpolation(depth: 1))
                        }
                        index = afterPrefix + 1
                    } else {
                        index += 1
                    }
                    continue
                }
                if character == "\"" {
                    if multiline {
                        let run = Self.runLength(of: "\"", at: index, in: characters)
                        let closes = run >= 3
                            && (hashes == 0 || Self.hasRun(of: "#", count: hashes, at: index + run, in: characters))
                        if closes {
                            stack.removeLast()
                            index += run + hashes
                        } else {
                            index += run
                        }
                        continue
                    }
                    if hashes == 0 || Self.hasRun(of: "#", count: hashes, at: index + 1, in: characters) {
                        stack.removeLast()
                        index += 1 + hashes
                    } else {
                        index += 1
                    }
                    continue
                }
                index += 1

            case let .blockComment(depth):
                if character == "/", index + 1 < characters.count, characters[index + 1] == "*" {
                    stack[stack.count - 1] = .blockComment(depth: depth + 1)
                    index += 2
                    continue
                }
                if character == "*", index + 1 < characters.count, characters[index + 1] == "/" {
                    if depth == 1 {
                        stack.removeLast()
                    } else {
                        stack[stack.count - 1] = .blockComment(depth: depth - 1)
                    }
                    index += 2
                    continue
                }
                index += 1
            }
        }
        return (output, stack.count == 1)
    }

    private static func runLength(of target: Character, at start: Int, in characters: [Character]) -> Int {
        var length = 0
        while start + length < characters.count, characters[start + length] == target {
            length += 1
        }
        return length
    }

    private static func hasRun(of target: Character, count: Int, at start: Int, in characters: [Character]) -> Bool {
        start + count <= characters.count
            && (0..<count).allSatisfy { characters[start + $0] == target }
    }

    private enum StripContext {
        case code
        case string(hashes: Int, multiline: Bool)
        case interpolation(depth: Int)
        case blockComment(depth: Int)
    }
}
