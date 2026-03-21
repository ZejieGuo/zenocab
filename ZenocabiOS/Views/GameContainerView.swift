import SwiftUI
import SpriteKit

// The SwiftUI Wrapper establishing communication between the UI and SpriteKit
public struct GameContainerView: View {
    
    @State private var wordsToLearn: [(String, String)] = [
        ("fahren", "to drive"),
        ("Bäume", "trees"),
        ("wunderbar", "wonderful")
    ]
    
    private var scene: MatchGameScene {
        let scene = MatchGameScene(size: CGSize(width: UIScreen.main.bounds.width, height: UIScreen.main.bounds.height))
        scene.scaleMode = .resizeFill
        scene.activeWords = wordsToLearn
        scene.onMatch = { word, latencyMs, wrongAttempts in
            didMatchWord(word, latencyMs: latencyMs, wrongAttempts: wrongAttempts)
        }
        return scene
    }
    
    public init() {}
    
    public var body: some View {
        ZStack {
            SpriteView(scene: scene)
                .ignoresSafeArea()
            
            VStack {
                Text("Chill Match")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                    .background(Color.black.opacity(0.5))
                    .cornerRadius(10)
                    .padding(.top, 40)
                Spacer()
            }
        }
    }
    
    // internal callback from SpriteKit
    private func didMatchWord(_ word: String, latencyMs: Double, wrongAttempts: Int) {
        // Map to FSRS Scale implicitly without asking the user
        let grade: Int
        
        if latencyMs < 2000 {
            grade = 4 // Easy (Matched instantly)
        } else if latencyMs < 5000 {
            grade = 3 // Good (Thought about it for a second)
        } else {
            grade = 2 // Hard (Took a while to drag)
        }
        
        print("Logged: \(word) | Latency: \(latencyMs)ms | Implied FSRS Grade: \(grade)")
        
        // TODO: Update SQLite via ZenocabCore GRDB DatabaseManager
    }
}

#Preview {
    GameContainerView()
}
