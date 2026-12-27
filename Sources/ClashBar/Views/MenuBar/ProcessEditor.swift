import SwiftUI
import UniformTypeIdentifiers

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
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button(self.tr("process.back")) {
                    if self.choosing { self.choosing = false } else { self.cancel() }
                }
                Spacer()
                if !self.choosing {
                    Button(self.tr("process.done"), action: self.save).disabled(!self.valid)
                }
            }
            if self.choosing {
                self.targets
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if self.entries.count == 1 { self.condition } else {
                            ForEach(self.entries) { item in
                                Text(item.path ?? item.key.value).textSelection(.enabled)
                            }
                        }
                        if self.edit.original != nil {
                            Text(self.tr("process.affected", self.affected.count)).bold()
                            ForEach(self.affected) { item in
                                Text("#\(item.id + 1)  " + item.key.rule(item.policy)).textSelection(.enabled)
                            }
                            Toggle(self.tr("process.disable"), isOn: self.$disable)
                        }
                        if !self.disable, !self.shadowed.isEmpty {
                            Text(self.tr("process.shadow")).bold()
                            ForEach(self.shadowed) { item in
                                Text("#\(item.id + 1)  " + item.key.rule(item.policy)).textSelection(.enabled)
                            }
                        }
                        Toggle(self.tr("process.active"), isOn: self.$edit.enabled)
                        if !self.disable {
                            Button {
                                self.choosing = true
                            } label: {
                                HStack {
                                    Text(self.edit.target?.name ?? self.tr("process.choose"))
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                }.lineLimit(1)
                            }
                            if let target = self.edit.target {
                                Text(target.name).textSelection(.enabled)
                            }
                        }
                        if !self.overlap.isEmpty {
                            Text(self.tr("process.overlap")).foregroundStyle(.orange)
                            ForEach(self.overlap, id: \.self) { item in
                                Text(item).textSelection(.enabled)
                            }
                        }
                        if let errorKey { Text(self.tr(errorKey)).foregroundStyle(.red) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }
            }
        }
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
        VStack(alignment: .leading, spacing: 6) {
            if let name = self.edit.appName { Text(name).bold() }
            if let path = self.edit.path {
                Text(path).textSelection(.enabled)
                if self.session.missingPaths.contains(path) { Text(self.tr("process.moved")) }
                Button(self.tr("process.relink")) { self.relink = true }
                    .fileImporter(isPresented: self.$relink, allowedContentTypes: [.applicationBundle]) { result in
                        guard let url = try? result.get() else { return }
                        let choice = ProcessChoice(application: url)
                        self.edit.path = choice.path
                        self.edit.appName = choice.name
                        self.edit.bundleID = choice.bundleID
                        self.edit.key = choice.key
                    }
            }
            Text(self.edit.key.kind.rawValue).font(.caption)
            Text(self.edit.key.value).textSelection(.enabled)
            if self.edit.key.kind == .pathRegex { Text(self.tr("process.boundary")).font(.caption) }
            if let range = self.edit.key.value.range(of: ".app/"), self.edit.key.kind == .path {
                let path = String(self.edit.key.value[..<range.upperBound].dropLast())
                Button(self.tr("process.whole")) { self.edit.key = .application(path) }
            }
            DisclosureGroup(self.tr("process.advanced"), isExpanded: self.$expand) {
                Picker(self.tr("process.kind"), selection: self.$edit.key.kind) {
                    ForEach(ProcessKind.allCases, id: \.self) { kind in Text(kind.rawValue).tag(kind) }
                }.labelsHidden()
                TextField(self.tr("process.expression"), text: self.$edit.key.value)
            }
            .onAppear { if self.edit.key.value.isEmpty { self.expand = true } }
            if !self.edit.key.valid { Text(self.tr("process.invalid")).foregroundStyle(.orange) }
        }
    }

    private var targets: some View {
        VStack(alignment: .leading) {
            TextField(self.tr("process.choose"), text: self.$query)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    self.options(.basic)
                    Text(self.tr("process.groups")).bold()
                    self.options(.group)
                    DisclosureGroup(self.tr("process.nodes")) { self.options(.node) }
                    if self.session.source.providers {
                        Text(self.tr(self.session.catalog == nil ? "process.checking" : "process.provider"))
                            .font(.caption)
                        ForEach(self.session.catalog?.unavailable.sorted() ?? [], id: \.self) { name in
                            if self.query.isEmpty || name.localizedCaseInsensitiveContains(self.query) {
                                Label(name, systemImage: "nosign").foregroundStyle(.secondary).lineLimit(1)
                                    .accessibilityHint(self.tr("process.provider"))
                            }
                        }
                    }
                }
            }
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
                    Text(target.name).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    if target == self.edit.target { Image(systemName: "checkmark") }
                }.frame(height: 24).contentShape(Rectangle())
            }.buttonStyle(.plain)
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
