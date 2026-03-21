import SwiftUI
import SpriteKit
import ZenocabCore

public struct GameContainerView: View {
    private let sessionId: String
    private let speedMode: SessionSpeedMode
    private let sessionName: String
    private let dbManager: DatabaseManager

    @State private var scene = MatchGameScene(size: .zero)
    @State private var deck: [DeckCard] = []
    @State private var loadError: String?

    public init(
        sessionId: String,
        speedMode: SessionSpeedMode,
        sessionName: String,
        dbManager: DatabaseManager
    ) {
        self.sessionId = sessionId
        self.speedMode = speedMode
        self.sessionName = sessionName
        self.dbManager = dbManager
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                SpriteView(scene: scene)
                    .ignoresSafeArea()

                VStack(spacing: 10) {
                    Text(sessionName)
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())

                    Text("\(speedMode.title) mode")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(Color.white.opacity(0.85))

                    Spacer()

                    if let loadError {
                        Text(loadError)
                            .font(.footnote)
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.black.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(.top, 36)
                .padding(.bottom, 30)
            }
            .background(Color.black)
            .onAppear {
                loadDeck()
                configureScene(for: proxy.size)
            }
            .onChange(of: proxy.size) { _, newSize in
                configureScene(for: newSize)
            }
        }
    }

    private func loadDeck() {
        do {
            deck = try dbManager.loadSessionDeck(sessionId: sessionId)
            loadError = deck.isEmpty ? "This session has no cards yet." : nil
        } catch {
            loadError = "Loading session failed: \(error.localizedDescription)"
        }
    }

    private func didMatchWord(_ cardId: String, latencyMs: Double, wrongAttempts: Int) {
        let grade: Int

        if wrongAttempts > 0 {
            grade = 2
        } else if latencyMs < 2000 {
            grade = 4
        } else if latencyMs < 5000 {
            grade = 3
        } else {
            grade = 2
        }

        print("Logged: \(cardId) | Latency: \(latencyMs)ms | Wrong Attempts: \(wrongAttempts) | Implied FSRS Grade: \(grade)")
    }

    private func configureScene(for size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        scene.size = size
        scene.scaleMode = .resizeFill
        scene.configure(with: deck, speedMode: speedMode)
        scene.onMatch = { cardId, latencyMs, wrongAttempts in
            didMatchWord(cardId, latencyMs: latencyMs, wrongAttempts: wrongAttempts)
        }
    }
}
