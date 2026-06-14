import SwiftUI

/// The character sheet — the heart of the editor.
///
/// It edits a *local draft* of the character and autosaves through the library
/// on every change, so the on-disk copy always matches what's on screen. The
/// whole sheet is driven by the character's resolved `Ruleset`, so it renders
/// any edition without edition-specific code here.
struct CharacterSheetView: View {
    @Environment(CharacterLibrary.self) private var library
    @Environment(CreationCoordinator.self) private var creation

    let characterID: UUID

    /// Local editable copy; `nil` until loaded from the library.
    @State private var draft: Character?

    var body: some View {
        Group {
            if let binding = Binding($draft) {
                editor(binding)
            } else {
                ProgressView()
            }
        }
        .onAppear { if draft == nil { draft = library.character(characterID) } }
        .onChange(of: draft) { _, newValue in
            if let newValue { library.upsert(newValue) }
        }
    }

    @ViewBuilder
    private func editor(_ character: Binding<Character>) -> some View {
        let ruleset = character.wrappedValue.ruleset
        let issues = ruleset.validate(character.wrappedValue)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                IdentityHeader(character: character, ruleset: ruleset)

                if !issues.isEmpty {
                    SectionCard(title: "Validation", systemImage: "checklist") {
                        ValidationListView(issues: issues)
                    }
                }

                AttributesSection(character: character, ruleset: ruleset)
                DerivedSection(character: character.wrappedValue, ruleset: ruleset)
                ConditionSection(character: character, ruleset: ruleset)
                SkillsSection(character: character, ruleset: ruleset)
                ResourcesSection(character: character, ruleset: ruleset)

                if let magic = ruleset.magicType(character.wrappedValue.magicTypeID), magic.canCastSpells {
                    SpellsSection(character: character)
                }

                ContactsSection(character: character)
            }
            .padding(18)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(character.wrappedValue.name.isEmpty ? "Unnamed Character" : character.wrappedValue.name)
        .toolbar {
            ToolbarItemGroup {
                if !character.wrappedValue.creation.isComplete {
                    Button {
                        creation.resume(character.wrappedValue)
                    } label: {
                        Label("Continue Build", systemImage: "wand.and.stars")
                    }
                } else {
                    Button {
                        creation.resume(character.wrappedValue)
                    } label: {
                        Label("Edit Build", systemImage: "slider.horizontal.3")
                    }
                }
            }
        }
    }
}

// MARK: - Identity

private struct IdentityHeader: View {
    @Environment(CharacterLibrary.self) private var library
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        SectionCard(title: "Identity", systemImage: "person.text.rectangle") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField("Name", text: $character.name)
                        .textFieldStyle(.roundedBorder)
                        .font(.title3)
                    TextField("Street Handle", text: Binding(
                        get: { character.profile.streetName ?? "" },
                        set: { character.profile.streetName = $0.isEmpty ? nil : $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                }

                HStack(spacing: 12) {
                    Picker("Role", selection: $character.role) {
                        ForEach(CharacterRole.allCases) { role in
                            Text(role.shortLabel).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()

                    Picker("Metatype", selection: Binding(
                        get: { character.metatypeID ?? "human" },
                        set: { character.metatypeID = $0 }
                    )) {
                        ForEach(ruleset.metatypes) { Text($0.name).tag($0.id) }
                    }

                    Picker("Magic", selection: Binding(
                        get: { character.magicTypeID ?? "mundane" },
                        set: { character.magicTypeID = $0 }
                    )) {
                        ForEach(ruleset.magicTypes) { Text($0.name).tag($0.id) }
                    }
                }

                HStack(spacing: 12) {
                    Picker("Campaign", selection: Binding(
                        get: { character.campaignID },
                        set: { newValue in
                            character.campaignID = newValue
                            library.assign(character: character.id, toCampaign: newValue)
                        }
                    )) {
                        Text("Unfiled").tag(UUID?.none)
                        ForEach(library.campaigns) { campaign in
                            Text(campaign.name).tag(UUID?.some(campaign.id))
                        }
                    }

                    Spacer()
                    TagChip(text: ruleset.shortName, systemImage: "books.vertical")
                }

                if let metatype = ruleset.metatype(character.metatypeID), !metatype.qualities.isEmpty {
                    FlowChips(items: metatype.qualities)
                }
            }
        }
    }
}

// MARK: - Derived

private struct DerivedSection: View {
    let character: Character
    let ruleset: any Ruleset

    var body: some View {
        SectionCard(title: "Derived Stats", systemImage: "function") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ruleset.derivedValues(for: character)) { value in
                        StatPill(label: value.name, value: value.value, detail: value.detail)
                    }
                }
            }
        }
    }
}

// MARK: - Condition monitors

private struct ConditionSection: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        SectionCard(
            title: "Condition Monitor",
            systemImage: "heart.text.square",
            accessory: AnyView(InfoButton(
                title: "Condition Monitor",
                message: "Each 10-box track records damage — Physical (red) and Stun (blue). Damage stages into wound levels (Light, Moderate, Serious, Deadly); the deeper the wound, the higher the target number on everything you do. Click a box to set the damage level; click the last filled box to heal one."
            ))
        ) {
            let monitors = ruleset.conditionMonitors(for: character)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(monitors) { monitor in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(monitor.name).font(.subheadline.weight(.medium))
                            Spacer()
                            if let stage = monitor.currentStageName {
                                Text("\(stage) (+\(monitor.currentPenalty) TN)")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        BoxTrack(
                            total: monitor.totalBoxes,
                            filled: binding(for: monitor.id),
                            stageBoundaries: [3, 6, 10],
                            tint: monitor.id == "stun" ? .blue : .red
                        )
                    }
                }
            }
        }
    }

    private func binding(for monitorID: String) -> Binding<Int> {
        switch monitorID {
        case "stun":
            return $character.damage.stunFilled
        default:
            return $character.damage.physicalFilled
        }
    }
}

/// A simple wrapping row of chips.
struct FlowChips: View {
    let items: [String]
    var body: some View {
        // A lightweight wrap using a vertical stack of horizontal rows is overkill
        // here; a horizontally scrolling strip reads cleanly for a handful of tags.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { TagChip(text: $0) }
            }
        }
    }
}
