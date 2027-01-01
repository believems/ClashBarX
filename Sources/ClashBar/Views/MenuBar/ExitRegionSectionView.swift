import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// 网络页「出口与 AI 地区」区块：一键检测出口信息与三项 AI 可用性，
/// 仅用户点击触发（无后台探测）；远程目标下检测的是本机，禁用并说明。
struct ExitRegionSectionView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: T.space2) {
            self.header

            VStack(alignment: .leading, spacing: 0) {
                self.content
            }
            .groupedSection()
        }
    }

    private var header: some View {
        HStack(spacing: T.space4) {
            Text(self.tr("ui.section.exit_region"))
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
                .padding(.leading, T.space8)
                .frame(minHeight: 22)
                .help(self.tr("ui.exit_region.section_tooltip"))

            Spacer(minLength: 0)

            Button {
                Task { await self.appViewModel.runExitRegionCheck() }
            } label: {
                Label(
                    self.appViewModel.isExitRegionChecking
                        ? self.tr("ui.exit_region.action.check_running")
                        : self.tr("ui.exit_region.action.check"),
                    systemImage: "globe")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
            .disabled(self.appViewModel.isRemoteTarget || self.appViewModel.isExitRegionChecking)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            if self.appViewModel.isRemoteTarget {
                self.hintRow(self.tr("ui.exit_region.remote_hint"), symbol: "network.badge.shield.half.filled")
            } else if let notice = self.appViewModel.exitRegionNotice {
                self.hintRow(notice, symbol: "exclamationmark.circle")
            }

            if let report = self.appViewModel.exitRegionReport {
                self.reportRows(report)
            } else if !self.appViewModel.isRemoteTarget {
                Text(self.tr("ui.exit_region.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
            }
        }
        .menuRowPadding(vertical: T.space4)
    }

    @ViewBuilder
    private func reportRows(_ report: ExitRegionCheckReport) -> some View {
        let unknown = self.tr("ui.exit_region.status.unknown")
        let location = [report.exitInfo.country, report.exitInfo.city]
            .compactMap(\.self)
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        self.valueRow(
            self.tr("ui.exit_region.label.ip"),
            value: report.exitInfo.ip ?? unknown,
            monospaced: true)
        self.valueRow(
            self.tr("ui.exit_region.label.location"),
            value: location.isEmpty ? unknown : location)
        self.valueRow(
            self.tr("ui.exit_region.label.org"),
            value: report.exitInfo.org ?? unknown)
        self.valueRow(
            self.tr("ui.exit_region.label.hosting"),
            value: report.exitInfo.isHosting.map { value in
                self.tr(value ? "ui.exit_region.hosting.yes" : "ui.exit_region.hosting.no")
            } ?? unknown)

        self.statusRow(self.tr("ui.exit_region.label.chatgpt"), status: report.chatgpt)
        self.statusRow(self.tr("ui.exit_region.label.claude"), status: report.claude)
        self.statusRow(self.tr("ui.exit_region.label.gemini"), status: report.gemini)

        if report.needsGeminiVerificationHint {
            self.hintRow(self.tr("ui.exit_region.gemini.hint"), symbol: "questionmark.circle")
        }

        HStack(spacing: T.space4) {
            Spacer(minLength: 0)

            Button {
                self.appViewModel.copyExitRegionReport()
            } label: {
                Label(self.tr("ui.exit_region.action.copy"), systemImage: "doc.on.doc")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
    }

    private func valueRow(_ title: String, value: String, monospaced: Bool = false) -> some View {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)

            Spacer(minLength: 0)

            Text(value)
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .monospaced(monospaced)
        }
    }

    private func statusRow(_ title: String, status: AIRegionStatus) -> some View {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)

            Spacer(minLength: 0)

            Text(self.statusTextText(status))
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(self.statusColor(status))
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private func hintRow(_ text: String, symbol: String) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .foregroundStyle(nativeTertiaryLabel)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func statusTextText(_ status: AIRegionStatus) -> String {
        switch status {
        case let .available(region):
            region.map { "\(self.tr("ui.exit_region.status.available")) (\($0))" }
                ?? self.tr("ui.exit_region.status.available")
        case let .restricted(region):
            region.map { "\(self.tr("ui.exit_region.status.restricted")) (\($0))" }
                ?? self.tr("ui.exit_region.status.restricted")
        case .unknown:
            self.tr("ui.exit_region.status.unknown")
        }
    }

    private func statusColor(_ status: AIRegionStatus) -> Color {
        switch status {
        case .available: nativePositive.opacity(T.Opacity.solid)
        case .restricted: nativeCritical.opacity(T.Opacity.solid)
        case .unknown: nativeTertiaryLabel
        }
    }
}
