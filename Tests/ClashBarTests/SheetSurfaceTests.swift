import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import ClashBar

/// 弹层底色统一（SHEET_SURFACE_SPEC）的契约测试：表面策略的版本映射与命名常量、
/// 窗口透明化配置器（含 26+ 系统背板清除）、B1 玻璃容器变体与环境转发层、
/// 五个弹层内容的环境依赖清单，以及「新增弹层必须走 appSheet」的防漏闸门。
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
    func testConfiguratorClearsLeafBackdropEffectView() throws {
        try self.requireGlassBackdropPath()
        let window = self.makeWindow()
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 200))
        let backdrop = NSVisualEffectView(frame: root.bounds)
        root.addSubview(backdrop)
        let probe = SheetWindowProbeView()
        root.addSubview(probe)
        window.contentView = root

        XCTAssertEqual(backdrop.alphaValue, 0, "系统不透明背板应被清为不绘制")
    }

    @MainActor
    func testConfiguratorKeepsContentCarryingBackdropVisible() throws {
        try self.requireGlassBackdropPath()
        let window = self.makeWindow()
        let backdrop = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 340, height: 200))
        let probe = SheetWindowProbeView()
        backdrop.addSubview(probe)
        window.contentView = backdrop

        XCTAssertEqual(backdrop.alphaValue, 1, "承载内容的背板不能整体隐藏")
        XCTAssertEqual(backdrop.state, .inactive)
        XCTAssertEqual(backdrop.blendingMode, .behindWindow)
    }

    @MainActor
    func testConfiguratorSkipsGlassContainerSubtree() throws {
        try self.requireGlassBackdropPath()
        guard #available(macOS 26.0, *) else { return }
        let window = self.makeWindow()
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 200))
        let glass = NSGlassEffectView()
        let inner = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 340, height: 200))
        glass.contentView = inner
        root.addSubview(glass)
        let probe = SheetWindowProbeView()
        root.addSubview(probe)
        window.contentView = root

        XCTAssertEqual(inner.alphaValue, 1, "玻璃容器内部渲染视图不受背板清除影响")
    }

    @MainActor
    func testConfiguratorDoesNotTouchOtherWindows() throws {
        try self.requireGlassBackdropPath()
        let sheet = self.makeWindow()
        let other = self.makeWindow()
        let otherBackdrop = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 340, height: 200))
        other.contentView = otherBackdrop
        let probe = SheetWindowProbeView()
        sheet.contentView = probe

        XCTAssertTrue(other.isOpaque, "只作用于探针所在弹层窗口，不触碰其它窗口")
        XCTAssertEqual(otherBackdrop.alphaValue, 1)
    }

    private func requireGlassBackdropPath() throws {
        guard #available(macOS 26.0, *) else {
            throw XCTSkip("背板清除仅在 macOS 26+ 玻璃路径生效")
        }
        guard SheetSurfacePolicy.resolve(for: ProcessInfo.processInfo.operatingSystemVersion) == .glass else {
            throw XCTSkip("材质退路下不清背板")
        }
    }

    @MainActor
    private func makeWindow() -> NSWindow {
        NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: true)
    }

    // MARK: - B1 玻璃容器变体与环境转发层

    func testGlassContainerVariantIsEnabled() {
        XCTAssertTrue(SheetSurfacePolicy.useGlassContainer, "26+ 弹层须走 B1 玻璃容器变体")
        XCTAssertEqual(
            SheetSurfacePolicy.resolve(for: OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
            .glass)
    }

    func testGlassBranchRoutesThroughGlassContainer() throws {
        let source = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent(Self.appSheetDefinitionFile), encoding: .utf8)
        XCTAssertTrue(
            source.contains("if SheetSurfacePolicy.useGlassContainer"),
            "26+ 玻璃分支须经 B1 容器开关路由")
        XCTAssertTrue(
            source.contains("SheetGlassSurface(cornerRadius:"),
            "26+ 玻璃分支须走容器变体的环境转发层")
        XCTAssertTrue(
            source.contains(".glassEffect(.regular, in: shape)"),
            "一行开关须可退回现行 glassEffect 路径（旧链保留）")
    }

    func testGlassContainerMirrorsPanelGlassStructure() throws {
        let source = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent("Core/UI/SheetGlassContainer.swift"), encoding: .utf8)
        XCTAssertTrue(source.contains("NSGlassEffectView"), "B1 须用 AppKit 玻璃容器")
        XCTAssertTrue(
            source.contains("self.glass.contentView = self.hostingView"),
            "容器结构须与主面板一致：宿主视图作为 glass.contentView")
        XCTAssertTrue(source.contains("self.glass.style = .regular"))
        XCTAssertTrue(source.contains("fittingSize"), "尺寸须经 sizeThatFits 取内层宿主视图 fittingSize 回传")
    }

    func testForwardingLayerReinjectsAppViewModel() throws {
        let source = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent("Core/UI/SheetGlassContainer.swift"), encoding: .utf8)
        XCTAssertTrue(
            source.contains("@EnvironmentObject private var appViewModel: AppViewModel"),
            "转发层须捕获 appViewModel")
        XCTAssertTrue(
            source.contains(".environmentObject(self.appViewModel)"),
            "转发层须向内层宿主视图再注入 appViewModel")
    }

    func testForwardingLayerReinjectsDismiss() throws {
        let source = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent("Core/UI/SheetGlassContainer.swift"), encoding: .utf8)
        XCTAssertTrue(
            source.contains("@Environment(\\.dismiss) private var dismiss"),
            "转发层须捕获外层 sheet 的 dismiss")
        XCTAssertTrue(
            source.contains(".environment(\\.sheetDismissProxy, SheetDismissProxy(dismiss: { self.dismiss() }))"),
            "系统 dismiss 环境键只读，须经 sheetDismissProxy 代理键把外层 dismiss 传入内层宿主视图")
    }

    func testSheetDismissProxyDefaultsToNil() {
        XCTAssertNil(EnvironmentValues()[keyPath: \.sheetDismissProxy], "非 B1 路径代理须为 nil，内容沿用系统 dismiss")
    }

    @MainActor
    func testSheetDismissProxyCrossesHostingBoundaryWhenInjected() throws {
        let recorder = SheetDismissProxyRecorder()
        let probe = SheetDismissProxyProbe(recorder: recorder)
            .environment(\.sheetDismissProxy, SheetDismissProxy(dismiss: { recorder.invoked = true }))
        let hosting = NSHostingView(rootView: probe)
        let window = self.makeWindow()
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        let proxy = try XCTUnwrap(recorder.proxy, "B1 注入的代理须跨宿主边界在内层内容可见")
        proxy()
        XCTAssertTrue(recorder.invoked, "调用代理即执行外层传入的关闭动作")
    }

    func testRemoteMachineManagerUsesClosureDismiss() throws {
        let source = try String(
            contentsOf: Self.sourcesRoot.appendingPathComponent("Views/MenuBar/Root/RemoteMachineManagerView.swift"),
            encoding: .utf8)
        XCTAssertFalse(source.contains("DismissAction"), "行视图 dismiss 参数须为闭包，不再依赖 DismissAction 类型")
        XCTAssertTrue(source.contains("let dismiss: () -> Void"))
        XCTAssertTrue(
            source.contains("if let dismissProxy = self.dismissProxy"),
            "有效 dismiss 须为代理优先")
        XCTAssertTrue(
            source.contains("return { self.dismiss() }"),
            "有效 dismiss 须以系统 dismiss 兜底")
    }

    func testSheetContentEnvironmentDependencyInventory() throws {
        // 五个弹层内容树（含私有子视图与共享的国家选择行）的全部环境声明清单。
        // 任一内容新增环境依赖都会在此失败，提示同步 sheetSurface 的转发层。
        let contentTypes: [(file: String, type: String, isSheetRoot: Bool)] = [
            ("Views/MenuBar/SystemTabView+RegionLock.swift", "RegionLockEnableConsentView", true),
            ("Views/MenuBar/SystemTabView+RegionLock.swift", "RegionLockChangeConfirmView", true),
            ("Views/MenuBar/SystemTabView+RegionLock.swift", "RegionLockCountryHintRow", false),
            ("Views/MenuBar/RegionLockLinkGraphView.swift", "RegionLockLinkGraphView", true),
            ("Views/MenuBar/ExitRegionSectionView.swift", "ExitRegionPrivacyConsentView", true),
            ("Views/MenuBar/Root/RemoteMachineManagerView.swift", "RemoteMachineManagerView", true),
            ("Views/MenuBar/Root/RemoteMachineManagerView.swift", "RemoteMachineRowView", false),
            ("Views/MenuBar/Root/RemoteMachineManagerView.swift", "RemoteMachineEditorView", false),
            ("Core/UI/Components/CountryPickerPopoverContent.swift", "RegionLockCountryPickerRow", false),
        ]
        var objectTypes = Set<String>()
        var dismissDeclarers: [String] = []
        var proxyDeclarers: [String] = []
        var unexpectedKeys: [String] = []
        for entry in contentTypes {
            let body = try Self.structBody(file: entry.file, type: entry.type)
            let objects = Self.environmentObjectTypes(in: body)
            if entry.isSheetRoot {
                XCTAssertTrue(objects.contains("AppViewModel"), "\(entry.type) 应声明 appViewModel 环境对象")
            }
            objectTypes.formUnion(objects)
            let keys = Self.environmentKeys(in: body)
            if keys.contains("dismiss") {
                dismissDeclarers.append(entry.type)
            }
            if keys.contains("sheetDismissProxy") {
                proxyDeclarers.append(entry.type)
            }
            unexpectedKeys.append(contentsOf: keys
                .filter { $0 != "dismiss" && $0 != "sheetDismissProxy" }
                .map { "\(entry.type).\($0)" })
        }
        XCTAssertEqual(objectTypes, ["AppViewModel"], "弹层内容出现新的环境对象依赖，须在转发层补注入")
        XCTAssertEqual(dismissDeclarers, ["RemoteMachineManagerView"], "dismiss 依赖面变化，须同步转发层")
        XCTAssertEqual(proxyDeclarers, ["RemoteMachineManagerView"], "dismiss 代理依赖面变化，须同步转发层")
        XCTAssertTrue(unexpectedKeys.isEmpty, "弹层内容出现新的环境值依赖：\(unexpectedKeys.joined(separator: "、"))")
    }

    /// 取顶层 struct 声明到其首个零缩进闭合花括号之间的源码（本仓顶层结构体闭合花括号均在列 0）。
    private static func structBody(file: String, type: String) throws -> String {
        let source = try String(contentsOf: Self.sourcesRoot.appendingPathComponent(file), encoding: .utf8)
        let lines = source.components(separatedBy: "\n")
        let start = try XCTUnwrap(
            lines.firstIndex { $0.hasPrefix("struct \(type)") || $0.hasPrefix("private struct \(type)") },
            "\(file) 中未找到 \(type) 声明")
        var collected: [String] = []
        for line in lines[start...] {
            collected.append(line)
            if line == "}" { break }
        }
        return collected.joined(separator: "\n")
    }

    private static func environmentObjectTypes(in body: String) -> [String] {
        self.matches(
            for: "@EnvironmentObject\\s+(?:private\\s+)?var\\s+\\w+\\s*:\\s*([A-Za-z_][A-Za-z0-9_]*)",
            in: body)
    }

    private static func environmentKeys(in body: String) -> [String] {
        self.matches(for: "@Environment\\(\\\\\\.(\\w+)\\)", in: body)
    }

    private static func matches(for pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { result in
            guard result.numberOfRanges > 1, let capture = Range(result.range(at: 1), in: text) else { return nil }
            return String(text[capture])
        }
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

/// 跨宿主边界探针的记录盒（仅主线程使用）。
private final class SheetDismissProxyRecorder {
    var proxy: SheetDismissProxy?
    var invoked = false
}

/// 在 body 求值时记录内层宿主视图实际收到的 dismiss 代理。
private struct SheetDismissProxyProbe: View {
    @Environment(\.sheetDismissProxy) private var proxy
    let recorder: SheetDismissProxyRecorder

    var body: some View {
        self.recorder.proxy = self.proxy
        return Color.clear.frame(width: 10, height: 10)
    }
}
