import SwiftUI

// MARK: - Priorities

/// The character-creation priority table, shown in full and made interactive.
///
/// Rather than abstract A–E pickers, this renders the whole matrix — ranks A–E
/// down the side, the five categories across the top, and what each rank grants
/// in each category in every cell. You build your character by tapping one cell
/// per column; the rules (one rank per category, each rank used once) are
/// enforced by swapping, so you always have a valid spread. This means you never
/// need the book open to understand what a priority buys you.
struct PriorityStep: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    private let rankWidth: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            legend
            table
            unassignedNotice
        }
    }

    // MARK: Legend — what the categories mean

    private var legend: some View {
        SectionCard(title: "How Priorities Work", systemImage: "info.circle") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Spread the five ranks **A–E** across the five categories — one rank each, A is the strongest. Tap a cell to assign that rank to that category. Picking a cell that conflicts swaps the two so the spread stays valid.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(PriorityCategory.allCases) { category in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(category.displayName)
                                .font(.caption.weight(.semibold))
                                .frame(width: 84, alignment: .leading)
                            Text(description(for: category))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // MARK: The interactive matrix

    private var table: some View {
        SectionCard(title: "Priority Table", systemImage: "tablecells") {
            // Responsive layout: a fixed-width rank column plus five equal-width
            // flexible columns that always fit the available space — no horizontal
            // scrolling, so every category is visible at once.
            VStack(spacing: 6) {
                // Header
                HStack(alignment: .bottom, spacing: 6) {
                    Text("Rank")
                        .font(.caption.weight(.semibold))
                        .frame(width: rankWidth, alignment: .leading)
                    ForEach(PriorityCategory.allCases) { category in
                        Text(category.displayName)
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Divider()

                // One row per rank A–E.
                ForEach(PriorityRank.allCases) { rank in
                    HStack(alignment: .top, spacing: 6) {
                        Text(rank.rawValue)
                            .font(.title3.weight(.bold).monospaced())
                            .frame(width: rankWidth, alignment: .leading)
                        ForEach(PriorityCategory.allCases) { category in
                            cell(rank: rank, category: category)
                        }
                    }
                }
            }
        }
    }

    private func cell(rank: PriorityRank, category: PriorityCategory) -> some View {
        let isSelected = character.rank(for: category) == rank
        return Button {
            select(rank, for: category)
        } label: {
            HStack(alignment: .top, spacing: 4) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.4))
                Text(grantText(category: category, rank: rank))
                    .font(.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
            .background(
                isSelected ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 7)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var unassignedNotice: some View {
        let assigned = Set(character.priorities.map(\.category))
        let missing = PriorityCategory.allCases.filter { !assigned.contains($0) }
        return Group {
            if missing.isEmpty {
                Label("All five priorities assigned.", systemImage: "checkmark.seal.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            } else {
                Label("Still to assign: \(missing.map(\.displayName).joined(separator: ", "))",
                      systemImage: "exclamationmark.circle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        }
    }

    // MARK: Selection logic (swap to keep a valid permutation)

    private func select(_ rank: PriorityRank, for category: PriorityCategory) {
        // Tapping the already-selected cell clears it.
        if character.rank(for: category) == rank {
            character.priorities.removeAll { $0.category == category }
            return
        }
        // If another category already holds this rank, hand it this category's
        // current rank (a straight swap), or clear it if we had none.
        if let clash = character.priorities.first(where: { $0.rank == rank && $0.category != category }) {
            if let current = character.rank(for: category) {
                character.assignPriority(current, to: clash.category)
            } else {
                character.priorities.removeAll { $0.category == clash.category }
            }
        }
        character.assignPriority(rank, to: category)
    }

    // MARK: Text

    private func description(for category: PriorityCategory) -> String {
        switch category {
        case .metatype:   return "Which metahuman races you may play (human, dwarf, elf, ork, troll)."
        case .magic:      return "Whether you're Awakened — a full magician or physical adept — or mundane."
        case .attributes: return "How many points you get to raise your six attributes."
        case .skills:     return "How many points you get to buy and rate skills."
        case .resources:  return "Starting nuyen for gear, weapons, cyberware, and lifestyle."
        }
    }

    private func grantText(category: PriorityCategory, rank: PriorityRank) -> String {
        let row = ruleset.priorityTable.row(rank)
        switch category {
        case .metatype:
            let names = row.metatypeChoices.compactMap { ruleset.metatype($0.id)?.name }
            return names.isEmpty ? "—" : names.joined(separator: ", ")
        case .magic:
            let names = row.magicChoices.compactMap { ruleset.magicType($0.id)?.name }
            return names.isEmpty ? "—" : names.joined(separator: ", ")
        case .attributes:
            return "\(row.attributePoints ?? 0) attribute points"
        case .skills:
            return "\(row.skillPoints ?? 0) skill points"
        case .resources:
            return "\((row.resources ?? 0).formatted())¥"
        }
    }
}

// MARK: - Metatype

struct MetatypeStep: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        let available = Set(ruleset.creationBudget(for: character).availableMetatypes)

        SectionCard(title: "Metatype", systemImage: "person.fill") {
            VStack(alignment: .leading, spacing: 8) {
                if character.rank(for: .metatype) == nil {
                    Text("Assign a Metatype priority first to see what's available.")
                        .font(.callout).foregroundStyle(.orange)
                }
                ForEach(ruleset.metatypes) { metatype in
                    let isAvailable = available.contains(metatype.id)
                    ChoiceRow(
                        title: metatype.name,
                        subtitle: metatype.summary,
                        modifiers: modifierSummary(metatype),
                        tags: metatype.qualities,
                        detail: metatype.ramifications,
                        isSelected: character.metatypeID == metatype.id,
                        isEnabled: isAvailable
                    ) {
                        character.metatypeID = metatype.id
                    }
                }
            }
        }
    }

    private func modifierSummary(_ metatype: MetatypeDefinition) -> String {
        guard !metatype.attributeModifiers.isEmpty else { return "No attribute modifiers" }
        return metatype.attributeModifiers
            .sorted { ($0.key) < ($1.key) }
            .map { key, value in
                let abbr = ruleset.attribute(key)?.abbreviation ?? key
                return "\(abbr) \(value >= 0 ? "+" : "")\(value)"
            }
            .joined(separator: "  ")
    }
}

// MARK: - Magic

struct MagicStep: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        let available = Set(ruleset.creationBudget(for: character).availableMagicTypes)

        SectionCard(title: "Magic", systemImage: "sparkles") {
            VStack(alignment: .leading, spacing: 8) {
                if character.rank(for: .magic) == nil {
                    Text("Assign a Magic priority first to see what's available.")
                        .font(.callout).foregroundStyle(.orange)
                }
                ForEach(ruleset.magicTypes) { type in
                    let isAvailable = available.contains(type.id)
                    ChoiceRow(
                        title: type.name,
                        subtitle: type.notes ?? "",
                        tags: type.isAwakened ? ["Awakened"] : ["Mundane"],
                        detail: type.ramifications,
                        isSelected: character.magicTypeID == type.id,
                        isEnabled: isAvailable
                    ) {
                        character.magicTypeID = type.id
                    }
                }
            }
        }
    }
}

// MARK: - Identity

struct IdentityStep: View {
    @Binding var character: Character

    var body: some View {
        SectionCard(title: "Identity", systemImage: "person.text.rectangle") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                field("Name") { TextField("Required", text: $character.name) }
                field("Street Handle") { TextField("Alias", text: optional(\.streetName)) }
                field("Player") { TextField("Player name", text: optional(\.playerName)) }
                GridRow {
                    Text("Role").gridColumnAlignment(.leading)
                    Picker("", selection: $character.role) {
                        ForEach(CharacterRole.allCases) { Text($0.displayName).tag($0) }
                    }.labelsHidden().fixedSize()
                }
                field("Gender") { TextField("Optional", text: optional(\.gender)) }
                field("Age") { TextField("Optional", text: optional(\.age)) }
                GridRow {
                    Text("Description").gridColumnAlignment(.leading)
                    TextField("Notes", text: optional(\.description), axis: .vertical)
                        .lineLimit(3, reservesSpace: true)
                }
            }
            .textFieldStyle(.roundedBorder)
        }
    }

    @ViewBuilder
    private func field(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.leading)
            content()
        }
    }

    /// Bind a `String?` profile field as a non-optional `String`.
    private func optional(_ keyPath: WritableKeyPath<CharacterProfile, String?>) -> Binding<String> {
        Binding(
            get: { character.profile[keyPath: keyPath] ?? "" },
            set: { character.profile[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }
}

// MARK: - Review

struct ReviewStep: View {
    let character: Character
    let ruleset: any Ruleset

    var body: some View {
        let issues = ruleset.validate(character)
        let errors = issues.filter { $0.severity == .error }

        VStack(alignment: .leading, spacing: 16) {
            SectionCard(title: "Summary", systemImage: "person.crop.rectangle") {
                VStack(alignment: .leading, spacing: 6) {
                    summaryRow("Name", character.name.isEmpty ? "—" : character.name)
                    summaryRow("Role", character.role.displayName)
                    summaryRow("Metatype", ruleset.metatype(character.metatypeID)?.name ?? "—")
                    summaryRow("Magic", ruleset.magicType(character.magicTypeID)?.name ?? "—")
                    Divider()
                    ForEach(ruleset.attributes(of: .physical) + ruleset.attributes(of: .mental)) { def in
                        summaryRow(def.name, "\(ruleset.effectiveAttribute(def.id, for: character))")
                    }
                    Divider()
                    summaryRow("Skills", "\(character.skills.count)")
                    summaryRow("Gear cost", "\(character.totalGearCost.formatted())¥")
                }
            }

            if errors.isEmpty {
                Label("Ready to finish — no blocking issues.", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                SectionCard(title: "Resolve Before Finishing", systemImage: "xmark.octagon") {
                    ValidationListView(issues: errors)
                }
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.medium)
        }
    }
}

// MARK: - Shared choice row

/// A selectable option row used by the metatype and magic steps. Shows flavor,
/// mechanical modifiers, and an info button revealing the full consequences of
/// the choice — so it can be made without the rulebook.
private struct ChoiceRow: View {
    let title: String
    let subtitle: String
    var modifiers: String = ""
    let tags: [String]
    var detail: String = ""
    let isSelected: Bool
    let isEnabled: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).fontWeight(.medium)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !modifiers.isEmpty {
                        Text(modifiers)
                            .font(.caption.monospaced())
                            .foregroundStyle(Color.accentColor)
                    }
                    if !tags.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(tags, id: \.self) { TagChip(text: $0) }
                        }
                    }
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer()
                if !isEnabled {
                    Label("Locked", systemImage: "lock.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.tertiary)
                        .help("Raise this category's priority to unlock.")
                }
            }
            .padding(10)
            .background(isSelected ? Color.accentColor.opacity(0.08) : .clear,
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }
}
