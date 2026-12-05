import Foundation
import XCTest
@testable import ClashBar

/// 内核输出按行切分（源：CoreService.LineAccumulator）：分块到达、多字节字符跨块、残行冲刷与单行上限。
final class LineAccumulatorTests: XCTestCase {
    func testSplitsMultipleLinesInOneChunk() {
        let accumulator = LineAccumulator()
        XCTAssertEqual(accumulator.append(Data("a\nb\n".utf8)), ["a", "b"])
        XCTAssertNil(accumulator.flushRemaining())
    }

    func testCarriesPartialLineAcrossChunks() {
        let accumulator = LineAccumulator()
        XCTAssertEqual(accumulator.append(Data("partial".utf8)), [])
        XCTAssertEqual(accumulator.append(Data(" line\nnext".utf8)), ["partial line"])
        XCTAssertEqual(accumulator.flushRemaining(), "next")
        XCTAssertNil(accumulator.flushRemaining())
    }

    func testMultiByteCharacterSplitAcrossChunksIsPreserved() {
        let accumulator = LineAccumulator()
        let line = "订阅「节点」更新完成"
        let bytes = Array(line.utf8)
        // 第一块停在「订」的 3 字节 UTF-8 序列中间
        XCTAssertEqual(accumulator.append(Data(bytes[0..<2])), [])
        XCTAssertEqual(accumulator.append(Data(bytes[2...]) + Data([0x0A])), [line])
    }

    func testOverlongLineIsTruncatedAtLimit() throws {
        let accumulator = LineAccumulator()
        let payload = Data(repeating: 0x61, count: LineAccumulator.maxLineBytes * 3)
        XCTAssertTrue(accumulator.append(payload).isEmpty)

        let line = try XCTUnwrap(accumulator.flushRemaining())
        XCTAssertEqual(
            line, String(repeating: "a", count: LineAccumulator.maxLineBytes) + LineAccumulator.truncationMarker)
    }

    func testTruncationCountsAcrossChunksNotPerChunk() {
        let accumulator = LineAccumulator()
        let chunk = Data(repeating: 0x61, count: LineAccumulator.maxLineBytes)
        XCTAssertTrue(accumulator.append(chunk).isEmpty)
        XCTAssertTrue(accumulator.append(chunk).isEmpty)

        let lines = accumulator.append(Data([0x0A]))
        XCTAssertEqual(
            lines, [String(repeating: "a", count: LineAccumulator.maxLineBytes) + LineAccumulator.truncationMarker])
    }

    func testTruncationEndsAtCharacterBoundary() throws {
        let accumulator = LineAccumulator()
        // 前 maxLineBytes - 1 字节是 ASCII，随后的 3 字节字符放不进剩余的 1 字节
        var data = Data(repeating: 0x61, count: LineAccumulator.maxLineBytes - 1)
        data.append(contentsOf: Array("中".utf8))
        data.append(0x0A)

        let line = try XCTUnwrap(accumulator.append(data).first)
        XCTAssertFalse(line.contains("\u{FFFD}"), "截断不得切在多字节字符中间留下替换符：\(line.suffix(12))")
        XCTAssertEqual(
            line, String(repeating: "a", count: LineAccumulator.maxLineBytes - 1) + LineAccumulator.truncationMarker)
    }

    func testLineAfterTruncatedLineIsIntact() throws {
        let accumulator = LineAccumulator()
        var data = Data(repeating: 0x61, count: LineAccumulator.maxLineBytes * 2)
        data.append(0x0A)
        data.append(contentsOf: Array("next\n".utf8))

        let lines = accumulator.append(data)
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(try XCTUnwrap(lines.first).hasSuffix(LineAccumulator.truncationMarker))
        XCTAssertEqual(lines.last, "next")
    }

    func testBlankLinesAreDropped() {
        let accumulator = LineAccumulator()
        XCTAssertEqual(accumulator.append(Data("\n  \nkept\r\n".utf8)), ["kept"])
    }
}
