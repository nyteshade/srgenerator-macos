import SwiftUI

/// Centralized menu-bar command definitions for SRGenerator.
///
/// SwiftUI provides the standard App / File / Edit / View / Window / Help
/// menus automatically. This type is where we customize and extend them as
/// character-management features land. The items below are intentional,
/// disabled placeholders that establish the menu structure without wiring up
/// any character logic yet.
struct AppCommands: Commands {
    var body: some Commands {
        // Replace the default "New" item so the File menu is ready for
        // document-style character commands.
        CommandGroup(replacing: .newItem) {
            Button("New Character") {
                // TODO: hook up character creation
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(true)

            Button("Open Character…") {
                // TODO: hook up character loading
            }
            .keyboardShortcut("o", modifiers: .command)
            .disabled(true)
        }

        // A dedicated top-level menu reserved for character actions.
        CommandMenu("Character") {
            Button("Roll Attributes") {
                // TODO
            }
            .disabled(true)
        }
    }
}
