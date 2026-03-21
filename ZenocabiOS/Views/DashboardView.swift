import SwiftUI
import UniformTypeIdentifiers
import CryptoKit
import ZenocabCore

private enum SessionSaveChoice: String, CaseIterable, Identifiable {
    case createNew
    case addToExisting

    var id: String { rawValue }

    var title: String {
        switch self {
        case .createNew:
            return "Create New"
        case .addToExisting:
            return "Add Existing"
        }
    }
}

private struct SessionLaunchTarget: Identifiable, Hashable {
    let id = UUID()
    let sessionId: String
    let sessionName: String
    let speedMode: SessionSpeedMode
}

public struct DashboardView: View {
    @State private var showFileImporter = false
    @State private var inputText = ""
    @State private var sourceLanguage: SourceLanguageHint = .auto
    @State private var generatedDeck: [DeckCard] = []
    @State private var sessionSummaries: [DeckSessionSummary] = []
    @State private var saveChoice: SessionSaveChoice = .createNew
    @State private var newSessionName = ""
    @State private var selectedExistingSessionId: String?
    @State private var selectedSpeedMode: SessionSpeedMode = .easy
    @State private var isGenerating = false
    @State private var generationError: String?
    @State private var saveSummary: String?
    @State private var launchTarget: SessionLaunchTarget?

    private let networkClient = NetworkClient()
    private let dbManager: DatabaseManager?

    public init(dbManager: DatabaseManager? = nil) {
        self.dbManager = dbManager ?? DashboardView.makeDatabaseManager()
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    textInputSection
                    generationSection

                    if !generatedDeck.isEmpty {
                        sessionSaveSection
                    }

                    previousSessionsSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
            }
            .background(
                LinearGradient(
                    colors: [Color(red: 0.96, green: 0.95, blue: 0.9), Color(red: 0.99, green: 0.98, blue: 0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .navigationBarHidden(true)
            .navigationDestination(item: $launchTarget) { target in
                if let dbManager {
                    GameContainerView(
                        sessionId: target.sessionId,
                        speedMode: target.speedMode,
                        sessionName: target.sessionName,
                        dbManager: dbManager
                    )
                } else {
                    Text("Database unavailable.")
                }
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
            .onAppear {
                loadSessions()
            }
            .onChange(of: saveChoice) { _, newValue in
                guard newValue == .addToExisting, selectedExistingSessionId == nil else { return }
                selectedExistingSessionId = sessionSummaries.first?.id
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Text("Zenocab")
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.88, green: 0.42, blue: 0.13))

            Text("Build a session from pasted text, keep your past decks, and tune the pace before you play.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var textInputSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Generate From Text")
                .font(.title3.weight(.semibold))

            Picker("Source Language", selection: $sourceLanguage) {
                Text("Auto").tag(SourceLanguageHint.auto)
                Text("English").tag(SourceLanguageHint.en)
                Text("German").tag(SourceLanguageHint.de)
            }
            .pickerStyle(.segmented)

            TextEditor(text: $inputText)
                .frame(minHeight: 180)
                .padding(10)
                .background(Color.white.opacity(0.85))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 18))

            HStack(spacing: 12) {
                Button(action: generateDeck) {
                    HStack {
                        if isGenerating {
                            ProgressView()
                                .progressViewStyle(.circular)
                        }
                        Text(isGenerating ? "Generating..." : "Generate Deck")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ZenocabPrimaryButtonStyle())
                .disabled(isGenerateDisabled)

                Button(action: { showFileImporter = true }) {
                    Label("Import", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ZenocabSecondaryButtonStyle())
            }

            if let generationError {
                Text(generationError)
                    .font(.footnote)
                    .foregroundColor(.red)
            }
        }
    }

    private var generationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !generatedDeck.isEmpty {
                Text("Generated \(generatedDeck.count) cards from the latest text.")
                    .font(.subheadline)
                    .foregroundColor(.green)
            }

            if let saveSummary {
                Text(saveSummary)
                    .font(.subheadline)
                    .foregroundColor(Color(red: 0.43, green: 0.31, blue: 0.11))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sessionSaveSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Save This Deck")
                .font(.title3.weight(.semibold))

            Picker("Save Choice", selection: $saveChoice) {
                ForEach(SessionSaveChoice.allCases) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)

            if saveChoice == .createNew {
                TextField("Session name (optional)", text: $newSessionName)
                    .textFieldStyle(.roundedBorder)
            } else {
                Text("Append this generated deck into one of your saved sessions.")
                    .font(.footnote)
                    .foregroundColor(.secondary)

                Picker("Existing Session", selection: $selectedExistingSessionId) {
                    Text("Choose a session").tag(String?.none)
                    ForEach(sessionSummaries) { session in
                        Text(session.name).tag(Optional(session.id))
                    }
                }
                .pickerStyle(.menu)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Difficulty Speed Mode")
                    .font(.subheadline.weight(.semibold))

                Picker("Speed Mode", selection: $selectedSpeedMode) {
                    ForEach(SessionSpeedMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Text(speedModeDescription(selectedSpeedMode))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Button(action: saveAndOpenSession) {
                Text(saveChoice == .createNew ? "Create Session & Play" : "Add To Session & Play")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ZenocabPrimaryButtonStyle())
            .disabled(isSaveDisabled)
        }
        .padding(18)
        .background(Color.white.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private var previousSessionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Previous Sessions")
                .font(.title3.weight(.semibold))

            if sessionSummaries.isEmpty {
                Text("No saved sessions yet. Generate a deck above to create your first one.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach($sessionSummaries) { $session in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.name)
                                    .font(.headline)
                                Text("\(session.cardCount) cards • Updated \(session.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("Play") {
                                openExistingSession(session)
                            }
                            .buttonStyle(ZenocabSecondaryButtonStyle())
                        }

                        Picker("Session Speed", selection: $session.speedMode) {
                            ForEach(SessionSpeedMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: session.speedMode) { _, newValue in
                            updateSpeedMode(for: session.id, mode: newValue)
                        }
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.74))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
            }
        }
    }

    private var isGenerateDisabled: Bool {
        isGenerating || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isSaveDisabled: Bool {
        generatedDeck.isEmpty || dbManager == nil || (saveChoice == .addToExisting && selectedExistingSessionId == nil)
    }

    private func generateDeck() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isGenerating = true
        generationError = nil
        saveSummary = nil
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
                    selectedSpeedMode = .easy
                    isGenerating = false
                }
            } catch {
                await MainActor.run {
                    generationError = "Deck generation failed. Make sure backend is reachable from the app."
                    isGenerating = false
                }
            }
        }
    }

