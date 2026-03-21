import XCTest
import GRDB
@testable import ZenocabCore

final class CardTests: XCTestCase {
    func testCardInitialization() {
        let card = Card(word: "fahren", definition: "to drive", stability: 0.0, difficulty: 0.0, retrievability: 1.0)
        XCTAssertEqual(card.word, "fahren")
        XCTAssertEqual(card.definition, "to drive")
        XCTAssertEqual(card.retrievability, 1.0)
        XCTAssertNotNil(card.id)
    }
    
    func testContextInitialization() {
        let cardId = UUID()
        let context = Context(cardId: cardId, sentence: "Wir fahren durch den Wald.")
        XCTAssertEqual(context.cardId, cardId)
        XCTAssertEqual(context.sentence, "Wir fahren durch den Wald.")
    }
    
    func testReviewLogInitialization() {
        let cardId = UUID()
        let log = ReviewLog(cardId: cardId, latencyMs: 1250.5, grade: 3)
        XCTAssertEqual(log.latencyMs, 1250.5)
        XCTAssertEqual(log.grade, 3)
        XCTAssertNotNil(log.timestamp)
    }
}
