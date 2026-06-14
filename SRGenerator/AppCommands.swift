import SwiftUI
import AppKit

/// Menu-bar commands for SRGenerator, wired to the live library and the
/// creation wizard.
struct AppCommands: Commands {
    let library: CharacterLibrary
    let creation: CreationCoordinator

    var body: some Commands {
        // File menu: character document commands.
        CommandGroup(replacing: .newItem) {
            Button("New Character") {
                creation.startNewCharacter()
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("Import Character…") {
                importCharacters()
            }
            .keyboardShortcut("o", modifiers: .command)
        }

        // Dedicated top-level Character menu.
        CommandMenu("Character") {
            Button("New Character") {
                creation.startNewCharacter()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])

            Button("New NPC") {
                creation.startNewCharacter(role: .npc)
            }

            Divider()

            Button("New Campaign") {
                library.upsert(Campaign(name: "New Campaign"))
            }
        }
    }

    /// Present an open panel and import the selected character document(s). The
    /// app's user-selected-files entitlement permits reading these.
    @MainActor
    private func importCharacters() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Import"
        panel.message = "Choose SRGenerator character file(s) to import."
        if panel.runModal() == .OK {
            for url in panel.urls {
                library.importCharacter(from: url)
            }
        }
    }
}
