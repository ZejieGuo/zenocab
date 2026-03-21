import XCTest
@testable import ZenocabCore

final class AnkiParserTests: XCTestCase {
    func testParseAnkiFile() {
        let mockFile = """
        #deck:German
        fahren\tto drive
        Bäume\ttrees
        
        """
        let parsed = AnkiParser.parse(text: mockFile)
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed[0].front, "fahren")
        XCTAssertEqual(parsed[0].back, "to drive")
        XCTAssertEqual(parsed[1].front, "Bäume")
        XCTAssertEqual(parsed[1].back, "trees")
    }
    
    func testParseCsvFallback() {
        let mockFile = """
        word1,definition1
        word2,definition2
        """
        let parsed = AnkiParser.parse(text: mockFile)
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed[0].front, "word1")
        XCTAssertEqual(parsed[0].back, "definition1")
    }
}
