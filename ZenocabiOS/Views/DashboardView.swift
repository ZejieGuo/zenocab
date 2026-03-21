import SwiftUI
import UniformTypeIdentifiers

public struct DashboardView: View {
    @State private var showFileImporter = false
    @State private var importedText = ""
    @State private var isPlaying = false
    
    public init() {}
    
    public var body: some View {
        NavigationView {
            VStack(spacing: 40) {
                Spacer()
                
                Text("Zenocab")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundColor(.orange)
                
                Text("Your personalized, low-stress vocabulary journey.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Spacer()
                
                VStack(spacing: 16) {
                    NavigationLink(destination: GameContainerView(), isActive: $isPlaying) {
                        Button(action: {
                            isPlaying = true
                        }) {
                            Text("Start Chill Session")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.orange)
                                .cornerRadius(16)
                        }
                    }
                    
                    Button(action: {
                        showFileImporter = true
                    }) {
                        Label("Import Deck (Anki .txt)", systemImage: "square.and.arrow.down")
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
                .padding(.horizontal, 32)
                
                Spacer()
            }
            .navigationBarHidden(true)
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, .commaSeparatedText],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let fileUrl = urls.first else { return }
                    if fileUrl.startAccessingSecurityScopedResource() {
                        if let content = try? String(contentsOf: fileUrl) {
                            self.importedText = content
                            print("Read \(content.count) characters. Ready for Backend /api/enrich!")
                        }
                        fileUrl.stopAccessingSecurityScopedResource()
                    }
                case .failure(let error):
                    print("Error selecting file: \(error.localizedDescription)")
                }
            }
        }
    }
}

#Preview {
    DashboardView()
}
