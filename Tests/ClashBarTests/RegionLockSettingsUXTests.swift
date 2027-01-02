import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L4（REGION_LOCK_SETTINGS_UX_SPEC）：「锁定 AI 出口地区」设置区重整的可测契约——
/// 源码扫描式回归锁（折叠隐藏写法、无蓝色突出按钮、发丝分隔、卡片顺序、锁定核验子块独立、
/// 状态区提示、分组开关守卫、兜底 a 冻结机制、旧按钮名清除）、状态行与阻断原因纯函数映射、
/// 高级层已修改计数、折叠状态记忆键、启用前检查判定与入口接线。
/// 不启动内核、不联网、不读写真实用户偏好与目录：夹具合成，模型经临时目录与替身装配。
@MainActor
final class RegionLockSettingsUXTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private var home: URL!
    private var directories: WorkingDirectoryManager!

    // MARK: - 源码与文案读取

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: Self.repoRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func table(_ language: String) throws -> [String: String] {
        let url = Self.repoRoot
            .appendingPathComponent("Sources/ClashBar/Resources/Localization", isDirectory: true)
            .appendingPathComponent("\(language).lproj", isDirectory: true)
            .appendingPathComponent("Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }

    /// 取函数／计算属性体（从签名后第一个 `{` 起做花括号配对，跳过字符串、注释与
    /// 字符串插值——插值内可嵌套字符串与括号，用状态栈处理，避免误配）。
    private func functionBody(_ text: String, signature: String) throws -> String {
        guard let sigRange = text.range(of: signature),
              let openBrace = text[sigRange.upperBound...].firstIndex(of: "{")
        else {
            XCTFail("找不到签名：\(signature)")
            return ""
        }
        enum State {
            case code
            case string
            case interpolation(parenDepth: Int)
        }
        let chars = Array(text)
        let openIdx = text.distance(from: text.startIndex, to: openBrace)
        var index = openIdx
        var states: [State] = [.code]
        var depth = 0
        var escaped = false
        var lineComment = false
        var blockComment = false
        while index < chars.count {
            let char = chars[index]
            let next: Character = index + 1 < chars.count ? chars[index + 1] : " "
            if lineComment {
                if char == "\n" { lineComment = false }
                index += 1
                continue
            }
            if blockComment {
                if char == "*", next == "/" {
                    blockComment = false
                    index += 2
                    continue
                }
                index += 1
                continue
            }
            switch states[states.count - 1] {
            case .code:
                if char == "/", next == "/" {
                    lineComment = true
                    index += 2
                    continue
                }
                if char == "/", next == "*" {
                    blockComment = true
                    index += 2
                    continue
                }
                if char == "\"" {
                    states.append(.string)
                } else if char == "{" {
                    depth += 1
                } else if char == "}" {
                    depth -= 1
                    if depth == 0 {
                        return String(chars[openIdx...index])
                    }
                }
            case .string:
                if escaped {
                    escaped = false
                } else if char == "\\" {
                    if next == "(" {
                        states.append(.interpolation(parenDepth: 1))
                        index += 2
                        continue
                    }
                    escaped = true
                } else if char == "\"" {
                    states.removeLast()
                }
            case let .interpolation(parenDepth):
                if char == "\"" {
                    states.append(.string)
                } else if char == "(" {
                    states[states.count - 1] = .interpolation(parenDepth: parenDepth + 1)
                } else if char == ")" {
                    if parenDepth == 1 {
                        states.removeLast()
                    } else {
                        states[states.count - 1] = .interpolation(parenDepth: parenDepth - 1)
                    }
                }
            }
            index += 1
        }
        XCTFail("签名未闭合：\(signature)")
        return ""
    }

    // MARK: - §6.1 源码扫描式契约

    /// 折叠隐藏写法：每个 `.frame(maxHeight:` 容器其后依次 `.clipped()`、`.opacity(`；
    /// 容器自身修饰链不含 `fixedSize(`；所在容器带 spring 动画。
    func testFoldHidingContract() throws {
        let files = [
            "Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift",
            "Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift",
        ]
        for file in files {
            let text = try self.source(file)
            var cursor = text.startIndex
            var containers = 0
            while let frame = text.range(of: ".frame(maxHeight:", range: cursor..<text.endIndex) {
                containers += 1
                cursor = frame.upperBound
                let afterFrame = text[frame.upperBound...].prefix(400)
                guard let clipped = afterFrame.range(of: ".clipped()"),
                      let opacity = afterFrame.range(of: ".opacity(", range: clipped.upperBound..<afterFrame.endIndex),
                      let opacityClose = afterFrame[opacity.upperBound...].firstIndex(of: ")")
                else {
                    XCTFail("\(file) 折叠容器缺 .clipped()/.opacity(：\(frame.lowerBound)")
                    continue
                }
                let chain = text[frame.lowerBound..<opacityClose]
                XCTAssertFalse(chain.contains("fixedSize("), "\(file) 折叠容器自身不得加 fixedSize")
                let afterOpacity = text[opacityClose...].prefix(400)
                XCTAssertTrue(
                    afterOpacity.contains(".animation(.spring(response: 0.30, dampingFraction: 0.80), value:"),
                    "\(file) 折叠容器所在容器须带 spring 动画")
            }
            XCTAssertGreaterThan(containers, 0, "\(file) 应含折叠容器")
        }
    }

    /// 主面板无蓝色突出按钮：两个视图文件不含 prominent: true／.borderedProminent，
    /// 中性按钮样式数量不低于现状基线。
    func testNoProminentButtonsInRegionLockViews() throws {
        let baselines = [
            "Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift": 10,
            "Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift": 7,
        ]
        for (file, baseline) in baselines {
            let text = try self.source(file)
            XCTAssertFalse(text.contains("prominent: true"), "\(file) 不得出现突出按钮")
            XCTAssertFalse(text.contains(".borderedProminent"), "\(file) 不得出现突出按钮")
            let count = text.components(separatedBy: ".appBorderedButtonStyle(").count - 1
            XCTAssertGreaterThanOrEqual(count, baseline, "\(file) 中性按钮数量不得低于基线")
        }
    }

    /// 发丝分隔用公共组件：两文件不再出现 Rectangle().fill(nativeSeparator) 旧写法，
    /// 新增分隔一律 HairlineSeparator()。
    func testHairlineSeparatorUsage() throws {
        let regionLock = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let exitRegion = try self.source("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        for text in [regionLock, exitRegion] {
            XCTAssertFalse(text.contains(".fill(nativeSeparator)"), "不得用 Rectangle 填充旧写法")
        }
        XCTAssertGreaterThanOrEqual(
            regionLock.components(separatedBy: "HairlineSeparator()").count - 1, 2,
            "设置卡默认层须有两处发丝分隔")
        XCTAssertGreaterThanOrEqual(
            exitRegion.components(separatedBy: "HairlineSeparator()").count - 1, 2,
            "检测块须含通用出口分隔与锁定核验子块分隔")
    }

    /// 卡片顺序：网络分支中设置卡在检测块之前（D-2）。
    func testSettingsCardPrecedesExitCheckCard() throws {
        let text = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView.swift")
        let lock = try XCTUnwrap(text.range(of: "self.regionLockSection"), "网络分支须渲染设置卡")
        let exit = try XCTUnwrap(text.range(of: "ExitRegionSectionView()"), "网络分支须渲染检测块")
        XCTAssertTrue(lock.lowerBound < exit.lowerBound, "设置卡须在检测块之上")
    }

    /// 旧按钮名不残留：语言包不再有值为旧称的条目。链路图内部用词（ui.regionlock.linkgraph.*）
    /// 按设计稿 §0 不在本稿范围，排除出该扫描（其「下次复核」键不改）。
    func testOldButtonNamesRemoved() throws {
        let zh = try self.table("zh-Hans")
        let inScope = zh.filter { !$0.key.hasPrefix("ui.regionlock.linkgraph.") }
        for old in ["一键检测", "重新检测", "上次核验（本机）", "下次复核"] {
            XCTAssertFalse(inScope.values.contains(old), "语言包残留旧按钮名：\(old)")
        }
    }

    /// 锁定核验子块不依赖检测报告：小标题 key 不在 reportRows 函数体内，
    /// 且其前 600 字符内有 isRemoteTarget 判定。
    func testVerificationBlockIndependentOfReport() throws {
        let text = try self.source("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        let reportBody = try self.functionBody(text, signature: "private func reportRows")
        XCTAssertFalse(
            reportBody.contains("ui.settings.region_lock_verify_subtitle"),
            "锁定核验子块不得放进 reportRows（无报告时入口会消失）")
        let key = try XCTUnwrap(
            text.range(of: "ui.settings.region_lock_verify_subtitle"), "检测块须含锁定核验小标题")
        let before = text[..<key.lowerBound].suffix(600)
        XCTAssertTrue(before.contains("isRemoteTarget"), "锁定核验子块须有远程态守卫")
    }

    /// 状态区两条提示的存在与条件：手选目标不可用经 regionLockHintText（或直接 tr），
    /// 账号地区不一致 key 在状态区内且前 400 字符内有 mismatch 判定。
    func testStatusAreaHintsPresenceAndConditions() throws {
        let view = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let viewModel = try self.source("Sources/ClashBar/ViewModels/AppViewModel+RegionLockSettings.swift")
        let statusArea = try self.functionBody(view, signature: "private func regionLockStatusArea")
        let hintText = try self.functionBody(viewModel, signature: "func regionLockHintText")
        let viaHelper = statusArea.contains("regionLockHintText")
            && hintText.contains("app.regionlock.manual_target_unavailable")
        let direct = statusArea.contains("tr(\"app.regionlock.manual_target_unavailable\"")
        XCTAssertTrue(viaHelper || direct, "状态区须呈现手选目标不可用提示")
        let mismatch = try XCTUnwrap(
            statusArea.range(of: "ui.proxy.region_lock_account_mismatch"), "状态区须含账号地区不一致提示")
        let before = statusArea[..<mismatch.lowerBound].suffix(400)
        XCTAssertTrue(before.contains("regionLockAccountRegionMismatch"), "账号地区不一致须按判定渲染")
    }

    /// 分组开关只在 A6 开时渲染：ForEach(generalGroups 之前存在 if policy.alignGeneralExit。
    func testGeneralGroupRowsGuardedByAlignToggle() throws {
        let text = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let foreach = try XCTUnwrap(text.range(of: "ForEach(generalGroups"), "须渲染分组开关子行")
        let before = text[..<foreach.lowerBound].suffix(800)
        XCTAssertTrue(before.contains("if policy.alignGeneralExit"), "分组开关须由同国开关守卫")
    }

    /// 兜底 a 冻结机制：标记置位与 0.5 秒复位、冻结期间缓存测量值不采纳、
    /// 复位处显式补报缓存高度（非 network 页跳过）。
    func testFoldFreezeMechanism() throws {
        let model = try self.source("Sources/ClashBar/ViewModels/AppViewModel.swift")
        XCTAssertTrue(
            model.contains("@Published var regionLockFoldAnimating"),
            "冻结标记须为 @Published——复位（true→false）触发根视图 onChange 补报，不依赖视图碰巧重估")
        XCTAssertTrue(model.contains("regionLockFoldLastMeasuredHeight"), "须有最后测量值缓存")
        XCTAssertTrue(model.contains("regionLockFoldHeightFreezeEnabled"), "须有冻结总开关")

        let settings = try self.source("Sources/ClashBar/ViewModels/AppViewModel+RegionLockSettings.swift")
        let toggle = try self.functionBody(settings, signature: "func regionLockNoteFoldToggle")
        XCTAssertTrue(toggle.contains("regionLockFoldHeightFreezeEnabled"), "冻结须受总开关控制")
        XCTAssertTrue(toggle.contains("regionLockFoldAnimating = true"), "折叠头点击须置位冻结标记")
        XCTAssertTrue(toggle.contains("500_000_000"), "须 0.5 秒后复位")
        XCTAssertTrue(toggle.contains("regionLockFoldAnimating = false"), "须复位冻结标记")

        let layout = try self.source("Sources/ClashBar/Views/MenuBar/Root/MenuBarRoot+Layout.swift")
        let update = try self.functionBody(layout, signature: "func updateCurrentTabContentHeight")
        XCTAssertTrue(update.contains("regionLockFoldAnimating"), "冻结期间须检查标记")
        XCTAssertTrue(
            update.contains("regionLockFoldLastMeasuredHeight = normalized"),
            "冻结期间须缓存测量值而非采纳")
        XCTAssertTrue(
            layout
                .contains(
                    "updateCurrentTabContentHeight(self.appViewModel.regionLockFoldLastMeasuredHeight, for: .network)"),
            "复位处须显式补报缓存高度")

        let root = try self.source("Sources/ClashBar/Views/MenuBar/Root/MenuBarRootView.swift")
        XCTAssertTrue(root.contains("regionLockFoldAnimating"), "根视图须观察冻结标记复位")
        XCTAssertTrue(root.contains("reportRegionLockFoldFinalHeight"), "根视图须在复位处补报")

        let regionLockView = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let exitView = try self.source("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        XCTAssertTrue(regionLockView.contains("regionLockNoteFoldToggle()"), "设置卡折叠头须触发冻结")
        XCTAssertTrue(exitView.contains("regionLockNoteFoldToggle()"), "检测块折叠头须触发冻结")
    }

    /// 弹层可用条件不受启用前检查影响：canConfirm 体内不引用 preflight。
    func testCanConfirmUnaffectedByPreflight() throws {
        let text = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let canConfirm = try self.functionBody(text, signature: "private var canConfirm: Bool")
        XCTAssertFalse(canConfirm.contains("preflight"), "canConfirm 不得受启用前检查判定影响")
    }

    // MARK: - §6.1／§6.3 折叠状态记忆

    /// 三个 @AppStorage 声明的键与常量逐字相等，默认值 false／false／true。
    func testFoldStatePersistence() throws {
        XCTAssertEqual(RegionLockUIStateKeys.advancedExpanded, "clashbar.regionlock.advanced.expanded")
        XCTAssertEqual(RegionLockUIStateKeys.boundaryExpanded, "clashbar.regionlock.boundary.expanded")
        XCTAssertEqual(RegionLockUIStateKeys.exitCheckExpanded, "clashbar.regionlock.exit_check.expanded")

        let system = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView.swift")
        let regionLock = try self.source("Sources/ClashBar/Views/MenuBar/SystemTabView+RegionLock.swift")
        let exitRegion = try self.source("Sources/ClashBar/Views/MenuBar/ExitRegionSectionView.swift")
        try self.assertAppStorage(system, constant: "advancedExpanded", default: "false")
        try self.assertAppStorage(regionLock, constant: "boundaryExpanded", default: "false")
        try self.assertAppStorage(exitRegion, constant: "exitCheckExpanded", default: "true")
    }

    private func assertAppStorage(_ text: String, constant: String, default expected: String) throws {
        let needle = "@AppStorage(RegionLockUIStateKeys.\(constant))"
        let range = try XCTUnwrap(text.range(of: needle), "缺 @AppStorage 声明：\(constant)")
        let lineEnd = text[range.upperBound...].firstIndex(of: "\n") ?? text.endIndex
        let line = text[range.lowerBound..<lineEnd]
        XCTAssertTrue(line.contains("Bool = \(expected)"), "\(constant) 默认值须为 \(expected)：\(line)")
    }

    /// 三个键互不相同，且不与仓库既有 @AppStorage 字面量键重名。
    func testFoldStateKeysUniqueAndNoCollision() throws {
        let keys = [
            RegionLockUIStateKeys.advancedExpanded,
            RegionLockUIStateKeys.boundaryExpanded,
            RegionLockUIStateKeys.exitCheckExpanded,
        ]
        XCTAssertEqual(Set(keys).count, 3, "三个折叠键须互不相同")

        let sources = Self.repoRoot.appendingPathComponent("Sources", isDirectory: true)
        let regex = try NSRegularExpression(pattern: "@AppStorage\\(\"([^\"]+)\"\\)")
        var existing: Set<String> = []
        let enumerator = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift",
                  let text = try? String(contentsOf: url, encoding: .utf8)
            else { continue }
            let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches {
                if let range = Range(match.range(at: 1), in: text) {
                    existing.insert(String(text[range]))
                }
            }
        }
        for key in keys {
            XCTAssertFalse(existing.contains(key), "折叠键与既有 @AppStorage 键重名：\(key)")
        }
    }

    // MARK: - §6.2 状态行与阻断原因映射

    private func statusLine(
        phase: RegionLockPhase,
        blockedReason: RegionLockBlockedReason? = nil,
        ipv4Only: Bool = false,
        hasManualConflict: Bool = false,
        progress: RegionLockProgress? = nil,
        expectedCountry: String = "US") -> RegionLockStatusLine?
    {
        AppViewModel.regionLockSettingsStatusLine(
            phase: phase,
            blockedReason: blockedReason,
            ipv4Only: ipv4Only,
            hasManualConflict: hasManualConflict,
            progress: progress,
            expectedCountry: expectedCountry)
    }

    func testStatusLineMapping() throws {
        // S0：未启用无状态行。
        XCTAssertNil(self.statusLine(phase: .idle))

        // S3：待核验无进度／有进度。
        let pending = try XCTUnwrap(self.statusLine(phase: .pendingVerification))
        XCTAssertEqual(pending.key, "ui.proxy.region_lock_pending")
        XCTAssertEqual(pending.arguments, [])
        XCTAssertNil(pending.suffixKey)
        XCTAssertEqual(pending.tint, .neutral)
        XCTAssertEqual(pending.symbol, "arrow.triangle.2.circlepath")
        let progressing = try XCTUnwrap(
            self.statusLine(phase: .pendingVerification, progress: RegionLockProgress(completed: 12, total: 64)))
        XCTAssertEqual(progressing.key, "ui.proxy.region_lock_pending_progress")
        XCTAssertEqual(progressing.arguments, ["12", "64"])
        // 最终文案须含「12/64」：占位符 %@ 配 [String] 参数（防 %d 读 String 指针回归）。
        // L10n.t 在 swift test 进程不解析资源 bundle（Bundle.main 为 xctest 工具目录、moduleBundle 为 nil，
        // 返回 key 本身），故取源语言包格式串，经与 L10n.t 内部一致的 String(format:locale:arguments:) 断言。
        let zhFormat = try XCTUnwrap(self.table("zh-Hans")[progressing.key])
        let zhProgress = String(
            format: zhFormat,
            locale: Locale(identifier: AppLanguage.zhHans.localeIdentifier),
            arguments: progressing.arguments)
        XCTAssertTrue(zhProgress.contains("12/64"), "zh 进度文案格式化错误：\(zhProgress)")
        let enFormat = try XCTUnwrap(self.table("en")[progressing.key])
        let enProgress = String(
            format: enFormat,
            locale: Locale(identifier: AppLanguage.en.localeIdentifier),
            arguments: progressing.arguments)
        XCTAssertTrue(enProgress.contains("12/64"), "en 进度文案格式化错误：\(enProgress)")

        // S4：已锁定（主 key 恒为 badge）；仅 IPv4 只追加后缀。
        let locked = try XCTUnwrap(self.statusLine(phase: .locked))
        XCTAssertEqual(locked.key, "ui.proxy.region_lock_badge")
        XCTAssertEqual(locked.arguments, ["US"])
        XCTAssertNil(locked.suffixKey)
        XCTAssertEqual(locked.tint, .positive)
        XCTAssertEqual(locked.symbol, "lock.fill")
        let ipv4 = try XCTUnwrap(self.statusLine(phase: .locked, ipv4Only: true))
        XCTAssertEqual(ipv4.key, "ui.proxy.region_lock_badge", "设置卡有意偏离徽标函数的短文案口径")
        XCTAssertEqual(ipv4.arguments, ["US"])
        XCTAssertEqual(ipv4.suffixKey, "ui.proxy.region_lock_ipv4_only")
        XCTAssertEqual(ipv4.tint, .positive)

        // S5：手选冲突优先于相位色（locked／pendingVerification）。
        let conflict = try XCTUnwrap(self.statusLine(phase: .locked, hasManualConflict: true))
        XCTAssertEqual(conflict.key, "ui.proxy.region_lock_conflict")
        XCTAssertEqual(conflict.tint, .warning)
        XCTAssertEqual(conflict.symbol, "exclamationmark.circle")
        let pendingConflict = try XCTUnwrap(self.statusLine(phase: .pendingVerification, hasManualConflict: true))
        XCTAssertEqual(pendingConflict.key, "ui.proxy.region_lock_conflict")

        // S6／S7：阻断统一文案（函数输入相同，区分在视图层）。
        for reason in [RegionLockBlockedReason.unverified, .unknown, .deviated, .unavailable, .optionInvalid] {
            let blocked = try XCTUnwrap(self.statusLine(phase: .blocked, blockedReason: reason))
            XCTAssertEqual(blocked.key, "ui.proxy.region_lock_reject_blocked")
            XCTAssertEqual(blocked.tint, .critical)
            XCTAssertEqual(blocked.symbol, "exclamationmark.octagon")
        }
        // 阻断优先于冲突提示。
        let blockedConflict = try XCTUnwrap(self.statusLine(phase: .blocked, hasManualConflict: true))
        XCTAssertEqual(blockedConflict.key, "ui.proxy.region_lock_reject_blocked")

        // S8／S9。
        let failed = try XCTUnwrap(self.statusLine(phase: .applyFailed))
        XCTAssertEqual(failed.key, "ui.proxy.region_lock_apply_failed")
        XCTAssertEqual(failed.tint, .critical)
        XCTAssertEqual(failed.symbol, "xmark.octagon")
        let unconfirmed = try XCTUnwrap(self.statusLine(phase: .protectionUnconfirmed))
        XCTAssertEqual(unconfirmed.key, "ui.proxy.region_lock_inactive")
        XCTAssertEqual(unconfirmed.tint, .warning)
        XCTAssertEqual(unconfirmed.symbol, "exclamationmark.shield")
    }

    private func reasonLine(
        blockedReason: RegionLockBlockedReason?,
        environment: RegionLockEnvironmentSampleFailure? = nil,
        expectedCountry: String = "US",
        measuredCountries: Set<String> = [],
        option: String = "美国AI") -> RegionLockBlockedReasonLine?
    {
        AppViewModel.regionLockBlockedReasonLine(
            blockedReason: blockedReason,
            environmentUnequivalenceReason: environment,
            expectedCountry: expectedCountry,
            measuredCountries: measuredCountries,
            option: option,
            t: { key, args in key + "|" + args.map { String(describing: $0) }.joined() })
    }

    func testBlockedReasonLineMapping() throws {
        // 环境不可证优先于其余原因。
        let env = try XCTUnwrap(self.reasonLine(
            blockedReason: .deviated, environment: .corpProxyNodeMissing))
        XCTAssertEqual(env.key, "ui.settings.region_lock_blocked_reason.environment")
        XCTAssertEqual(env.arguments.count, 1)

        let pending = try XCTUnwrap(self.reasonLine(blockedReason: .unverified))
        XCTAssertEqual(pending.key, "ui.settings.region_lock_blocked_reason.pending")
        XCTAssertEqual(pending.arguments, [])

        let unknown = try XCTUnwrap(self.reasonLine(blockedReason: .unknown))
        XCTAssertEqual(unknown.key, "ui.settings.region_lock_blocked_reason.unknown")
        XCTAssertEqual(unknown.arguments, [])

        let deviated = try XCTUnwrap(self.reasonLine(
            blockedReason: .deviated, expectedCountry: "US", measuredCountries: ["JP", "KR"]))
        XCTAssertEqual(deviated.key, "ui.settings.region_lock_blocked_reason.deviated")
        XCTAssertEqual(deviated.arguments, ["US", "JP, KR"])

        let unavailable = try XCTUnwrap(self.reasonLine(
            blockedReason: .unavailable, expectedCountry: "US", option: "美国AI"))
        XCTAssertEqual(unavailable.key, "ui.settings.region_lock_blocked_reason.unavailable")
        XCTAssertEqual(unavailable.arguments, ["美国AI", "US"])

        let invalid = try XCTUnwrap(self.reasonLine(blockedReason: .optionInvalid))
        XCTAssertEqual(invalid.key, "ui.settings.region_lock_blocked_reason.option_invalid")
        XCTAssertEqual(invalid.arguments, [])

        XCTAssertNil(self.reasonLine(blockedReason: nil))
    }

    /// 环境分支参数恰为 reasonText(t:) 在同一 t 下的输出，函数不自行本地化。
    func testBlockedReasonLineEnvironmentArgument() throws {
        let failure = RegionLockEnvironmentSampleFailure.dnsField(field: "dns.nameserver", shape: .notAddressList)
        let line = try XCTUnwrap(self.reasonLine(blockedReason: .unknown, environment: failure))
        XCTAssertEqual(line.key, "ui.settings.region_lock_blocked_reason.environment")
        XCTAssertEqual(line.arguments, ["app.regionlock.environment_field_not_address_list|dns.nameserver"])
    }

    func testAdvancedModifiedCount() {
        XCTAssertEqual(AppViewModel.regionLockAdvancedModifiedCount(RegionLockPolicyRecord()), 0)
        var two = RegionLockPolicyRecord()
        two.probeIntervalHours = 12
        two.sticky = false
        XCTAssertEqual(AppViewModel.regionLockAdvancedModifiedCount(two), 2)
        var groupsAndAccount = RegionLockPolicyRecord()
        groupsAndAccount.generalExcludedGroups = ["TELEGRAM", "Google"]
        groupsAndAccount.accountRegion = "JP"
        XCTAssertEqual(AppViewModel.regionLockAdvancedModifiedCount(groupsAndAccount), 2)
    }

    // MARK: - §6.4 启用前检查判定

    func testPreflightJudgment() {
        let okSample = RegionLockEnvironmentSample(summary: nil, failure: nil)
        XCTAssertEqual(
            AppViewModel.regionLockEnablePreflight(sample: okSample, probeBinaryAvailable: true), .ok)

        let failures: [RegionLockEnvironmentSampleFailure] = [
            .productUnreadable,
            .yamlUnparsable,
            .dnsField(field: "dns.nameserver", shape: .notAddressList),
            .dnsField(field: "dns.nameserver-policy", shape: .notAddressOrAddressList),
            .corpProxyNodeMissing,
            .corpProxyNodeIncomplete,
        ]
        for failure in failures {
            let sample = RegionLockEnvironmentSample(summary: nil, failure: failure)
            XCTAssertEqual(
                AppViewModel.regionLockEnablePreflight(sample: sample, probeBinaryAvailable: true),
                .willBlock(reason: .environmentUnprovable(failure)))
        }

        XCTAssertEqual(
            AppViewModel.regionLockEnablePreflight(sample: okSample, probeBinaryAvailable: false),
            .willBlock(reason: .probeBinaryMissing))
        // 两者同时：环境原因优先。
        let envSample = RegionLockEnvironmentSample(summary: nil, failure: .productUnreadable)
        XCTAssertEqual(
            AppViewModel.regionLockEnablePreflight(sample: envSample, probeBinaryAvailable: false),
            .willBlock(reason: .environmentUnprovable(.productUnreadable)))
    }

    // MARK: - §6.4 入口接线与采样重构等价（模型夹具）

    private let baseConfigYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, DIRECT]
      - name: 美国AI
        type: select
        proxies: [直连静态]
    rules:
      - MATCH,国外AI
    """

    private let badDNSConfigYAML = """
    dns:
      enable: true
      nameserver: 42
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [DIRECT]
    rules:
      - MATCH,国外AI
    """

    private var configURL: URL {
        self.directories.configDirectoryURL.appendingPathComponent("wt-l4ux.yaml")
    }

    private func makeEnvironment(configYAML: String) throws {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        try FileManager.default.createDirectory(
            at: self.directories.configDirectoryURL, withIntermediateDirectories: true)
        try configYAML.data(using: .utf8)?.write(to: self.configURL, options: .atomic)
    }

    private func makeModel() -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: RegionLockUXTestCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: self.directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: self.directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: self.directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        self.addTeardownBlock {
            for machine in model.remoteMachineStore.machines {
                model.remoteMachineStore.removeMachine(id: machine.id)
            }
            model.remoteMachineStore.resetActiveTarget()
        }
        return model
    }

    private func preparedModel(configYAML: String) throws -> AppViewModel {
        try self.makeEnvironment(configYAML: configYAML)
        let model = self.makeModel()
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(self.configURL)
        _ = try XCTUnwrap(model.manualSelectionConfigID)
        return model
    }

    /// 入口接线：正常配置＋内核存在→.ok，弹层可见，运行态原因未被改写（纯读）。
    func testEnablePreflightWiringOk() throws {
        let model = try self.preparedModel(configYAML: self.baseConfigYAML)
        try Data("#!/bin/sh\n".utf8).write(to: model.workingDirectoryManager.managedMihomoBinaryURL)
        model.regionLockState.environmentUnequivalenceReason = nil
        model.requestRegionLockEnable()
        XCTAssertEqual(model.regionLockEnablePreflight, .ok)
        XCTAssertTrue(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockState.environmentUnequivalenceReason, "启用前检查须纯读，不改写运行态")
    }

    /// 入口接线：环境不可证→willBlock，弹层可见，运行态原因仍未被改写。
    func testEnablePreflightWiringBlocks() throws {
        let model = try self.preparedModel(configYAML: self.badDNSConfigYAML)
        model.regionLockState.environmentUnequivalenceReason = nil
        model.requestRegionLockEnable()
        XCTAssertEqual(
            model.regionLockEnablePreflight,
            .willBlock(reason: .environmentUnprovable(.dnsField(field: "dns.nameserver", shape: .notAddressList))))
        XCTAssertTrue(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockState.environmentUnequivalenceReason, "启用前检查须纯读，不改写运行态")
    }

    /// 采样重构等价：纯读版本与留痕版本的 summary／failure 逐项相等；
    /// 纯读不改写运行态，留痕版本才写。
    func testEnvironmentSampleRefactorEquivalence() throws {
        let model = try self.preparedModel(configYAML: self.badDNSConfigYAML)
        model.regionLockState.environmentUnequivalenceReason = nil
        let pure = model.regionLockEnvironmentSample()
        XCTAssertNotNil(pure.failure)
        XCTAssertNil(model.regionLockState.environmentUnequivalenceReason, "纯读采样不得改写运行态")
        let probe = model.regionLockProbeEnvironmentSample()
        XCTAssertEqual(pure.summary, probe.summary)
        XCTAssertEqual(pure.failure, probe.failure)
        XCTAssertEqual(model.regionLockState.environmentUnequivalenceReason, probe.failure, "留痕版本须写运行态")
    }
}

/// 测试内核替身：不可变常量 final 类，直接 Sendable（不用 @unchecked）。
private final class RegionLockUXTestCore: MihomoControlling, Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .running(pid: 99) }
    var isRunning: Bool { true }
    var currentLaunchGeneration: UInt64 { 0 }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}
