import SwiftUI
import UniformTypeIdentifiers
import CryptoKit
import WebKit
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

enum ZenocabTheme {
    static let background = Color(red: 0.968, green: 0.968, blue: 0.968)
    static let card = Color.white.opacity(0.9)
    static let stroke = Color(red: 0.84, green: 0.86, blue: 0.9)
    static let ink = Color(red: 0.141, green: 0.145, blue: 0.161)
    static let mutedInk = Color(red: 0.38, green: 0.41, blue: 0.45)
    static let blue = Color(red: 0.251, green: 0.608, blue: 0.925)
    static let lavender = Color(red: 0.855, green: 0.836, blue: 0.992)
    static let lime = Color(red: 0.859, green: 0.973, blue: 0.506)
    static let softWhite = Color(red: 0.968, green: 0.968, blue: 0.968)
    static let success = Color(red: 0.2, green: 0.56, blue: 0.36)
    static let warning = Color(red: 0.82, green: 0.31, blue: 0.48)
}

@MainActor
struct BundleSVGView: UIViewRepresentable {
    typealias UIViewType = WKWebView
    typealias Context = UIViewRepresentableContext<BundleSVGView>

    let resourceName: String
    var shouldFill: Bool = false

    final class Coordinator {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIViewType {
        let webView = WKWebView(frame: .zero)
        webView.backgroundColor = .clear
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isUserInteractionEnabled = false
        webView.contentMode = .scaleAspectFit
        loadSVG(in: webView)
        return webView
    }

    func updateUIView(_ uiView: UIViewType, context: Context) {
        loadSVG(in: uiView)
    }

    private func loadSVG(in webView: WKWebView) {
        let url = Bundle.main.url(forResource: resourceName, withExtension: "svg", subdirectory: "DevelopmentAssets")
            ?? Bundle.main.url(forResource: resourceName, withExtension: "svg")
        guard let url else {
            return
        }
        guard let svgString = try? String(contentsOf: url, encoding: .utf8) else {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
            return
        }

        let fitMode = shouldFill ? "cover" : "contain"
        let html = """
        <!doctype html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
        <style>
          html, body {
            margin: 0;
            padding: 0;
            width: 100%;
            height: 100%;
            overflow: hidden;
            background: transparent;
          }
          body {
            display: flex;
            align-items: center;
            justify-content: center;
          }
          svg {
            width: 100%;
            height: 100%;
            object-fit: \(fitMode);
            display: block;
          }
        </style>
        </head>
        <body>
        \(svgString)
        </body>
        </html>
        """

        webView.loadHTMLString(html, baseURL: url.deletingLastPathComponent())
    }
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
            .background(ZenocabTheme.background.ignoresSafeArea())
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

    private var sectionTitleFont: Font {
        .system(size: 26, weight: .semibold, design: .default)
    }

    private var bodyFont: Font {
        .system(size: 17, weight: .regular, design: .default)
    }

    private var captionFont: Font {
        .system(size: 14, weight: .regular, design: .default)
    }

    private var cardSectionBackground: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(ZenocabTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(ZenocabTheme.stroke, lineWidth: 1)
            )
    }

