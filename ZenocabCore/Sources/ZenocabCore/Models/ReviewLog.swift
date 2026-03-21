import Foundation
import GRDB

public struct ReviewLog: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable {
    public var id: UUID
    public var cardId: UUID
    public var latencyMs: Double
    public var grade: Int // 1-4
    public var timestamp: Date
    
    public init(id: UUID = UUID(), cardId: UUID, latencyMs: Double, grade: Int, timestamp: Date = Date()) {
        self.id = id
        self.cardId = cardId
        self.latencyMs = latencyMs
        self.grade = grade
        self.timestamp = timestamp
    }
}
