import Foundation

public struct EnrichRequest: Encodable {
    public let words: [String]
    public let context_text: String?
    
    public init(words: [String], context_text: String? = nil) {
        self.words = words
        self.context_text = context_text
    }
}

public struct EnrichedWord: Decodable {
    public let original_word: String
    public let lemma: String
    public let definition: String
    public let sentence: String
    public let translation: String
}

public struct EnrichResponse: Decodable {
    public let items: [EnrichedWord]
}

public enum SourceLanguageHint: String, Encodable, CaseIterable {
    case auto
    case en
    case de
}

public struct DeckBuildRequest: Encodable {
    public let text: String
    public let source_language: String
    public let max_cards: Int

    public init(text: String, sourceLanguage: SourceLanguageHint = .auto, maxCards: Int = 12) {
        self.text = text
        self.source_language = sourceLanguage.rawValue
        self.max_cards = maxCards
    }
}

public struct DeckFromURLRequest: Encodable {
    public let url: String
    public let source_language: String
    public let max_cards: Int

    public init(url: String, sourceLanguage: SourceLanguageHint = .auto, maxCards: Int = 12) {
        self.url = url
        self.source_language = sourceLanguage.rawValue
        self.max_cards = maxCards
    }
}

/// Thrown when the API returns a non-200 with an optional FastAPI `detail` message.
public struct ZenocabHTTPError: Error, LocalizedError {
    public let statusCode: Int
    public let message: String?

    public var errorDescription: String? {
        if let message, !message.isEmpty {
            return message
        }
        return "The server returned an error (\(statusCode))."
    }
}

private struct FastAPIDetailEnvelope: Decodable {
    let detail: String?
}

public struct DeckCard: Decodable, Identifiable, Hashable {
    public let id: String
    public let source_text: String
    public let target_text: String
    public let source_lang: String
    public let target_lang: String

    public init(id: String, source_text: String, target_text: String, source_lang: String, target_lang: String) {
        self.id = id
        self.source_text = source_text
        self.target_text = target_text
        self.source_lang = source_lang
        self.target_lang = target_lang
    }
}

public struct DeckBuildResponse: Decodable {
    public let cards: [DeckCard]
}

@available(macOS 12.0, iOS 15.0, *)
public class NetworkClient {
    private let session: URLSession
    private let baseURL: URL
    
    public init(baseURL: URL = URL(string: "http://192.168.1.29:8000")!, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }
    
    public func enrichWords(_ words: [String], context: String? = nil) async throws -> [EnrichedWord] {
        let url = baseURL.appendingPathComponent("/api/enrich")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload = EnrichRequest(words: words, context_text: context)
        request.httpBody = try JSONEncoder().encode(payload)
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        
        let apiResponse = try JSONDecoder().decode(EnrichResponse.self, from: data)
        return apiResponse.items
    }

    public func buildDeck(
        from text: String,
        sourceLanguage: SourceLanguageHint = .auto,
        maxCards: Int = 12
    ) async throws -> [DeckCard] {
        let url = baseURL.appendingPathComponent("/api/deck/from-text")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload = DeckBuildRequest(text: text, sourceLanguage: sourceLanguage, maxCards: maxCards)
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        let apiResponse = try JSONDecoder().decode(DeckBuildResponse.self, from: data)
        return apiResponse.cards
    }

    public func buildDeck(
        fromURL urlString: String,
        sourceLanguage: SourceLanguageHint = .auto,
        maxCards: Int = 12
    ) async throws -> [DeckCard] {
        let url = baseURL.appendingPathComponent("/api/deck/from-url")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload = DeckFromURLRequest(url: urlString, sourceLanguage: sourceLanguage, maxCards: maxCards)
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if httpResponse.statusCode != 200 {
            let detail = (try? JSONDecoder().decode(FastAPIDetailEnvelope.self, from: data))?.detail
            throw ZenocabHTTPError(statusCode: httpResponse.statusCode, message: detail)
        }

        let apiResponse = try JSONDecoder().decode(DeckBuildResponse.self, from: data)
        return apiResponse.cards
    }
}
