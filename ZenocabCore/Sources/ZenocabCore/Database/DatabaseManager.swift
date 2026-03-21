import Foundation
import GRDB

public final class DatabaseManager {
    public let dbWriter: any DatabaseWriter
    
    public init(dbWriter: any DatabaseWriter) throws {
        self.dbWriter = dbWriter
        try migrator.migrate(dbWriter)
    }
    
    public convenience init(databaseURL: URL) throws {
        let dbPool = try DatabasePool(path: databaseURL.path)
        try self.init(dbWriter: dbPool)
    }
    
    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        
        migrator.registerMigration("v1") { db in
            try db.create(table: "card") { t in
                t.column("id", .text).primaryKey()
                t.column("word", .text).notNull()
                t.column("definition", .text).notNull()
                t.column("stability", .double).notNull()
                t.column("difficulty", .double).notNull()
                t.column("retrievability", .double).notNull()
            }
            
            try db.create(table: "context") { t in
                t.column("id", .text).primaryKey()
                t.column("cardId", .text).notNull().references("card", onDelete: .cascade)
                t.column("sentence", .text).notNull()
            }
            
            try db.create(table: "reviewLog") { t in
                t.column("id", .text).primaryKey()
                t.column("cardId", .text).notNull().references("card", onDelete: .cascade)
                t.column("latencyMs", .double).notNull()
                t.column("grade", .integer).notNull()
                t.column("timestamp", .datetime).notNull()
            }
        }
        
        return migrator
    }
    
    // MARK: - Operations
    
    public func saveCard(_ card: Card) throws {
        _ = try dbWriter.write { db in
            try card.saved(db)
        }
    }
    
    public func fetchAllCards() throws -> [Card] {
        try dbWriter.read { db in
            try Card.fetchAll(db)
        }
    }
    
    /// Fetches the lowest R values (Retrievability) to prioritize cards that are about to be forgotten
    public func fetchPriorityQueue(limit: Int = 10) throws -> [Card] {
        try dbWriter.read { db in
            try Card
                .order(Column("retrievability").asc)
                .limit(limit)
                .fetchAll(db)
        }
    }
}
