import Foundation
import GRDB

public enum SessionSpeedMode: String, Codable, CaseIterable, Identifiable {
    case easy
    case medium
    case hard

    public var id: String { rawValue }

    public var spawnInterval: TimeInterval {
        switch self {
        case .easy:
            return 2.0
        case .medium:
            return 1.2
        case .hard:
            return 0.7
        }
    }

    public var bubbleLifetime: TimeInterval {
        switch self {
        case .easy:
            return 12.0
        case .medium:
            return 8.0
        case .hard:
            return 5.0
        }
    }

    public var title: String {
        rawValue.capitalized
    }
}

public struct DeckSession: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable {
    public static let databaseTableName = "deckSession"

    public var id: String
    public var name: String
    public var sourceTextHash: String?
    public var speedMode: SessionSpeedMode
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        sourceTextHash: String? = nil,
        speedMode: SessionSpeedMode = .medium,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.sourceTextHash = sourceTextHash
        self.speedMode = speedMode
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct StoredDeckCard: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable {
    public static let databaseTableName = "deckCard"

    public var id: String
    public var sessionId: String
    public var cardId: String
    public var sourceText: String
    public var targetText: String
    public var sourceLang: String
    public var targetLang: String
    public var sourceNorm: String
    public var targetNorm: String
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        sessionId: String,
        cardId: String,
        sourceText: String,
        targetText: String,
        sourceLang: String,
        targetLang: String,
        sourceNorm: String,
        targetNorm: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.sessionId = sessionId
        self.cardId = cardId
        self.sourceText = sourceText
        self.targetText = targetText
        self.sourceLang = sourceLang
        self.targetLang = targetLang
        self.sourceNorm = sourceNorm
        self.targetNorm = targetNorm
        self.createdAt = createdAt
    }
}

public struct DeckSessionSummary: FetchableRecord, Decodable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var sourceTextHash: String?
    public var speedMode: SessionSpeedMode
    public var createdAt: Date
    public var updatedAt: Date
    public var cardCount: Int

    public init(
        id: String,
        name: String,
        sourceTextHash: String?,
        speedMode: SessionSpeedMode,
        createdAt: Date,
        updatedAt: Date,
        cardCount: Int
    ) {
        self.id = id
        self.name = name
        self.sourceTextHash = sourceTextHash
        self.speedMode = speedMode
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.cardCount = cardCount
    }
}

public struct AddCardsResult: Equatable {
    public let generated: Int
    public let added: Int
    public let skipped: Int

    public init(generated: Int, added: Int, skipped: Int) {
        self.generated = generated
        self.added = added
        self.skipped = skipped
    }
}
