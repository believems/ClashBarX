import Foundation

enum ServiceCheckConstants {
    static let probeTimeout: TimeInterval = 8
    static let refreshInterval: TimeInterval = 60
}

enum ServiceCheckStatus: Equatable, Sendable {
    case ok(latencyMs: Int)
    case failed(message: String)
    case pending
    case disabled
}

protocol ServiceCheckProbing: Sendable {
    func probe(url: URL) async -> ServiceCheckStatus
}

/// HEAD 探测引擎：URLSession ephemeral 默认遵循系统代理（不设 connectionProxyDictionary），
/// 测的是「经代理出口访问该站」的视角；任意 HTTPURLResponse（含 4xx/5xx）即视为通。
struct ServiceCheckEngine: ServiceCheckProbing {
    func probe(url: URL) async -> ServiceCheckStatus {
        let session = URLSessionFactory.makeEphemeralSession(options: .init(
            timeoutIntervalForRequest: ServiceCheckConstants.probeTimeout,
            timeoutIntervalForResource: ServiceCheckConstants.probeTimeout + 2))
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"

        let startedAt = Date()
        do {
            let (_, response) = try await session.data(for: request)
            let latencyMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            guard response is HTTPURLResponse else {
                return .failed(message: "No HTTP response")
            }
            return .ok(latencyMs: latencyMs)
        } catch is CancellationError {
            return .pending
        } catch let error as URLError {
            return .failed(message: Self.message(for: error))
        } catch {
            return .failed(message: error.localizedDescription)
        }
    }

    private static func message(for error: URLError) -> String {
        switch error.code {
        case .timedOut: "Timeout"
        case .cannotConnectToHost: "Connection refused"
        case .networkConnectionLost: "Connection lost"
        case .cannotFindHost: "Host not found"
        default: error.localizedDescription
        }
    }
}
