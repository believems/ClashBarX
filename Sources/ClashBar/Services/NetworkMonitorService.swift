import Foundation
import Network

enum NetworkReachabilityStatus: Equatable {
    case unknown
    case online
    case offline

    init(pathStatus: NWPath.Status) {
        if pathStatus == .satisfied {
            self = .online
        } else {
            self = .offline
        }
    }
}

/// 路径监视源抽象：生产为 NWPathMonitor 包装，测试注入替身记录启停并模拟派发。
/// 仅在持有方（NetworkReachabilityMonitor）的调用线程访问，无跨线程状态。
protocol PathMonitoring: AnyObject {
    var onUpdate: (@Sendable (NetworkReachabilityStatus) -> Void)? { get set }
    func start(on queue: DispatchQueue)
    func cancel()
}

final class NWPathMonitorAdapter: PathMonitoring {
    private let monitor = NWPathMonitor()

    var onUpdate: (@Sendable (NetworkReachabilityStatus) -> Void)? {
        didSet {
            guard let handler = self.onUpdate else {
                self.monitor.pathUpdateHandler = nil
                return
            }
            self.monitor.pathUpdateHandler = { path in
                handler(NetworkReachabilityStatus(pathStatus: path.status))
            }
        }
    }

    func start(on queue: DispatchQueue) {
        self.monitor.start(queue: queue)
    }

    func cancel() {
        self.monitor.cancel()
    }
}

final class NetworkReachabilityMonitor {
    typealias StatusHandler = @Sendable (NetworkReachabilityStatus) -> Void
    typealias MonitorFactory = () -> any PathMonitoring

    private let queue: DispatchQueue
    private let makeMonitor: MonitorFactory
    private var monitor: (any PathMonitoring)?
    private var statusHandler: StatusHandler?

    init(
        queue: DispatchQueue = DispatchQueue(label: "com.clashbar.network-reachability", qos: .utility),
        monitorFactory: @escaping MonitorFactory = { NWPathMonitorAdapter() })
    {
        self.queue = queue
        self.makeMonitor = monitorFactory
    }

    deinit {
        self.stop()
    }

    func start(handler: @escaping StatusHandler) {
        self.stop()

        self.statusHandler = handler
        let monitor = self.makeMonitor()
        monitor.onUpdate = handler
        monitor.start(on: self.queue)
        self.monitor = monitor
    }

    /// 带原 handler 重建监视器（件L3，上游 Sitoi/ClashBar PR #134 适配）：
    /// 睡眠后 NWPathMonitor 可能不再派发事件，可达状态停在陈旧值；
    /// 重建后监视器立即派发一次当前路径评估，状态恢复新鲜。
    /// 不主动把可达状态置回 unknown——新监视器的初始回调毫秒级到达，
    /// 中间态只会让各消费点经历无意义的 offline→unknown→online 抖动；
    /// 相同状态的回调在 AppViewModel.handleNetworkReachabilityStatus 早退，零副作用。
    func restartIfNeeded() {
        guard let statusHandler = self.statusHandler else { return }
        self.start(handler: statusHandler)
    }

    func stop() {
        self.monitor?.cancel()
        self.monitor = nil
        self.statusHandler = nil
    }
}

/// v1.4.0 件C（上游 bcb7fe25 移植）：绕过系统代理的直连探测，
/// 恢复流程先确认真互联网可达再动内核，坏订阅不再引发无限重启。
enum NetworkRecoveryProbe {
    static let endpoints = [
        "https://www.gstatic.com/generate_204",
        "https://captive.apple.com/hotspot-detect.html",
    ]

    static func canReachInternet(using injectedSession: URLSession? = nil) async -> Bool {
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: 3,
            timeoutIntervalForResource: 5))
        // The local proxy may still be configured while its core is stopped.
        configuration.connectionProxyDictionary = [:]
        let session = injectedSession ?? URLSession(configuration: configuration)
        defer { if injectedSession == nil { session.invalidateAndCancel() } }

        for endpoint in self.endpoints {
            guard !Task.isCancelled, let url = URL(string: endpoint) else { return false }
            guard let (data, response) = try? await session.data(from: url),
                  let http = response as? HTTPURLResponse,
                  http.url == url
            else { continue }
            if self.isSuccessful(status: http.statusCode, data: data) { return true }
        }
        return false
    }

    static func isSuccessful(status: Int, data: Data) -> Bool {
        if status == 204 { return true }
        guard status == 200, let html = String(data: data, encoding: .utf8) else { return false }
        return html.localizedCaseInsensitiveContains("<body>Success</body>")
    }
}
