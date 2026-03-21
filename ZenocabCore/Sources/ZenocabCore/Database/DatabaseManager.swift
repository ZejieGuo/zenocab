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

        migrator.registerMigration("v2") { db in
            try db.create(table: "deckSession") { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("sourceTextHash", .text)
                t.column("speedMode", .text).notNull().defaults(to: SessionSpeedMode.medium.rawValue)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "deckCard") { t in
                t.column("id", .text).primaryKey()
                t.column("sessionId", .text).notNull().references("deckSession", onDelete: .cascade)
                t.column("cardId", .text).notNull()
                t.column("sourceText", .text).notNull()
                t.column("targetText", .text).notNull()
                t.column("sourceLang", .text).notNull()
                t.column("targetLang", .text).notNull()
                t.column("sourceNorm", .text).notNull()
                t.column("targetNorm", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(index: "deckCard_sourceTarget_unique", on: "deckCard", columns: ["sourceNorm", "targetNorm", "sourceLang", "targetLang"], unique: true)
            try db.create(index: "deckCard_sessionId_idx", on: "deckCard", columns: ["sessionId"])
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

    public func listSessions() throws -> [DeckSessionSummary] {
        try dbWriter.read { db in
            try DeckSessionSummary.fetchAll(
                db,
                sql: """
                SELECT
                  s.id,
                  s.name,
                  s.sourceTextHash,
                  s.speedMode,
                  s.createdAt,
                  s.updatedAt,
                  COUNT(c.id) AS cardCount
                FROM deckSession s
                LEFT JOIN deckCard c ON c.sessionId = s.id
                GROUP BY s.id, s.name, s.sourceTextHash, s.speedMode, s.createdAt, s.updatedAt
                ORDER BY s.updatedAt DESC
                """
            )
        }
    }

    public func createSession(
        name: String?,
        sourceTextHash: String?,
        speedMode: SessionSpeedMode
    ) throws -> DeckSession {
        try dbWriter.write { db in
            let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = (trimmedName?.isEmpty == false) ? trimmedName! : try nextDefaultSessionName(db: db)
            let session = DeckSession(
                name: finalName,
                sourceTextHash: sourceTextHash,
                speedMode: speedMode,
                createdAt: Date(),
                updatedAt: Date()
            )
            try session.insert(db)
            return session
        }
    }

    public func addCards(
        to sessionId: String,
        cards: [DeckCard],
        dedupe: Bool = true
    ) throws -> AddCardsResult {
        try dbWriter.write { db in
            var added = 0
            var skipped = 0

            for card in cards {
                let sourceNorm = normalize(card.source_text)
                let targetNorm = normalize(card.target_text)

                if dedupe {
                    let duplicateCount = try Int.fetchOne(
                        db,
                        sql: """
                        SELECT COUNT(*)
                        FROM deckCard
                        WHERE sourceNorm = ? AND targetNorm = ? AND sourceLang = ? AND targetLang = ?
                        """,
                        arguments: [sourceNorm, targetNorm, card.source_lang, card.target_lang]
                    ) ?? 0

                    if duplicateCount > 0 {
                        skipped += 1
                        continue
                    }
                }

                let stored = StoredDeckCard(
                    sessionId: sessionId,
                    cardId: card.id,
                    sourceText: card.source_text,
                    targetText: card.target_text,
                    sourceLang: card.source_lang,
                    targetLang: card.target_lang,
                    sourceNorm: sourceNorm,
                    targetNorm: targetNorm,
                    createdAt: Date()
                )
                try stored.insert(db)
                added += 1
            }

            try db.execute(
                sql: """
                UPDATE deckSession
                SET updatedAt = ?, speedMode = COALESCE(speedMode, ?)
                WHERE id = ?
                """,
                arguments: [Date(), SessionSpeedMode.medium.rawValue, sessionId]
            )

            return AddCardsResult(generated: cards.count, added: added, skipped: skipped)
        }
    }

    public func loadSessionDeck(sessionId: String) throws -> [DeckCard] {
        try dbWriter.read { db in
            let storedCards = try StoredDeckCard.fetchAll(
                db,
                sql: """
                SELECT *
                FROM deckCard
                WHERE sessionId = ?
                ORDER BY createdAt ASC
                """,
                arguments: [sessionId]
            )

            return storedCards.map {
                DeckCard(
                    id: $0.cardId,
                    source_text: $0.sourceText,
                    target_text: $0.targetText,
                    source_lang: $0.sourceLang,
                    target_lang: $0.targetLang
                )
            }
        }
    }

    public func updateSessionSpeedMode(sessionId: String, mode: SessionSpeedMode) throws {
        try dbWriter.write { db in
            try db.execute(
                sql: """
                UPDATE deckSession
                SET speedMode = ?, updatedAt = ?
                WHERE id = ?
                """,
                arguments: [mode.rawValue, Date(), sessionId]
            )
        }
    }

    private func nextDefaultSessionName(db: Database) throws -> String {
        let count = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM deckSession") ?? 0
        return "Session \(count + 1)"
    }

    private func normalize(_ text: String) -> String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
    }
}
