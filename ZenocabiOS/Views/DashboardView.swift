import SwiftUI
import UniformTypeIdentifiers
import ZenocabCore

public struct DashboardView: View {
    @State private var showFileImporter = false
    @State private var isPlaying = false
    @State private var inputText = ""
    @State private var sourceLanguage: SourceLanguageHint = .auto
    @State private var generatedDeck: [DeckCard] = []
    @State private var isGenerating = false
    @State private var generationError: String?
    private let networkClient = NetworkClient()
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Zenocab")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundColor(.orange)

                    Text("Paste English or German text and build a matching deck in one tap.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Source Language")
                            .font(.subheadline.weight(.semibold))

                        Picker("Source Language", selection: $sourceLanguage) {
                            Text("Auto").tag(SourceLanguageHint.auto)
                            Text("English").tag(SourceLanguageHint.en)
                            Text("German").tag(SourceLanguageHint.de)
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Paste Text")
                            .font(.subheadline.weight(.semibold))

                        TextEditor(text: $inputText)
                            .frame(minHeight: 180)
                            .padding(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.orange.opacity(0.5), lineWidth: 1)
                            )
                            .background(Color.orange.opacity(0.03))
                            .cornerRadius(12)
                    }

                    VStack(spacing: 12) {
                        Button(action: generateDeck) {
                            HStack {
                                if isGenerating {
                                    ProgressView()
                                        .progressViewStyle(.circular)
                                }
                                Text(isGenerating ? "Generating Deck..." : "Generate Deck")
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(isGenerateDisabled ? Color.gray : Color.orange)
                            .cornerRadius(16)
                        }
                        .disabled(isGenerateDisabled)

                        Button(action: {
                            isPlaying = true
                        }) {
                            Text("Start Chill Session")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(generatedDeck.isEmpty ? Color.gray : Color.orange)
                                .cornerRadius(16)
                        }
                        .disabled(generatedDeck.isEmpty)

                        Button(action: {
                            showFileImporter = true
                        }) {
                            Label("Import Text File (.txt)", systemImage: "square.and.arrow.down")
                                .font(.subheadline)
                                .foregroundColor(.orange)
                                .padding()
                                .frame(maxWidth: .infinity)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.orange, lineWidth: 1)
                                )
                        }
                    }

                    if !generatedDeck.isEmpty {
                        Text("Deck ready: \(generatedDeck.count) cards")
                            .font(.subheadline)
                            .foregroundColor(.green)
                    }

                    if let generationError {
                        Text(generationError)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
            }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $isPlaying) {
                GameContainerView(deck: generatedDeck)
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, .commaSeparatedText],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let fileUrl = urls.first else { return }
                    if fileUrl.startAccessingSecurityScopedResource() {
                        if let content = try? String(contentsOf: fileUrl, encoding: .utf8) {
                            inputText = content
                            generationError = nil
                        }
                        fileUrl.stopAccessingSecurityScopedResource()
                    }
                case .failure(let error):
                    generationError = "Import failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private var isGenerateDisabled: Bool {
        isGenerating || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func generateDeck() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isGenerating = true
        generationError = nil
        generatedDeck = []

        Task {
            do {
                let cards = try await networkClient.buildDeck(
                    from: trimmed,
                    sourceLanguage: sourceLanguage,
                    maxCards: 12
                )
                await MainActor.run {
                    generatedDeck = cards
                    if cards.isEmpty {
                        generationError = "No vocabulary pairs were generated. Try longer text."
                    }
                    isGenerating = false
                }
            } catch {
                await MainActor.run {
                    generationError = "Deck generation failed. Make sure backend is running on http://localhost:8000."
                    isGenerating = false
                }
            }
        }
    }
}

#Preview {
    DashboardView()
}
