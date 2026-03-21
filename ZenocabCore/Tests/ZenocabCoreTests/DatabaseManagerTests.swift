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
}
