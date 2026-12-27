import SwiftUI
import UniformTypeIdentifiers

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

struct ProcessPicker: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let active: Bool
    let records: [ProcessEntry]
    let cancel: () -> Void
    let select: ([ProcessEntry]) -> Void
    @State private var source = 0
    @State private var query = ""
    @State private var refresh = UUID()
    @State private var choices: [ProcessChoice] = []
    @State private var selection: [ProcessEntry] = []
    @State private var loading = false
    @State private var missing = false
    @State private var request = UUID()
    @State private var chooseFile = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: T.space4) {
            HStack(spacing: T.space6) {
                Button(action: self.cancel) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(IconButtonStyle(size: 20))
                .accessibilityLabel(self.tr("process.back"))
                Spacer()
                Button(self.tr("ui.action.refresh")) { self.refresh = UUID() }
                    .appBorderedButtonStyle()
                Button(self.tr("process.manual")) {
                    self.select([ProcessEntry(key: ProcessKey(.name, ""), target: nil)])
                }
                .appBorderedButtonStyle()
            }
            self.sourceSegment
            TextField(self.tr("process.search"), text: self.$query)
                .appTextField()
            if self.source == 2, self.missing {
                Text(self.tr("process.missing"))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
            }
            if self.loading { ProgressView().controlSize(.small) }
            if self.choices.filter(self.matches).isEmpty, !self.loading {
                Text(self.tr("process.noMatch"))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, T.space6)
            } else {
                ScrollView {
                    LazyVStack(spacing: T.space2) {
                        ForEach(self.choices.filter(self.matches)) { item in
                            self.choice(item)
                        }
                    }
                }
                .frame(height: min(CGFloat(self.choices.filter(self.matches).count) * 42 + 8, 240))
            }
            HStack(spacing: T.space4) {
                Button(self.tr("process.other")) { self.chooseFile = true }
                    .appBorderedButtonStyle()
                Spacer()
                Button(self.tr("process.next", self.selection.count)) { self.select(self.selection) }
                    .appBorderedButtonStyle()
                    .disabled(self.selection.isEmpty)
            }
        }
        .font(.app(size: T.FontSize.callout))
        .controlSize(.small)
        .menuRowPadding()
        .groupedSection()
        .task(id: self.refresh) { await self.load() }
        .onChange(of: self.source) { _ in self.refresh = UUID() }
        .onChange(of: self.active) { _ in self.refresh = UUID() }
        .onDisappear { self.setStreaming(false) }
        .onReceive(self.appViewModel.connectionsStore.$connections.dropFirst()) { connections in
            guard self.source == 2, self.active, !self.appViewModel.isRemoteTarget else { return }
            self.request = UUID()
            self.show(connections)
        }
        .fileImporter(
            isPresented: self.$chooseFile,
            allowedContentTypes: [.applicationBundle],
            allowsMultipleSelection: true)
        { result in
            if let urls = try? result.get() {
                let extra = urls.map(ProcessChoice.init(application:))
                self.query = ""
                self.choices = ProcessChoice.distinct(extra + self.choices)
                for item in extra where self.existing(item) == nil && !self.selected(item) {
                    self.selection.append(item.entry)
                }
            }
        }
    }

    /// 来源三段＝面板模式切换器同款中性轨道＋ raised 选中段。
    private var sourceSegment: some View {
        HStack(spacing: 3) {
            self.sourceButton(self.tr("process.apps"), tag: 0)
            self.sourceButton(self.tr("process.running"), tag: 1)
            self.sourceButton(self.tr("process.connections"), tag: 2)
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(NeutralFill.track))
    }

    private func sourceButton(_ title: String, tag: Int) -> some View {
        let selected = self.source == tag
        return Button {
            self.source = tag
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

    private func existing(_ item: ProcessChoice) -> ProcessEntry? {
        self.records.first { $0.key == item.key || $0.original == item.key }
    }

    private func selected(_ item: ProcessChoice) -> Bool {
        self.selection.contains { $0.key == item.key }
    }

    private func matches(_ item: ProcessChoice) -> Bool {
        self.query.isEmpty || item.name.localizedCaseInsensitiveContains(self.query)
            || item.path?.localizedCaseInsensitiveContains(self.query) == true
    }

    private func choice(_ item: ProcessChoice) -> some View {
        let existing = self.existing(item)
        return Button {
            if let existing {
                self.select([existing])
            } else if self.selected(item) {
                self.selection.removeAll { $0.key == item.key }
            } else {
                self.selection.append(item.entry)
            }
        } label: {
            HStack(spacing: T.space6) {
                Image(systemName: existing != nil ? "pencil" : self.selected(item) ? "checkmark.square.fill" : "square")
                    .foregroundStyle(existing != nil || self.selected(item) ? nativeAccent : nativeSecondaryLabel)
                VStack(alignment: .leading, spacing: T.space1) {
                    Text(item.name)
                        .font(.app(size: T.FontSize.body, weight: .medium))
                        .foregroundStyle(nativePrimaryLabel)
                    Text(item.path ?? item.key.value)
                        .font(.app(size: T.FontSize.caption))
                        .foregroundStyle(nativeSecondaryLabel)
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(self.selected(item) ? self.tr("process.selected") : "")
    }

    private func setStreaming(_ enabled: Bool) {
        let model = self.appViewModel
        guard model.processConnectionPickerVisible != enabled else { return }
        model.processConnectionPickerVisible = enabled
        model.updateDataAcquisitionPolicy()
    }

    private func show(_ connections: [ConnectionSummary]) {
        let choices = ProcessChoice.connections(connections)
        self.choices = ProcessChoice.distinct(choices)
        self.missing = choices.isEmpty || choices.count < connections.count
        self.loading = false
    }

    private func load() async {
        self.setStreaming(self.active && self.source == 2 && !self.appViewModel.isRemoteTarget)
        guard self.active else { return }
        self.loading = true
        self.choices = []
        let values: [ProcessChoice]
        switch self.source {
        case 0:
            let task = Task.detached { ProcessChoice.installed() }
            values = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        case 1:
            let task = Task.detached { ProcessChoice.executables() }
            let programs = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
            values = ProcessChoice.running() + programs
        default:
            let id = UUID()
            self.request = id
            let snapshot = try? await self.appViewModel.currentProcessConnections()
            guard !Task.isCancelled, id == self.request, self.active, self.source == 2 else { return }
            self.show(snapshot ?? [])
            return
        }
        guard !Task.isCancelled else { return }
        self.choices = ProcessChoice.distinct(values)
        self.loading = false
    }
}
