import SwiftUI

/// Sidebar listing characters grouped by campaign, plus an "Unfiled" group for
/// characters not attached to any campaign. Both PCs and NPCs appear here, tagged
/// by role.
struct LibrarySidebar: View {
    @Environment(CharacterLibrary.self) private var library
    @Environment(CreationCoordinator.self) private var creation

    @Binding var selection: UUID?

    @State private var showingNewCampaign = false
    @State private var newCampaignName = ""

    var body: some View {
        List(selection: $selection) {
            ForEach(library.campaigns) { campaign in
                Section(campaign.name.isEmpty ? "Untitled Campaign" : campaign.name) {
                    let members = library.characters(in: campaign.id)
                    if members.isEmpty {
                        Text("No characters")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    } else {
                        ForEach(members) { character in
                            CharacterRow(character: character)
                        }
                    }
                }
            }

            Section("Unfiled") {
                let unfiled = library.unfiledCharacters
                if unfiled.isEmpty {
                    Text("No characters")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(unfiled) { character in
                        CharacterRow(character: character)
                    }
                }
            }
        }
        .contextMenu(forSelectionType: UUID.self) { ids in
            if let id = ids.first, let character = library.character(id) {
                campaignAssignmentMenu(for: character)
                Button("Edit Build…") { creation.resume(character) }
                Divider()
                Button("Delete", role: .destructive) {
                    library.deleteCharacter(id)
                    if selection == id { selection = nil }
                }
            }
        }
        .safeAreaInset(edge: .bottom) { toolbar }
        .navigationTitle("Library")
        .alert("New Campaign", isPresented: $showingNewCampaign) {
            TextField("Name", text: $newCampaignName)
            Button("Create") {
                let name = newCampaignName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                library.upsert(Campaign(name: name))
                newCampaignName = ""
            }
            Button("Cancel", role: .cancel) { newCampaignName = "" }
        }
    }

    @ViewBuilder
    private func campaignAssignmentMenu(for character: Character) -> some View {
        Menu("Move to Campaign") {
            Button("Unfiled") {
                library.assign(character: character.id, toCampaign: nil)
            }
            Divider()
            ForEach(library.campaigns) { campaign in
                Button(campaign.name) {
                    library.assign(character: character.id, toCampaign: campaign.id)
                }
            }
        }
    }

    private var toolbar: some View {
        HStack {
            Button {
                creation.startNewCharacter()
            } label: {
                Label("New Character", systemImage: "plus")
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                showingNewCampaign = true
            } label: {
                Label("New Campaign", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
            .labelStyle(.iconOnly)
            .help("New Campaign")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

/// One character entry in the sidebar.
private struct CharacterRow: View {
    @Environment(CharacterLibrary.self) private var library
    let character: Character

    var body: some View {
        let ruleset = character.ruleset
        HStack(spacing: 10) {
            Image(systemName: character.role == .pc ? "person.fill" : "person")
                .foregroundStyle(character.role == .pc ? Color.accentColor : .secondary)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(character.name.isEmpty ? "Unnamed" : character.name)
                    .lineLimit(1)
                Text(character.listSubtitle(using: ruleset))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if !character.creation.isComplete {
                Image(systemName: "pencil.circle")
                    .foregroundStyle(.tertiary)
                    .help("Draft — creation in progress")
            }
        }
        .tag(character.id)
    }
}
