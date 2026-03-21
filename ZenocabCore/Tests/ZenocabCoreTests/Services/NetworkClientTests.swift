import XCTest
@testable import ZenocabCore

@available(macOS 12.0, iOS 15.0, *)
class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    
    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            fatalError("Handler is unavailable.")
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}

@available(macOS 12.0, iOS 15.0, *)
final class NetworkClientTests: XCTestCase {
    func testEnrichWordsDecodesProperly() async throws {
        let mockJSON = """
        {
          "items": [
            {
              "original_word": "fuhren",
              "lemma": "fahren",
              "definition": "to drive",
              "sentence": "Wir fahren.",
              "translation": "We drive."
            }
          ]
        }
        """
        let mockData = mockJSON.data(using: .utf8)!
        
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, mockData)
        }
        
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)
        
        let client = NetworkClient(session: session)
        let words = try await client.enrichWords(["fuhren"])
        
        XCTAssertEqual(words.count, 1)
        XCTAssertEqual(words[0].lemma, "fahren")
        XCTAssertEqual(words[0].definition, "to drive")
    }

    func testBuildDeckDecodesProperly() async throws {
        let mockJSON = """
        {
          "cards": [
            {
              "id": "abc123",
              "source_text": "fahren",
              "target_text": "to drive",
              "source_lang": "de",
              "target_lang": "en"
            }
          ]
        }
        """
        let mockData = mockJSON.data(using: .utf8)!

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.path, "/api/deck/from-text")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, mockData)
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)

        let client = NetworkClient(session: session)
        let cards = try await client.buildDeck(from: "Wir fahren.")

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].id, "abc123")
        XCTAssertEqual(cards[0].source_text, "fahren")
        XCTAssertEqual(cards[0].target_text, "to drive")
    }
}
