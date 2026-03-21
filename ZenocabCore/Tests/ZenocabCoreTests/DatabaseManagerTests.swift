import XCTest
import GRDB
@testable import ZenocabCore

final class DatabaseManagerTests: XCTestCase {
    var dbManager: DatabaseManager!
    
    override func setUpWithError() throws {
        // Use an in-memory database for testing
        let dbQueue = try DatabaseQueue()
        dbManager = try DatabaseManager(dbWriter: dbQueue)
    }
    
    func testMigrationsCreateTables() throws {
        try dbManager.dbWriter.read { db in
            XCTAssertTrue(try db.tableExists("card"))
            XCTAssertTrue(try db.tableExists("context"))
            XCTAssertTrue(try db.tableExists("reviewLog"))
            XCTAssertTrue(try db.tableExists("deckSession"))
            XCTAssertTrue(try db.tableExists("deckCard"))
        }
    }
    
    func testInsertAndFetchCard() throws {
        let card = Card(word: "fahren", definition: "to drive", stability: 5.0, difficulty: 2.0, retrievability: 0.9)
        try dbManager.saveCard(card)
        
        let fetched = try dbManager.fetchAllCards()
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.word, "fahren")
    }
    
    func testPriorityQueueFetchesLowestRetrievability() throws {
        let card1 = Card(word: "WordA", definition: "DefA", retrievability: 0.95) // High R (Don't need to review as much)
        let card2 = Card(word: "WordB", definition: "DefB", retrievability: 0.40) // Low R (Need to review NOW)
        let card3 = Card(word: "WordC", definition: "DefC", retrievability: 0.80) // Medium R
        
        try dbManager.saveCard(card1)
        try dbManager.saveCard(card2)
        try dbManager.saveCard(card3)
        
        let queue = try dbManager.fetchPriorityQueue(limit: 2)
        
        XCTAssertEqual(queue.count, 2)
        // Should fetch WordB first (R=0.40), then WordC (R=0.80)
        XCTAssertEqual(queue[0].word, "WordB")
        XCTAssertEqual(queue[1].word, "WordC")
    }

    func testCreateSessionGeneratesDefaultNames() throws {
        let session1 = try dbManager.createSession(name: nil, sourceTextHash: nil, speedMode: .medium)
        let session2 = try dbManager.createSession(name: "", sourceTextHash: nil, speedMode: .easy)
        let session3 = try dbManager.createSession(name: nil, sourceTextHash: nil, speedMode: .hard)

        XCTAssertEqual(session1.name, "Session 1")
        XCTAssertEqual(session2.name, "Session 2")
        XCTAssertEqual(session3.name, "Session 3")
    }

    func testAddCardsSkipsGlobalDuplicatesAndLoadsSessionDeck() throws {
        let session1 = try dbManager.createSession(name: "Session A", sourceTextHash: nil, speedMode: .medium)
        let session2 = try dbManager.createSession(name: "Session B", sourceTextHash: nil, speedMode: .medium)

        let card = DeckCard(id: "fahren-1", source_text: "fahren", target_text: "to drive", source_lang: "de", target_lang: "en")
        let result1 = try dbManager.addCards(to: session1.id, cards: [card], dedupe: true)
        let result2 = try dbManager.addCards(to: session2.id, cards: [card], dedupe: true)
        let loadedDeck = try dbManager.loadSessionDeck(sessionId: session1.id)

        XCTAssertEqual(result1, AddCardsResult(generated: 1, added: 1, skipped: 0))
        XCTAssertEqual(result2, AddCardsResult(generated: 1, added: 0, skipped: 1))
        XCTAssertEqual(loadedDeck.count, 1)
        XCTAssertEqual(loadedDeck.first?.source_text, "fahren")
    }

    func testListSessionsReturnsCardCountsAndSpeedModes() throws {
        let session = try dbManager.createSession(name: "Named Session", sourceTextHash: "abc", speedMode: .easy)
        let cards = [
            DeckCard(id: "1", source_text: "fahren", target_text: "to drive", source_lang: "de", target_lang: "en"),
            DeckCard(id: "2", source_text: "Baume", target_text: "trees", source_lang: "de", target_lang: "en")
        ]
        _ = try dbManager.addCards(to: session.id, cards: cards)

        let sessions = try dbManager.listSessions()

        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].name, "Named Session")
        XCTAssertEqual(sessions[0].cardCount, 2)
        XCTAssertEqual(sessions[0].speedMode, .easy)
    }

    func testUpdateSessionSpeedModePersists() throws {
        let session = try dbManager.createSession(name: "Speed Test", sourceTextHash: nil, speedMode: .medium)

        try dbManager.updateSessionSpeedMode(sessionId: session.id, mode: .hard)
        let sessions = try dbManager.listSessions()

        XCTAssertEqual(sessions.first?.speedMode, .hard)
    }
}
