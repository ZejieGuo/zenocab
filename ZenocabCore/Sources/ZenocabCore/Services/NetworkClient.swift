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

@available(macOS 12.0, iOS 15.0, *)
public class NetworkClient {
    private let session: URLSession
    private let baseURL: URL
    
    public init(baseURL: URL = URL(string: "http://localhost:8000")!, session: URLSession = .shared) {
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
}