    private func saveAndOpenSession() {
        guard let dbManager else {
            generationError = "Database unavailable."
            return
        }

        do {
            let session: DeckSession
            if saveChoice == .createNew {
                session = try dbManager.createSession(
                    name: newSessionName,
                    sourceTextHash: sourceTextHash(inputText),
                    speedMode: selectedSpeedMode
                )
            } else {
                guard let selectedExistingSessionId else {
                    generationError = "Choose an existing session first."
                    return
                }
                try dbManager.updateSessionSpeedMode(sessionId: selectedExistingSessionId, mode: selectedSpeedMode)
                guard let existing = try dbManager.listSessions().first(where: { $0.id == selectedExistingSessionId }) else {
                    generationError = "That session could not be found."
                    return
                }
                session = DeckSession(
                    id: existing.id,
                    name: existing.name,
                    sourceTextHash: existing.sourceTextHash,
                    speedMode: selectedSpeedMode,
                    createdAt: existing.createdAt,
                    updatedAt: existing.updatedAt
                )
            }

            let result = try dbManager.addCards(to: session.id, cards: generatedDeck, dedupe: true)
            saveSummary = "\(result.generated) generated, \(result.added) added, \(result.skipped) skipped."
            loadSessions()
            launchTarget = SessionLaunchTarget(sessionId: session.id, sessionName: session.name, speedMode: selectedSpeedMode)
            resetPostSaveInputs()
        } catch {
            generationError = "Saving session failed: \(error.localizedDescription)"
        }
    }

    private func openExistingSession(_ session: DeckSessionSummary) {
        launchTarget = SessionLaunchTarget(sessionId: session.id, sessionName: session.name, speedMode: session.speedMode)
    }

    private func updateSpeedMode(for sessionId: String, mode: SessionSpeedMode) {
        do {
            try dbManager?.updateSessionSpeedMode(sessionId: sessionId, mode: mode)
            loadSessions()
        } catch {
            generationError = "Updating speed mode failed: \(error.localizedDescription)"
        }
    }

    private func loadSessions() {
        do {
            sessionSummaries = try dbManager?.listSessions() ?? []
            if saveChoice == .addToExisting, selectedExistingSessionId == nil {
                selectedExistingSessionId = sessionSummaries.first?.id
            }
        } catch {
            generationError = "Loading sessions failed: \(error.localizedDescription)"
        }
    }

    private func resetPostSaveInputs() {
        generatedDeck = []
        newSessionName = ""
        selectedSpeedMode = .easy
        selectedExistingSessionId = sessionSummaries.first?.id
    }

    private func speedModeDescription(_ mode: SessionSpeedMode) -> String {
        "\(mode.title): calmer motion, bubbles spawn every \(mode.spawnInterval.formatted(.number.precision(.fractionLength(1))))s and fade after \(Int(mode.bubbleLifetime))s."
    }

    private func sourceTextHash(_ text: String) -> String {
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func makeDatabaseManager() -> DatabaseManager? {
        do {
            let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            guard let applicationSupport else { return nil }
            let folderURL = applicationSupport.appendingPathComponent("Zenocab", isDirectory: true)
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true, attributes: nil)
            return try DatabaseManager(databaseURL: folderURL.appendingPathComponent("zenocab.sqlite"))
        } catch {
            return nil
        }
    }
}

private struct ZenocabPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .padding()
            .background(configuration.isPressed ? Color.orange.opacity(0.7) : Color.orange)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

private struct ZenocabSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundColor(Color.orange)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background(Color.white.opacity(configuration.isPressed ? 0.65 : 0.85))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.orange.opacity(0.4), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    DashboardView()
}
