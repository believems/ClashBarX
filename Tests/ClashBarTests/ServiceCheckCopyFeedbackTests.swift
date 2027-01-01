import AppKit
import XCTest
@testable import ClashBar

// MARK: - ServiceCheckCopyFeedbackTests

/// 件D 服务行「复制测试网址」：复制内容、1.6 秒反馈窗口、远程目标可用性。
final class ServiceCheckCopyFeedbackTests: XCTestCase {
    private func makeEntry() -> ServiceCheckEntry {
        ServiceCheckEntry(name: "OA", url: URL(string: "https://oa.example.com/status?token=abc")!)
    }

    /// 复制后剪贴板内容必须是完整网址（含 scheme、路径与查询串）。
    @MainActor
    func testCopyWritesFullURLToPasteboard() throws {
        let entry = self.makeEntry()
        let pasteboard = try XCTUnwrap(NSPasteboard.withUniqueName())
        defer { pasteboard.releaseGlobally() }

        ServiceCheckCopyFeedback.copyURL(entry, to: pasteboard)

        XCTAssertEqual(pasteboard.string(forType: .string), "https://oa.example.com/status?token=abc")
    }

    /// 反馈窗口内显示「已复制」对勾。
    func testCopiedMarkShowsWithinFeedbackWindow() {
        let copiedAt = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(ServiceCheckCopyFeedback.isShowingCopiedMark(
            now: copiedAt.addingTimeInterval(1.5), copiedAt: copiedAt))
    }

    /// 1.6 秒后对勾消失；从未复制时不显示。
    func testCopiedMarkExpiresAfterFeedbackDuration() {
        let copiedAt = Date(timeIntervalSince1970: 1000)
        XCTAssertFalse(ServiceCheckCopyFeedback.isShowingCopiedMark(
            now: copiedAt.addingTimeInterval(ServiceCheckCopyFeedback.feedbackDuration), copiedAt: copiedAt))
        XCTAssertFalse(ServiceCheckCopyFeedback.isShowingCopiedMark(
            now: copiedAt.addingTimeInterval(3), copiedAt: copiedAt))
        XCTAssertFalse(ServiceCheckCopyFeedback.isShowingCopiedMark(now: Date(), copiedAt: nil))
    }

    /// 网址是本地存储值，与探测目标无关：远程目标下复制同样可用。
    func testCopyRemainsAvailableUnderRemoteTarget() {
        XCTAssertTrue(ServiceCheckCopyFeedback.isCopyAvailable(isRemoteTarget: true))
        XCTAssertTrue(ServiceCheckCopyFeedback.isCopyAvailable(isRemoteTarget: false))
    }
}
