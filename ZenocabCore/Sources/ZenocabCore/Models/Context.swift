import Foundation
import GRDB

public struct Context: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable {
    public var id: UUID
    public var cardId: UUID
    public var sentence: String
    
    public init(id: UUID = UUID(), cardId: UUID, sentence: String) {
        self.id = id
        self.cardId = cardId
        self.sentence = sentence
    }
}
