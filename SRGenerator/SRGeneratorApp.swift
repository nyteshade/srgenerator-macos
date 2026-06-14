import SwiftUI

@main
struct SRGeneratorApp: App {
    /// The single, app-wide library of characters and campaigns.
    @State private var library = CharacterLibrary()

    /// Drives presentation of the character-creation wizard.
    @State private var creation = CreationCoordinator()

    /// The embedded rulebook RAG service (seeds + search).
    @State private var rulebook = RulebookService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .environment(creation)
                .environment(rulebook)
                .task { library.load() }
                .task { await rulebook.bootstrap() }
        }
        .commands {
            AppCommands(library: library, creation: creation)
        }
    }
}
