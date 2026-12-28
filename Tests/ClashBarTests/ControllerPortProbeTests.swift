import Darwin
import XCTest
@testable import ClashBar

final class ControllerPortProbeTests: XCTestCase {
    func testOnlyConnectionRefusedMeansAvailable() {
        XCTAssertEqual(ControllerPortProbe.result(socketError: 0), .occupied)
        XCTAssertEqual(ControllerPortProbe.result(socketError: ECONNREFUSED), .available)
        for code in [ETIMEDOUT, EINTR, EHOSTUNREACH, ENETUNREACH, EACCES, EBADF] {
            XCTAssertEqual(ControllerPortProbe.result(socketError: code), .failed(code))
        }
    }

    func testLiveListenerIsOccupiedAndBecomesAvailableAfterClosing() throws {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        XCTAssertGreaterThanOrEqual(fd, 0)
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0, listen(fd, 1) == 0 else {
            close(fd)
            throw POSIXError(.EIO)
        }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        guard named == 0 else { close(fd); throw POSIXError(.EIO) }
        let controller = "127.0.0.1:\(UInt16(bigEndian: address.sin_port))"
        let occupied = ControllerPortProbe.probe(controller)
        close(fd)
        XCTAssertEqual(occupied, .occupied)
        XCTAssertEqual(ControllerPortProbe.probe(controller), .available)
    }

    func testProbeFailurePreventsLaunchingCore() async throws {
        let core: any MihomoControlling = MihomoProcessManager(
            controllerPortProbe: { _ in .failed(ETIMEDOUT) })
        do {
            _ = try await core.start(configPath: "/unused.yaml", controller: "127.0.0.1:9090")
            XCTFail("探测超时必须阻止启动，不能按端口空闲放行")
        } catch let error as LocalControllerError {
            XCTAssertEqual(error, .probeFailed(ETIMEDOUT))
        }
        XCTAssertFalse(core.isRunning)
    }

    func testAvailabilityWaitReportsProbeFailure() async throws {
        let core: any MihomoControlling = MihomoProcessManager(
            controllerPortProbe: { _ in .failed(EACCES) })
        do {
            _ = try await core.waitForControllerPortAvailability("127.0.0.1:9090", timeout: 1)
            XCTFail("探测失败不能成为端口已释放")
        } catch let error as LocalControllerError {
            XCTAssertEqual(error, .probeFailed(EACCES))
        }
    }

    func testAvailabilityWaitCanBeCancelled() async throws {
        let core: any MihomoControlling = MihomoProcessManager(controllerPortProbe: { _ in .occupied })
        let task = Task {
            try await core.waitForControllerPortAvailability("127.0.0.1:9090", timeout: 32)
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("取消后不能继续等待或重新启动内核")
        } catch is CancellationError {}
    }
}