    private var inputFieldStroke: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .stroke(ZenocabTheme.stroke, lineWidth: 1)
    }

    private var pickerTint: some View {
        EmptyView().tint(ZenocabTheme.blue)
    }

    private var cardShadow: some View {
        Color.clear.shadow(color: .black.opacity(0.03), radius: 18, x: 0, y: 10)
    }

    private func cardSection<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            content()
        }
        .padding(22)
        .background(cardSectionBackground)
        .shadow(color: .black.opacity(0.03), radius: 18, x: 0, y: 10)
    }

    private var textInputSection: some View {
        cardSection {
            Text("Generate From Text")
                .font(sectionTitleFont)
                .foregroundColor(ZenocabTheme.ink)

            Text("Paste a paragraph, article, a few sentences, or a single webpage link (http/https). For links we fetch the page and use the main text only—no images. Then we’ll build a deck you can save or append to an existing session.")
                .font(captionFont)
                .foregroundColor(ZenocabTheme.mutedInk)

            Picker("Source Language", selection: $sourceLanguage) {
                Text("Auto").tag(SourceLanguageHint.auto)
                Text("English").tag(SourceLanguageHint.en)
                Text("German").tag(SourceLanguageHint.de)
            }
            .pickerStyle(.segmented)
            .tint(ZenocabTheme.blue)

            TextEditor(text: $inputText)
                .frame(minHeight: 180)
                .padding(14)
                .background(ZenocabTheme.softWhite)
                .overlay(inputFieldStroke)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .font(bodyFont)
                .foregroundColor(ZenocabTheme.ink)

            HStack(spacing: 12) {
                Button(action: generateDeck) {
                    HStack(spacing: 8) {
                        if isGenerating {
                            ProgressView()
                                .progressViewStyle(.circular)
                        }
                        Text(isGenerating ? "Generating..." : "Generate Deck")
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(ZenocabPrimaryButtonStyle())
                .disabled(isGenerateDisabled)

                Button(action: { showFileImporter = true }) {
                    Label("Import", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(ZenocabSecondaryButtonStyle())
            }

            if let generationError {
                Text(generationError)
                    .font(captionFont)
                    .foregroundColor(ZenocabTheme.warning)
            }
        }
    }

    private var generationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !generatedDeck.isEmpty {
                Text("Generated \(generatedDeck.count) cards from the latest text.")
                    .font(captionFont)
                    .foregroundColor(ZenocabTheme.success)
            }

            if let saveSummary {
                Text(saveSummary)
                    .font(captionFont)
                    .foregroundColor(ZenocabTheme.ink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sessionSaveSection: some View {
        cardSection {
            Text("Save This Deck")
                .font(sectionTitleFont)
                .foregroundColor(ZenocabTheme.ink)

            Picker("Save Choice", selection: $saveChoice) {
                ForEach(SessionSaveChoice.allCases) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .tint(ZenocabTheme.ink)

            if saveChoice == .createNew {
                TextField("Session name (optional)", text: $newSessionName)
                    .textFieldStyle(.roundedBorder)
                    .font(bodyFont)
            } else {
                Text("Append this generated deck into one of your saved sessions.")
                    .font(captionFont)
                    .foregroundColor(ZenocabTheme.mutedInk)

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
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundColor(ZenocabTheme.ink)

                Picker("Speed Mode", selection: $selectedSpeedMode) {
                    ForEach(SessionSpeedMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .tint(ZenocabTheme.blue)

                Text(speedModeDescription(selectedSpeedMode))
                    .font(captionFont)
                    .foregroundColor(ZenocabTheme.mutedInk)
            }

            Button(action: saveAndOpenSession) {
                Text(saveChoice == .createNew ? "Create Session & Play" : "Add To Session & Play")
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
            .buttonStyle(ZenocabPrimaryButtonStyle())
            .disabled(isSaveDisabled)
        }
    }

    private var previousSessionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Previous Sessions")
                .font(sectionTitleFont)
                .foregroundColor(ZenocabTheme.ink)

            if sessionSummaries.isEmpty {
                Text("No saved sessions yet. Generate a deck above to create your first one.")
                    .font(bodyFont)
                    .foregroundColor(ZenocabTheme.mutedInk)
            } else {
                ForEach($sessionSummaries) { $session in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.name)
                                    .font(.system(size: 20, weight: .semibold, design: .default))
                                    .foregroundColor(ZenocabTheme.ink)
                                Text("\(session.cardCount) cards • Updated \(session.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(captionFont)
                                    .foregroundColor(ZenocabTheme.mutedInk)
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
                        .tint(ZenocabTheme.lime)
                        .onChange(of: session.speedMode) { _, newValue in
                            updateSpeedMode(for: session.id, mode: newValue)
                        }
                    }
                    .padding(18)
                    .background(cardSectionBackground)
                    .shadow(color: .black.opacity(0.03), radius: 18, x: 0, y: 10)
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

    private func singleHTTPURLString(from trimmed: String) -> String? {
        let parts = trimmed.split { $0.isWhitespace || $0.isNewline }
        guard parts.count == 1, let single = parts.first.map(String.init) else { return nil }
        guard let url = URL(string: single), let scheme = url.scheme?.lowercased() else { return nil }
        guard scheme == "http" || scheme == "https", url.host != nil else { return nil }
        return single
    }

    private func generateDeck() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let pastedURL = singleHTTPURLString(from: trimmed)

        isGenerating = true
        generationError = nil
        saveSummary = nil
        generatedDeck = []

        Task {
            do {
                let cards: [DeckCard]
                if let pastedURL {
                    cards = try await networkClient.buildDeck(
                        fromURL: pastedURL,
                        sourceLanguage: sourceLanguage,
                        maxCards: 12
                    )
                } else {
                    cards = try await networkClient.buildDeck(
                        from: trimmed,
                        sourceLanguage: sourceLanguage,
                        maxCards: 12
                    )
                }
                await MainActor.run {
                    generatedDeck = cards
                    if cards.isEmpty {
                        generationError = "No vocabulary pairs were generated. Try longer text or a different page."
                    }
                    selectedSpeedMode = .easy
                    isGenerating = false
                }
            } catch let httpError as ZenocabHTTPError {
                await MainActor.run {
                    generationError = httpError.errorDescription ?? "Request failed."
                    isGenerating = false
                }
            } catch {
                await MainActor.run {
                    if pastedURL != nil {
                        generationError = "Could not build from this link. Check the URL, your network, and that the backend is running—or paste the article text instead."
                    } else {
                        generationError = "Deck generation failed. Make sure backend is reachable from the app."
                    }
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
            .font(.system(size: 17, weight: .semibold, design: .default))
            .foregroundColor(ZenocabTheme.softWhite)
            .frame(minHeight: 54)
            .padding(.horizontal, 18)
            .background(configuration.isPressed ? ZenocabTheme.ink.opacity(0.9) : ZenocabTheme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

private struct ZenocabSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .default))
            .foregroundColor(ZenocabTheme.ink)
            .frame(minHeight: 54)
            .padding(.horizontal, 18)
            .background(configuration.isPressed ? ZenocabTheme.lavender.opacity(0.9) : ZenocabTheme.lavender)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(ZenocabTheme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

#Preview {
    DashboardView()
}
