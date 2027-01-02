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
        for file in files where file != Self.appSheetDefinitionFile {
            let source = try String(
                contentsOf: Self.sourcesRoot.appendingPathComponent(file), encoding: .utf8)
            if Self.strippingCommentsAndStringLiterals(source).contains(".sheet(") {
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
        let stripped = Self.strippingCommentsAndStringLiterals(sample)

        XCTAssertFalse(stripped.contains("Commented()"))
        XCTAssertFalse(stripped.contains("item: $item"))
        XCTAssertFalse(stripped.contains("still inside"))
        XCTAssertFalse(stripped.contains("https://"))
        XCTAssertTrue(stripped.contains("view.sheet(isPresented: $a) { Real() }"))
        XCTAssertTrue(stripped.contains("view.sheet(item: $b) { AlsoReal() }"))
    }

    /// 剥离行注释与字符串字面量（保留换行），供防漏闸门在纯代码上匹配 `.sheet(`。
    private static func strippingCommentsAndStringLiterals(_ source: String) -> String {
        var output = ""
        var inString = false
        var escaped = false
        let characters = Array(source)
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if inString {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
            } else if character == "\"" {
                inString = true
            } else if character == "/", index + 1 < characters.count, characters[index + 1] == "/" {
                while index < characters.count, characters[index] != "\n" {
                    index += 1
                }
                continue
            } else {
                output.append(character)
            }
            index += 1
        }
        return output
    }
}
