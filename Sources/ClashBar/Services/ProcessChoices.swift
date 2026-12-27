import AppKit

struct ProcessChoice: Identifiable, Sendable {
    let name: String
    let path: String?
    let bundleID: String?
    let key: ProcessKey

    var id: ProcessKey { self.key }

    init(name: String, path: String? = nil, bundleID: String? = nil, app: Bool = false) {
        self.name = name
        self.path = path
        self.bundleID = bundleID
        if let path {
            self.key = app ? .application(path) : ProcessKey(.path, path)
        } else {
            self.key = ProcessKey(.name, name)
        }
    }

    init(application url: URL) {
        let url = url.resolvingSymlinksInPath()
        self.init(
            name: url.deletingPathExtension().lastPathComponent,
            path: url.path,
            bundleID: Bundle(url: url)?.bundleIdentifier,
            app: true)
    }

    var entry: ProcessEntry {
        ProcessEntry(key: self.key, target: nil, appName: self.name, bundleID: self.bundleID, path: self.path)
    }

    static func installed() -> [Self] {
        let manager = FileManager.default
        let home = manager.homeDirectoryForCurrentUser
        let folders = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: "/System/Applications"),
            home.appendingPathComponent("Applications"),
        ]
        var apps: [Self] = []
        for folder in folders {
            guard let files = manager.enumerator(
                at: folder,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants])
            else { continue }
            for case let url as URL in files {
                if Task.isCancelled { return [] }
                if url.pathExtension.lowercased() == "app" { apps.append(Self(application: url)) }
            }
        }
        return apps
    }

    static func executables() -> [Self] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let bytes = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let actual = proc_listallpids(&pids, bytes)
        guard actual > 0 else { return [] }
        var values: [Self] = []
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN))
        for pid in pids.prefix(Int(actual)) where pid > 0 {
            if Task.isCancelled { return [] }
            guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0,
                  let path = String(bytes: buffer.prefix { $0 != 0 }, encoding: .utf8),
                  path.hasPrefix("/") else { continue }
            values.append(Self(name: URL(fileURLWithPath: path).lastPathComponent, path: path))
        }
        return values
    }

    @MainActor
    static func running() -> [Self] {
        NSWorkspace.shared.runningApplications.compactMap { item in
            if let url = item.bundleURL, url.pathExtension == "app" { return Self(application: url) }
            guard let url = item.executableURL else { return nil }
            return Self(name: item.localizedName ?? url.lastPathComponent, path: url.path)
        }
    }

    static func connections(_ values: [ConnectionSummary]) -> [Self] {
        values.compactMap { value in
            guard let metadata = value.metadata else { return nil }
            if let path = metadata.processPath, path.hasPrefix("/") {
                return Self(name: metadata.process ?? URL(fileURLWithPath: path).lastPathComponent, path: path)
            }
            return metadata.process.map { Self(name: $0) }
        }
    }

    static func distinct(_ values: [Self]) -> [Self] {
        var seen = Set<ProcessKey>()
        return values.filter { seen.insert($0.key).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
