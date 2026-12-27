import SwiftUI
import UniformTypeIdentifiers

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

struct ProcessEditor: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let session: ProcessSession
    let entries: [ProcessEntry]
    let cancel: () -> Void
    let finish: ([ProcessEntry]) -> Void
    @State private var edit: ProcessEntry
    @State private var disable: Bool
    @State private var choosing = false
    @State private var query = ""
    @State private var expand = false
    @State private var relink = false
    @State private var errorKey: String?

    init(
        session: ProcessSession,
        entries: [ProcessEntry],
        cancel: @escaping () -> Void,
        finish: @escaping ([ProcessEntry]) -> Void)
    {
        self.session = session
        self.entries = entries
        self.cancel = cancel
        self.finish = finish
        let entry = entries[0]
        self._edit = State(initialValue: entry)
        self._disable = State(initialValue: entry.original != nil && entry.target == nil)
    }

    private var affected: [ProcessRule] {
        self.session.source.items.filter { $0.key == self.edit.original }
    }

    private var valid: Bool {
        if self.disable { return self.edit.original != nil }
        guard let target = self.edit.target, self.session.targets.contains(target) else { return false }
        return self.edit.key.valid && self.entries.dropFirst().allSatisfy(\.key.valid)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            HStack(spacing: T.space6) {
                Button {
                    if self.choosing { self.choosing = false } else { self.cancel() }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(IconButtonStyle(size: 20))
                .accessibilityLabel(self.tr("process.back"))
                Spacer()
                if !self.choosing {
                    Button(self.tr("process.done"), action: self.save)
                        .appBorderedButtonStyle()
                        .disabled(!self.valid)
                }
            }
            if self.choosing {
                self.targets
            } else {
                VStack(alignment: .leading, spacing: T.space4) {
                    if self.entries.count == 1 { self.condition } else {
                        ForEach(self.entries) { item in
                            Text(item.path ?? item.key.value)
                                .font(.app(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .textSelection(.enabled)
                        }
                    }
                    if self.edit.original != nil {
                        Text(self.tr("process.affected", self.affected.count))
                            .font(.app(size: T.FontSize.body, weight: .semibold))
                            .foregroundStyle(nativePrimaryLabel)
                        ForEach(self.affected) { item in
                            Text("#\(item.id + 1)  " + item.key.rule(item.policy))
                                .font(.app(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .textSelection(.enabled)
                        }
                        Toggle(self.tr("process.disable"), isOn: self.$disable)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                    if !self.disable, !self.shadowed.isEmpty {
                        Text(self.tr("process.shadow"))
                            .font(.app(size: T.FontSize.body, weight: .semibold))
                            .foregroundStyle(nativePrimaryLabel)
                        ForEach(self.shadowed) { item in
                            Text("#\(item.id + 1)  " + item.key.rule(item.policy))
                                .font(.app(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .textSelection(.enabled)
                        }
                    }
                    Toggle(self.tr("process.active"), isOn: self.$edit.enabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    if !self.disable {
                        Button {
                            self.choosing = true
                        } label: {
                            HStack {
                                Text(self.edit.target?.name ?? self.tr("process.choose"))
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                                    .foregroundStyle(nativeTertiaryLabel)
                            }
                            .lineLimit(1)
                        }
                        .appBorderedButtonStyle()
                        if let target = self.edit.target {
                            Text(target.name)
                                .font(.app(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .textSelection(.enabled)
                        }
                    }
                    if !self.overlap.isEmpty {
                        Text(self.tr("process.overlap"))
                            .font(.app(size: T.FontSize.caption))
                            .foregroundStyle(nativeWarning)
                        ForEach(self.overlap, id: \.self) { item in
                            Text(item)
                                .font(.app(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .textSelection(.enabled)
                        }
                    }
                    if let errorKey {
                        Text(self.tr(errorKey))
                            .font(.app(size: T.FontSize.caption))
                            .foregroundStyle(nativeWarning)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.app(size: T.FontSize.callout))
        .controlSize(.small)
        .menuRowPadding()
        .groupedSection()
    }

    private var shadowed: [ProcessRule] {
        let keys = self.entries.count == 1 ? [self.edit.key] : self.entries.map(\.key)
        let outputs = Set(keys)
        return self.session.source.items.filter { $0.key != self.edit.original && outputs.contains($0.key) }
    }

    private var overlap: [String] {
        let result = self.proposed
        let ids = Set(self.entries.map(\.id))
        return result.overlapIndices(changed: ids).map { index in
            let record = result.records[index]
            return "#\(index + 1)  " + record.key.rule(record.target?.name ?? "")
        }
    }

    private var condition: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            if let name = self.edit.appName {
                Text(name)
                    .font(.app(size: T.FontSize.body, weight: .semibold))
                    .foregroundStyle(nativePrimaryLabel)
            }
            if let path = self.edit.path {
                Text(path)
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
                    .textSelection(.enabled)
                if self.session.missingPaths.contains(path) {
                    Text(self.tr("process.moved"))
                        .font(.app(size: T.FontSize.caption))
                        .foregroundStyle(nativeWarning)
                }
                Button(self.tr("process.relink")) { self.relink = true }
                    .appBorderedButtonStyle()
                    .fileImporter(isPresented: self.$relink, allowedContentTypes: [.applicationBundle]) { result in
                        guard let url = try? result.get() else { return }
                        let choice = ProcessChoice(application: url)
                        self.edit.path = choice.path
                        self.edit.appName = choice.name
                        self.edit.bundleID = choice.bundleID
                        self.edit.key = choice.key
                    }
            }
            Text(self.edit.key.kind.rawValue)
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeSecondaryLabel)
            Text(self.edit.key.value)
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativePrimaryLabel)
                .textSelection(.enabled)
            if self.edit.key.kind == .pathRegex {
                Text(self.tr("process.boundary"))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeSecondaryLabel)
            }
            if let range = self.edit.key.value.range(of: ".app/"), self.edit.key.kind == .path {
                let path = String(self.edit.key.value[..<range.upperBound].dropLast())
                Button(self.tr("process.whole")) { self.edit.key = .application(path) }
                    .appBorderedButtonStyle()
            }
            DisclosureGroup(self.tr("process.advanced"), isExpanded: self.$expand) {
                VStack(alignment: .leading, spacing: T.space4) {
                    ChipMenu(title: self.edit.key.kind.rawValue) {
                        ForEach(ProcessKind.allCases, id: \.self) { kind in
                            Button(kind.rawValue) { self.edit.key.kind = kind }
                        }
                    }
                    TextField(self.tr("process.expression"), text: self.$edit.key.value)
                        .appTextField()
                }
            }
            .onAppear { if self.edit.key.value.isEmpty { self.expand = true } }
            if !self.edit.key.valid {
                Text(self.tr("process.invalid"))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(nativeWarning)
            }
        }
    }

    private var targets: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            TextField(self.tr("process.choose"), text: self.$query)
                .appTextField()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: T.space2) {
                    self.options(.basic)
                    Text(self.tr("process.groups"))
                        .font(.app(size: T.FontSize.body, weight: .semibold))
                        .foregroundStyle(nativePrimaryLabel)
                    self.options(.group)
                    DisclosureGroup(self.tr("process.nodes")) { self.options(.node) }
                    if self.session.source.providers {
                        Text(self.tr(self.session.catalog == nil ? "process.checking" : "process.provider"))
                            .font(.app(size: T.FontSize.caption))
                            .foregroundStyle(nativeSecondaryLabel)
                        ForEach(self.session.catalog?.unavailable.sorted() ?? [], id: \.self) { name in
                            if self.query.isEmpty || name.localizedCaseInsensitiveContains(self.query) {
                                Label(name, systemImage: "nosign")
                                    .font(.app(size: T.FontSize.caption))
                                    .foregroundStyle(nativeSecondaryLabel)
                                    .lineLimit(1)
                                    .accessibilityHint(self.tr("process.provider"))
                            }
                        }
                    }
                }
            }
            .frame(height: min(CGFloat(self.session.targets.count) * 26 + 60, 220))
        }
    }

    private func options(_ kind: ProcessTarget.Kind) -> some View {
        let targets = self.session.targets.filter {
            $0.kind == kind && (self.query.isEmpty || $0.name.localizedCaseInsensitiveContains(self.query))
        }
        return ForEach(targets, id: \.self) { target in
            Button {
                self.edit.target = target
                self.choosing = false
                self.disable = false
            } label: {
                HStack {
                    Text(target.name)
                        .font(.app(size: T.FontSize.body))
                        .foregroundStyle(nativePrimaryLabel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                    if target == self.edit.target {
                        Image(systemName: "checkmark")
                            .foregroundStyle(nativeAccent)
                    }
                }
                .frame(height: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var proposed: ProcessBook {
        var book = self.session.draft
        for var entry in self.entries {
            if self.entries.count == 1 { entry = self.edit }
            entry.target = self.disable ? nil : self.edit.target
            entry.enabled = self.edit.enabled
            if self.disable, let key = entry.original { entry.key = key }
            if let index = book.records.firstIndex(where: { $0.id == entry.id }) {
                book.records[index] = entry
            } else {
                book.records.append(entry)
            }
        }
        return book
    }

    private func save() {
        guard self.valid else { return }
        let book = self.proposed
        do {
            try book.validate()
            self.finish(book.records)
        } catch {
            self.errorKey = "process.duplicate"
        }
    }
}
