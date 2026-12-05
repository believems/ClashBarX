import Darwin
import Foundation

/// 监视配置目录与选中的配置文件。编辑器原地写入只触发文件事件；原子保存（写临时文件再 rename）
/// 会把目标路径换到新 inode，所以每次事件后都按路径重新挂源，否则文件源会一直盯着已被换走的旧文件。
/// 状态只在 queue 上读写（构造时与 deinit 除外，那时没有并发访问）。
final class ConfigDirectoryMonitor: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.clashbar.config-monitor", qos: .utility)
    private let directoryURL: URL
    private let onChange: @Sendable () -> Void
    private var selectedFileURL: URL?
    private var sources: [DispatchSourceFileSystemObject] = []

    init?(directoryURL: URL, selectedFileURL: URL?, onChange: @escaping @Sendable () -> Void) {
        self.directoryURL = directoryURL
        self.onChange = onChange
        self.selectedFileURL = selectedFileURL
        guard self.rearm() else { return nil }
    }

    func updateSelectedFile(_ fileURL: URL?) {
        self.queue.async {
            self.selectedFileURL = fileURL
            self.rearm()
        }
    }

    func cancel() {
        self.queue.async {
            self.sources.forEach { $0.cancel() }
            self.sources.removeAll()
        }
    }

    deinit {
        self.sources.forEach { $0.cancel() }
    }

    /// 目录源挂不上（目录已不存在）时返回 false，此时不留任何源。
    @discardableResult
    private func rearm() -> Bool {
        self.sources.forEach { $0.cancel() }
        self.sources.removeAll()
        guard let directorySource = self.makeSource(for: self.directoryURL) else { return false }
        self.sources.append(directorySource)
        if let selectedFileURL, let fileSource = self.makeSource(for: selectedFileURL) {
            self.sources.append(fileSource)
        }
        return true
    }

    private func makeSource(for url: URL) -> DispatchSourceFileSystemObject? {
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .delete, .extend, .attrib, .link, .rename, .revoke],
            queue: self.queue)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.rearm()
            self.onChange()
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        return source
    }
}
