import XCTest
// Standalone logic tests (no app host needed).

final class LRCParserTests: XCTestCase {
    func testParsesSyncedLyrics() {
        let lrc = """
        [00:01.00]Hello world
        [00:03.50]Second line
        """
        let result = LRCParser.parse(lrc, duration: 10, sourceLabel: "Test")
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.timeline.lines.count, 2)
        XCTAssertEqual(result?.timeline.lines.first?.text, "Hello world")
        XCTAssertTrue(result?.timeline.isSynced == true)
    }

    func testPlainTextFallbackProducesTimeline() {
        let plain = "Line one\nLine two\nLine three"
        let timeline = LyricsTimelineBuilder.fromPlainText(plain, duration: 30, sourceLabel: "Plain")
        XCTAssertEqual(timeline.lines.count, 3)
        XCTAssertFalse(timeline.isSynced)
        XCTAssertTrue(timeline.lines.first?.start ?? -1 >= 0)
    }

    func testWordProgressIsClamped() {
        let line = LyricLine(id: 0, start: 0, end: 4, singEnd: 3, text: "hi there", words: [], hasWordTimings: false)
        XCTAssertEqual(line.wordProgress(at: -1), 0)
        XCTAssertEqual(line.wordProgress(at: 10), 1)
    }
}
