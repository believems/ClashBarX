import AppKit
import SwiftUI
import XCTest
@testable import ClashBar

/// B42：节点页签分组行名称列布局契约——组名永不被徽标盖住、徽标不溢出名称列。
/// 按真实面板宽度链（360 面板 → 344 内容 → groupedSection 4pt 内边距 → 行左 6 右 1）
/// 离屏渲染组行标签，经测量偏好取组名与徽标容器 frame，断言：
/// ①组名完整落在名称列内；②组名先拿到理想宽度（可缩放截断）；③徽标在组名右侧
/// 剩余空间内（不相交）；④常规状态徽标不溢出列宽（长组名状态徽标让位、列外裁剪）。
@MainActor
final class ProxyGroupRowLayoutTests: XCTestCase {
    private let longGroupName = "国外AI超长分组名称用于验证截断与徽标降级布局形态"

    // MARK: - 环境

    /// UserDefaults 隔离沿用 RegionLockOrchestrationTests 先例（argumentDomain
    /// 快照恢复式）：@AppStorage 不读宿主环境值，收尾原样恢复。
    private func isolateDefaults() {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var overrides = previous
        overrides["clashbar.proxy.group.show_latency_history"] = false
        overrides["clashbar.proxy.group.sort_nodes_by_latency"] = false
        defaults.setVolatileDomain(overrides, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
    }

    private func makeModel(
        groupName: String,
        phase: RegionLockPhase,
        manualTargetMissing: Bool = false) throws -> (AppViewModel, ProxyGroup)
    {
        self.isolateDefaults()
        let (model, home, configPath) = try SelectionTestSupport.makeModel()
        self.addTeardownBlock {
            try? FileManager.default.removeItem(at: home)
            SelectionRouterURLProtocol.reset()
        }
        model.configService.selectConfig(URL(fileURLWithPath: configPath))
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = groupName
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.regionLockState.phase = phase
        model.regionLockState.lockedGroup = groupName
        model.regionLockState.lockedOption = "美国AI"
        model.regionLockState.expectedCountry = "US"
        if manualTargetMissing {
            _ = model.manualSelectionStore.record(
                configID: configID,
                group: groupName,
                target: "已移除节点",
                origin: .user,
                inferred: false)
        }
        let group = ProxyGroup(name: groupName, type: "Selector", now: "美国AI", all: ["美国AI", "日本AI"])
        model.proxyGroups = [group]
        return (model, group)
    }

    // MARK: - 渲染与测量

    /// 真实宽度链：面板 360 → 根视图水平 8×2 → 内容 344；groupedSection 4×2 → 336；
    /// 行左 6 右 1 → GeometryReader 329。名称列宽经生产同一函数计算。
    /// 渲染整页 ProxyTabView（环境对象须安装在视图层级上），组行测量偏好自层内上传。
    private func renderAndMeasure(
        model: AppViewModel,
        group: ProxyGroup) throws -> (frames: ProxyGroupNameColumnFrames, columnName: CGFloat)
    {
        let tabView = ProxyTabView(rootViewModel: ProxyGroupsViewModel())
        let contentWidth = MenuBarLayoutTokens.panelWidth - MenuBarLayoutTokens.space8 * 2
        let rowWidth = contentWidth - MenuBarLayoutTokens.space4 * 2
            - MenuBarLayoutTokens.space6 - MenuBarLayoutTokens.space1
        let columns = tabView.proxyGroupMainColumnWidths(totalWidth: rowWidth, hasLeadingIcon: false)

        var captured = ProxyGroupNameColumnFrames()
        let root = ProxyTabView(rootViewModel: self.makeRootViewModel(model: model))
            .onPreferenceChange(ProxyGroupNameColumnFramesKey.self) { captured = $0 }
            .environmentObject(model)
            .environmentObject(model.proxyStore)
            .environmentObject(model.trafficStore)
            .environmentObject(model.connectionsStore)

        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: contentWidth, height: 900),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: contentWidth, height: 900)
        hosting.layoutSubtreeIfNeeded()
        window.layoutIfNeeded()
        let deadline = Date().addingTimeInterval(5)
        while captured.name == nil, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            hosting.layoutSubtreeIfNeeded()
        }
        return (captured, columns.name)
    }

    private func makeRootViewModel(model: AppViewModel) -> ProxyGroupsViewModel {
        let viewModel = ProxyGroupsViewModel()
        viewModel.updateFilteredProxyGroups(
            from: model.proxyGroups, hideHiddenGroups: false, currentMode: model.currentMode)
        return viewModel
    }

    /// 组名理想宽度（与视图同字体：13pt medium）。
    private func idealNameWidth(_ name: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: MenuBarLayoutTokens.FontSize.body, weight: .medium)
        return ceil((name as NSString).size(withAttributes: [.font: font]).width)
    }

    private func assertNameProtected(
        _ frames: ProxyGroupNameColumnFrames,
        columnName: CGFloat,
        name: String,
        badgesFitInColumn: Bool,
        file: StaticString = #filePath,
        line: UInt = #line) throws
    {
        let nameFrame = try XCTUnwrap(frames.name, "组名 frame 应被测量", file: file, line: line)
        XCTAssertGreaterThanOrEqual(nameFrame.minX, -0.5, "组名不得越出名称列左缘", file: file, line: line)
        XCTAssertLessThanOrEqual(nameFrame.maxX, columnName + 0.5, "组名必须完整落在名称列内", file: file, line: line)
        // 组名先拿到理想宽度（放不下才缩放截断）——旧布局里组名被徽标挤成细缝。
        let ideal = self.idealNameWidth(name)
        if ideal <= columnName - MenuBarLayoutTokens.space2 {
            XCTAssertGreaterThanOrEqual(
                nameFrame.width, ideal - 1.5,
                "组名应先拿到理想宽度，不得被徽标挤没", file: file, line: line)
        } else {
            // 长组名：缩放截断后仍须占据名称列主体（旧布局被徽标挤到约半列）。
            XCTAssertGreaterThanOrEqual(
                nameFrame.width, columnName * 0.7,
                "长组名缩放截断后仍应占据名称列主体，不得被徽标挤成细缝", file: file, line: line)
        }
        guard let badgesFrame = frames.badges else { return }
        XCTAssertGreaterThanOrEqual(
            badgesFrame.minX, nameFrame.maxX - 0.5,
            "徽标必须排在组名右侧剩余空间，不得与组名相交", file: file, line: line)
        if badgesFitInColumn {
            XCTAssertLessThanOrEqual(
                badgesFrame.maxX, columnName + 0.5,
                "常规状态徽标（含降级形态）不得溢出名称列", file: file, line: line)
        }
    }

    // MARK: - 四种状态

    /// 阻断＋手选徽标（BOSS 截图状态）：两枚徽标理想宽度远超列宽，须降级且不盖组名。
    func testBlockedWithManualBadgeKeepsGroupNameVisible() throws {
        let (model, group) = try self.makeModel(
            groupName: "国外AI", phase: .blocked, manualTargetMissing: true)
        XCTAssertNotNil(model.manualSelectionBadge(for: group), "手选徽标应在位")
        XCTAssertTrue(model.isRegionLockedGroup(group.name), "锁定组判定应在位")
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: model.regionLockState.phase,
                blockedReason: model.regionLockState.blockedReason,
                ipv4Only: false,
                hasManualConflict: false),
            "ui.proxy.region_lock_reject_blocked",
            "阻断相位徽标应在位")
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        XCTAssertNotNil(frames.badges, "徽标容器 frame 应被测量")
        try self.assertNameProtected(frames, columnName: columnName, name: "国外AI", badgesFitInColumn: true)
    }

    /// 已锁定无手选：单枚锁定徽标同样不得溢出盖名。
    func testLockedWithoutManualBadgeFitsColumn() throws {
        let (model, group) = try self.makeModel(groupName: "国外AI", phase: .locked)
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        XCTAssertNotNil(frames.badges, "锁定徽标容器 frame 应被测量")
        try self.assertNameProtected(frames, columnName: columnName, name: "国外AI", badgesFitInColumn: true)
    }

    /// 核验中：相位徽标不得溢出盖名。
    func testPendingVerificationBadgeFitsColumn() throws {
        let (model, group) = try self.makeModel(groupName: "国外AI", phase: .pendingVerification)
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        XCTAssertNotNil(frames.badges, "核验中徽标容器 frame 应被测量")
        try self.assertNameProtected(frames, columnName: columnName, name: "国外AI", badgesFitInColumn: true)
    }

    /// 长组名：组名占满列宽（缩放截断）仍完整在列内；徽标让位到列外裁剪，
    /// 布局上仍不得与组名相交。
    func testLongGroupNameNeverCovered() throws {
        let (model, group) = try self.makeModel(groupName: self.longGroupName, phase: .locked)
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        try self.assertNameProtected(
            frames, columnName: columnName, name: self.longGroupName, badgesFitInColumn: false)
    }

    /// 同族（L1 既有）：仅手选徽标一枚（fixedSize 文字）同样不得溢出盖名。
    func testManualOnlyBadgeDegradesWithoutCoveringName() throws {
        let (model, group) = try self.makeModel(
            groupName: "国外AI", phase: .idle, manualTargetMissing: true)
        XCTAssertNotNil(model.manualSelectionBadge(for: group), "手选徽标应在位")
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        XCTAssertNotNil(frames.badges, "手选徽标容器 frame 应被测量")
        try self.assertNameProtected(frames, columnName: columnName, name: "国外AI", badgesFitInColumn: true)
    }

    /// 无徽标常态：组名按理想宽度展示，行为与修复前一致。
    func testNoBadgesKeepsNameAtIdealWidth() throws {
        let (model, group) = try self.makeModel(groupName: "国外AI", phase: .idle)
        let (frames, columnName) = try self.renderAndMeasure(model: model, group: group)
        XCTAssertNil(frames.badges, "无徽标时不应有徽标 frame")
        let nameFrame = try XCTUnwrap(frames.name)
        XCTAssertEqual(nameFrame.width, min(self.idealNameWidth("国外AI"), columnName), accuracy: 1.5)
    }
}
