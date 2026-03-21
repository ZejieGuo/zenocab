import Foundation

public struct AnkiParser {
    public static func parse(text: String) -> [(front: String, back: String)] {
        var results: [(front: String, back: String)] = []
        let lines = text.components(separatedBy: .newlines)
        
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            
            // Check for tab separator primarily, fallback to comma if no tabs exist
            var components = trimmed.components(separatedBy: "\t")
            if components.count < 2 {
                components = trimmed.components(separatedBy: ",")
            }
            
            if components.count >= 2 {
                let front = components[0].trimmingCharacters(in: .whitespaces)
                let back = components[1].trimmingCharacters(in: .whitespaces)
                results.append((front: front, back: back))
            }
        }
        return results
    }
}
