import SwiftUI

/// Top-level window: a sidebar of campaigns & characters on the left, the
/// selected character's sheet on the right, and the creation wizard presented
/// as a sheet over everything.
struct RootView: View {
    @Environment(CharacterLibrary.self) private var library
    @Environment(CreationCoordinator.self) private var creation

    @State private var selection: UUID?
    @State private var showRulebook = false

    var body: some View {
        @Bindable var creation = creation

        NavigationSplitView {
            LibrarySidebar(selection: $selection)
                .frame(minWidth: 240)
        } detail: {
            detail
                .frame(minWidth: 520, minHeight: 480)
        }
        .toolbar {
            ToolbarItem {
                Button {
                    showRulebook.toggle()
                } label: {
                    Label("Rulebook", systemImage: "books.vertical")
                }
                .help("Toggle the rulebook search panel")
            }
        }
        .inspector(isPresented: $showRulebook) {
            RulebookView()
                .inspectorColumnWidth(min: 280, ideal: 340, max: 480)
        }
        .sheet(isPresented: $creation.isPresented) {
            CreationWizardView(onFinish: { finished in
                let saved = library.upsert(finished)
                selection = saved.id
            })
        }
        .onChange(of: library.lastError) { _, error in
            // Surfacing errors inline keeps disk problems visible during editing.
            if let error { print("[CharacterLibrary] \(error)") }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let id = selection, library.character(id) != nil {
            CharacterSheetView(characterID: id)
                .id(id) // rebuild the editor's local draft when selection changes
        } else {
            EmptyLibraryDetail()
        }
    }
}

/// Shown when no character is selected (or the library is empty).
private struct EmptyLibraryDetail: View {
    @Environment(CreationCoordinator.self) private var creation

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.text.rectangle")
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
            Text("No Character Selected")
                .font(.title2.weight(.semibold))
            Text("Select a character from the sidebar, or create a new one.")
                .foregroundStyle(.secondary)
            Button {
                creation.startNewCharacter()
            } label: {
                Label("New Character", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}
