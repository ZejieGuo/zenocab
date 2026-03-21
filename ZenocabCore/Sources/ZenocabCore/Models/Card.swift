import Foundation
import GRDB

public struct Card: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable {
    public var id: UUID
    public var word: String
    public var definition: String
    public var stability: Double
    public var difficulty: Double
    public var retrievability: Double

    public init(id: UUID = UUID(), word: String, definition: String, stability: Double = 0.0, difficulty: Double = 0.0, retrievability: Double = 1.0) {
        self.id = id
        self.word = word
        self.definition = definition
        self.stability = stability
        self.difficulty = difficulty
        self.retrievability = retrievability
    }
}
