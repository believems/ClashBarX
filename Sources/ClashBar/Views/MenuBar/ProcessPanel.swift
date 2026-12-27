import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

struct ProcessPanel: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let close: () -> Void

    @State private var search = ""
    @State private var filter = 0
    @State private var adding = false
    @State private var editing: [ProcessEntry] = []
    @State private var reset = false
    @State private var leaving = false
    @State private var firstAdd = false
    @Environment(\.colorScheme) private var colorScheme

    private var draft: ProcessBook {
        get { self.appViewModel.processSession?.draft ?? ProcessBook() }
        nonmutating set {
            self.appViewModel.processSession?.draft = newValue
            self.appViewModel.processMessage = nil
        }
    }

    private var outdated: Bool {
        self.appViewModel.processSession?.isOutdated(comparedTo: self.appViewModel.processBook) == true
    }

    private func discard() {
        self.draft = self.appViewModel.processBook
        self.appViewModel.processSession?.reviewRequired = false
    }

    private var changes: Int {
        let old = self.appViewModel.processBook
        let records = self.draft.records
        let prior = Dictionary(uniqueKeysWithValues: old.records.map { ($0.id, $0) })
        let ids = Set(records.map(\.id))
        let kept = old.records.filter { ids.contains($0.id) }.map(\.id)
        let order = records.map(\.id).filter { prior[$0] != nil }
        var changed = Set(records.filter { prior[$0.id] != $0 }.map(\.id))
        changed.formUnion(zip(kept, order).compactMap { $0 == $1 ? nil : $1 })
        return changed.count + old.records.count - kept.count + (old.enabled == self.draft.enabled ? 0 : 1)
    }

    var body: some View {
        let model = self.appViewModel
        VStack(spacing: T.space4) {
            if let session = model.processSession, !model.isRemoteTarget,
               session.path == model.configService.selectedConfig?.path
            {
                self.pages(session)
            } else {
                self.fallback(model)
            }
        }
        .font(.app(size: T.FontSize.callout))
        .controlSize(.small)
        .frame(maxWidth: .infinity)
        .disabled(model.processSaving)
        .task(id: model.processSourceKey) {
            self.editing = []
            self.adding = false
            await model.openProcessSession()
        }
        .confirmationDialog(
            self.tr("process.resetPrompt", self.draft.records.count),
            isPresented: self.$reset,
            titleVisibility: .visible)
        {
            Button(self.tr("process.reset"), role: .destructive) { self.draft.records = [] }
        }
        .confirmationDialog(self.tr("process.unsaved"), isPresented: self.$leaving, titleVisibility: .visible) {
                if !self.outdated, model.processSession?.reviewRequired != true {
                    Button(self.tr("ui.settings.core.apply_count", self.changes)) { self.apply(exit: true) }
                }
                Button(self.tr("ui.settings.core.discard"), role: .destructive) {
                    self.discard()
                    self.close()
                }
                Button(self.tr("process.continue"), role: .cancel) {}
            }
            .confirmationDialog(
                self.tr("process.enablePrompt"),
                isPresented: self.$firstAdd,
                titleVisibility: .visible)
            {
                Button(self.tr("process.enable")) { self.draft.enabled = true }
                Button(self.tr("process.keepOff"), role: .cancel) {}
            }
    }

    private func fallback(_ model: AppViewModel) -> some View {
        VStack(alignment: .leading, spacing: T.space4) {
            HStack {
                Button(self.tr("process.back"), action: self.close)
                    .appBorderedButtonStyle()
                Spacer()
            }
            Text(model.processMessage ?? self.tr(model.isRemoteTarget ? "process.local" : "process.source"))
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeSecondaryLabel)
            HStack(spacing: T.space4) {
                Button(self.tr("ui.action.refresh")) { Task { await model.openProcessSession() } }
                    .appBorderedButtonStyle()
                if !model.isRemoteTarget, !model.isRuntimeRunning, model.configService.selectedConfig != nil {
                    self.startWithoutOverrides
                }
            }
        }
        .menuRowPadding()
        .groupedSection()
    }

    private var startWithoutOverrides: some View {
        Button(self.tr("process.skip")) {
            Task { await self.appViewModel.startCore(skipProcessOverrides: true) }
        }
        .appBorderedButtonStyle()
    }

    private func pages(_ session: ProcessSession) -> some View {
        // top 对齐＋隐藏视图压 0 高：opacity(0) 仍占布局，会把可见页撑出上下留白。
        ZStack(alignment: .top) {
            let hidden = self.adding || !self.editing.isEmpty
            self.management(session)
                .opacity(hidden ? 0 : 1)
                .allowsHitTesting(!hidden)
                .accessibilityHidden(hidden)
                .frame(maxHeight: hidden ? 0 : nil)
                .clipped()
            if self.adding {
                ProcessPicker(
                    active: self.editing.isEmpty,
                    records: self.draft.records,
                    cancel: { self.adding = false },
                    select: { entries in
                        self.editing = entries
                    })
                    .opacity(self.editing.isEmpty ? 1 : 0)
                    .allowsHitTesting(self.editing.isEmpty)
                    .accessibilityHidden(!self.editing.isEmpty)
                    .frame(maxHeight: self.editing.isEmpty ? nil : 0)
                    .clipped()
            }
            if !self.editing.isEmpty {
                ProcessEditor(
                    session: session,
                    entries: self.editing,
                    cancel: { self.editing = [] },
                    finish: { records in
                        let prompt = self.draft.records.isEmpty && !self.draft.enabled
                        self.draft.records = records
                        self.editing = []
                        self.adding = false
                        self.firstAdd = prompt
                    })
            }
        }
    }

    private func management(_ session: ProcessSession) -> some View {
        VStack(spacing: T.space4) {
            HStack(spacing: T.space6) {
                Button {
                    if self.changes == 0, !self.outdated { self.close() } else { self.leaving = true }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(IconButtonStyle(size: 20))
                .accessibilityLabel(self.tr("process.back"))
                Spacer()
                Text(self.tr("process.title"))
                    .font(.app(size: T.FontSize.body, weight: .semibold))
                    .foregroundStyle(nativePrimaryLabel)
                Spacer()
                Toggle(self.tr("process.enable"), isOn: Binding(
                    get: { self.draft.enabled }, set: { self.draft.enabled = $0 }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }
            Text(self.appViewModel.selectedConfigName)
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeSecondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            self.notices(session)
            TextField(self.tr("process.search"), text: self.$search)
                .appTextField()
            self.filterSegment
            self.list(session)
            self.footer
        }
        .menuRowPadding()
        .groupedSection()
    }

    /// 三段过滤＝面板模式切换器同款中性轨道＋ raised 选中段（不用系统 segmented 灰块）。
    private var filterSegment: some View {
        HStack(spacing: 3) {
            self.filterButton(self.tr("process.all"), tag: 0)
            self.filterButton(self.tr("process.personal"), tag: 1)
            self.filterButton(self.tr("process.original"), tag: 2)
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(NeutralFill.track))
    }

    private func filterButton(_ title: String, tag: Int) -> some View {
        let selected = self.filter == tag
        return Button {
            self.filter = tag
        } label: {
            Text(title)
                .font(.app(size: T.FontSize.caption, weight: selected ? .semibold : .medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .foregroundStyle(selected ? nativePrimaryLabel : nativeSecondaryLabel)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(InteractiveFill.raisedSegment(self.colorScheme))
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func notices(_ session: ProcessSession) -> some View {
        let model = self.appViewModel
        let invalid = session.invalid.count
        return VStack(alignment: .leading, spacing: T.space1) {
            if !model.isRuntimeRunning { Text(self.tr("process.pending")) }
            if model.currentMode != .rule { Text(self.tr("process.mode")) }
            // 账本启用时合成引擎已强制 find-process-mode: always，off 提示只在未启用时成立。
            if session.source.detectionOff, !session.draft.enabled {
                Text(self.tr("process.detection"))
            } else if model.isRuntimeRunning, model.currentMode == .rule {
                ProcessConnectionNotice(store: model.connectionsStore)
            }
            if session.source.providers, session.catalog == nil {
                Text(self.tr("process.checking"))
            } else if invalid > 0 { Text(self.tr("process.invalidCount", invalid)) }
            if session.reviewRequired, session.draft.revision == model.processBook.revision {
                Button(self.tr("process.review")) { model.processSession?.reviewRequired = false }
                    .appBorderedButtonStyle()
            }
            if session.draft.revision != model.processBook.revision {
                Text(self.tr("process.outdated"))
            } else if let message = model.processMessage {
                Text(message)
            }
        }
        .font(.app(size: T.FontSize.caption))
        .foregroundStyle(nativeSecondaryLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func list(_ session: ProcessSession) -> some View {
        let records = session.draft.records
        let originals = Set(records.compactMap(\.original))
        let personal = records.filter { entry in
            self.filter != 2 && self.matches([entry.appName, entry.path, entry.key.value, entry.target?.name])
        }
        let source = session.source.items.filter { item in
            (self.filter == 2 || (self.filter == 0 && !originals.contains(item.key)))
                && self.matches([item.key.value, item.policy])
        }
        let invalid = session.invalid
        return Group {
            if personal.isEmpty, source.isEmpty {
                self.emptyList
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(personal) { entry in
                            let bad = invalid.contains(entry.id) || session.missingPaths.contains(entry.path ?? "")
                            if self.filter == 0, self.search.isEmpty {
                                self.personalRow(entry, invalid: bad)
                                    .draggable(entry.id.uuidString)
                                    .dropDestination(for: String.self) { values, _ in
                                        guard let value = values.first,
                                              let start = records.firstIndex(where: { $0.id.uuidString == value }),
                                              let end = records.firstIndex(where: { $0.id == entry.id }),
                                              start != end, self.draft.records == records else { return false }
                                        var moved = records
                                        moved.insert(moved.remove(at: start), at: end)
                                        self.draft.records = moved
                                        return true
                                    }
                            } else {
                                self.personalRow(entry, invalid: bad)
                            }
                        }
                        ForEach(source) { item in
                            let existing = records.first { $0.original == item.key }
                            let target = session.source.targets.first { $0.name == item.policy }
                                ?? ProcessTarget(.node, item.policy)
                            let entry = existing ?? ProcessEntry(original: item.key, key: item.key, target: target)
                            Button {
                                self.editing = [entry]
                            } label: {
                                self.label(
                                    item.key.value,
                                    detail: "#\(item.id + 1)  " + item.key.kind.rawValue,
                                    policy: item.policy,
                                    badge: "process.original")
                            }
                            .contextMenu { self.actions(entry) }
                        }
                        if self.filter != 1 {
                            ForEach(session.source.readOnly, id: \.self) { index in
                                let line = session.source.rules[index]
                                if self.matches([line]) {
                                    Text(self.tr("process.readOnly") + " " + line)
                                        .font(.app(size: T.FontSize.caption))
                                        .foregroundStyle(nativeSecondaryLabel)
                                        .textSelection(.enabled)
                                        .menuRowPadding(vertical: T.space2)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .frame(height: min(CGFloat(personal.count + source.count) * 44 + 8, 260))
            }
        }
    }

    /// 空态＝紧凑卡（图标＋文案＋添加按钮），不让空 ScrollView 撑出大片留白。
    private var emptyList: some View {
        VStack(spacing: T.space4) {
            Image(systemName: "app.badge")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(nativeTertiaryLabel)
            Text(self.search.isEmpty && self.filter == 0
                ? self.tr("process.empty")
                : self.tr("process.noMatch"))
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeSecondaryLabel)
            // 添加入口统一在 footer 常驻，空态只留引导，避免同屏重复按钮。
            if !(self.search.isEmpty && self.filter == 0) {
                Button(self.tr("process.clear")) { self.search = ""; self.filter = 0 }
                    .appBorderedButtonStyle()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, T.space6)
    }

    private func matches(_ values: [String?]) -> Bool {
        self.search.isEmpty || values.contains { $0?.localizedCaseInsensitiveContains(self.search) == true }
    }

    private func personalRow(_ entry: ProcessEntry, invalid: Bool) -> some View {
        let badge = invalid ? "process.invalidItem" : !entry.enabled ? "process.paused"
            : entry.original == nil ? "process.custom" : "process.personal"
        return Button {
            self.editing = [entry]
        } label: {
            self.label(
                entry.appName ?? entry.key.value,
                detail: entry.key.kind.rawValue + " " + entry.key.value,
                policy: entry.target?.name ?? self.tr("process.disabled"),
                badge: badge,
                path: entry.path)
        }
        .contextMenu { self.actions(entry) }
    }

    private func label(
        _ title: String, detail: String, policy: String, badge: String, path: String? = nil) -> some View
    {
        HStack(spacing: T.space6) {
            if let path {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().frame(width: 22, height: 22)
            } else {
                Image(systemName: "app")
                    .foregroundStyle(nativeSecondaryLabel)
                    .frame(width: 22)
            }
            VStack(alignment: .leading, spacing: T.space1) {
                Text(title)
                    .font(.app(size: T.FontSize.body, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                Text(detail)
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: T.space1) {
                Text(policy)
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                Text(self.tr(badge))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
            }
            .frame(maxWidth: 108, alignment: .trailing)
        }
        .lineLimit(1)
        .truncationMode(.middle)
        .frame(height: 44)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func actions(_ entry: ProcessEntry) -> some View {
        Button(self.tr("process.edit")) { self.editing = [entry] }
        if let original = entry.original {
            Button(self.tr("process.disable")) {
                var disabled = entry
                disabled.key = original
                disabled.target = nil
                disabled.enabled = true
                self.editing = [disabled]
            }
        }
        if let index = self.draft.records.firstIndex(where: { $0.id == entry.id }) {
            Button(self.tr(entry.enabled ? "process.pause" : "process.resume")) {
                self.draft.records[index].enabled.toggle()
            }
            if self.filter == 0, self.search.isEmpty {
                Button(self.tr("process.up")) { self.draft.records.swapAt(index, index - 1) }.disabled(index == 0)
                Button(self.tr("process.down")) { self.draft.records.swapAt(index, index + 1) }
                    .disabled(index + 1 == self.draft.records.count)
            }
            Button(self.tr(entry.original == nil ? "ui.action.delete" : "process.restore")) {
                self.draft.records.remove(at: index)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: T.space4) {
            Button(self.tr("process.add")) { self.adding = true }
                .appBorderedButtonStyle()
            ChipMenu(title: self.tr("process.more"), symbol: "ellipsis.circle") {
                if !self.appViewModel.isRuntimeRunning { self.startWithoutOverrides }
                Button(self.tr("process.reset")) { self.reset = true }.disabled(self.draft.records.isEmpty)
                Button(self.tr("process.reload")) { Task { await self.appViewModel.reloadConfig() } }
                    .disabled(!self.appViewModel.isRuntimeRunning)
            }
            Spacer(minLength: 0)
            if self.outdated {
                Button(self.tr("process.latest"), action: self.discard)
                    .appBorderedButtonStyle()
            } else if self.changes > 0 {
                Button(self.tr("ui.settings.core.discard"), action: self.discard)
                    .appBorderedButtonStyle()
                Button(self.tr("process.apply", self.changes)) { self.apply(exit: false) }
                    .appBorderedButtonStyle()
                    .disabled(self.appViewModel.processSession?.reviewRequired == true
                        || self.draft.revision != self.appViewModel.processBook.revision)
            }
        }
    }

    private func apply(exit: Bool) {
        Task {
            if await self.appViewModel.saveProcesses(), exit { self.close() }
        }
    }
}

private struct ProcessConnectionNotice: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @ObservedObject var store: ConnectionsStore

    var body: some View {
        if self.store.connections.isEmpty {
            Text(self.tr("process.noTraffic"))
        } else if self.store.connections.contains(where: {
            $0.metadata?.process == nil && $0.metadata?.processPath == nil
        }) {
            Text(self.tr("process.unidentified"))
        } else {
            Text(self.tr("process.traffic"))
        }
    }
}
