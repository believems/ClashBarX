import Darwin
import Foundation

enum ControllerPortProbeResult: Equatable, Sendable {
    case available
    case occupied
    case failed(Int32)
}

enum ControllerPortProbe {
    static func probe(_ controller: String) -> ControllerPortProbeResult {
        guard let parts = URLComponents(string: "http://\(controller)"),
              let host = parts.host?.trimmingCharacters(in: CharacterSet(charactersIn: "[]")),
              let port = parts.port, (1...65535).contains(port) else { return .failed(EINVAL) }
        let address: String = switch host.lowercased() {
        case "localhost", "0.0.0.0": "127.0.0.1"
        case "::", "0:0:0:0:0:0:0:0": "::1"
        default: host
        }
        var hints = addrinfo()
        hints.ai_flags = AI_NUMERICHOST | AI_NUMERICSERV
        hints.ai_socktype = SOCK_STREAM
        var addresses: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(address, String(port), &hints, &addresses) == 0, let addresses else {
            return .failed(EINVAL)
        }
        defer { freeaddrinfo(addresses) }
        let info = addresses.pointee
        let fd = socket(info.ai_family, SOCK_STREAM, 0)
        guard fd >= 0 else { return .failed(errno) }
        defer { close(fd) }
        let flags = fcntl(fd, F_GETFL, 0)
        guard flags >= 0, fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0 else { return .failed(errno) }
        if Darwin.connect(fd, info.ai_addr, info.ai_addrlen) == 0 { return .occupied }
        let connectError = errno
        guard connectError == EINPROGRESS else { return self.result(socketError: connectError) }
        var descriptor = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let polled = poll(&descriptor, 1, 200)
        guard polled >= 0 else { return .failed(errno) }
        guard polled > 0 else { return .failed(ETIMEDOUT) }
        guard descriptor.revents & Int16(POLLNVAL) == 0 else { return .failed(EBADF) }
        var socketError: Int32 = 0
        var length = socklen_t(MemoryLayout.size(ofValue: socketError))
        guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &socketError, &length) == 0 else { return .failed(errno) }
        return self.result(socketError: socketError)
    }

    static func result(socketError: Int32) -> ControllerPortProbeResult {
        switch socketError {
        case 0: .occupied
        case ECONNREFUSED: .available
        default: .failed(socketError)
        }
    }
}
