import SwiftUI

// MARK: - Attributes

struct AttributesSection: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        let budget = ruleset.creationBudget(for: character)
        let spent = attributePointsSpent

        SectionCard(
            title: "Attributes",
            systemImage: "chart.bar",
            accessory: AnyView(InfoButton(
                title: "Spending Attribute Points",
                message: "Points are spent 1-for-1: raising an attribute by one always costs one point, no matter how high it already is. You can raise each attribute up to its racial maximum. Metatype modifiers (e.g. a troll's +5 Body) are added on top of what you buy and don't cost points — that's why the '=' value can exceed what you set."
            ))
        ) {
            VStack(alignment: .leading, spacing: 12) {
                BudgetBar(label: "Attribute Points", spent: spent, total: budget.attributePoints)

                Text("1 point raises an attribute by 1 (flat), up to its racial maximum. Racial modifiers add on top for free.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                    attributeRows(for: .physical)
                    Divider().gridCellColumns(4)
                    attributeRows(for: .mental)
                }
            }
        }
    }

    @ViewBuilder
    private func attributeRows(for kind: AttributeKind) -> some View {
        ForEach(ruleset.attributes(of: kind)) { def in
            GridRow {
                HStack(spacing: 4) {
                    Text(def.name)
                    InfoButton(title: def.name, message: def.summary)
                }
                .frame(width: 130, alignment: .leading)
                Stepper(
                    value: baseBinding(for: def),
                    in: def.minimum...def.baseMaximum
                ) {
                    Text("\(character.baseAttribute(def.id))")
                        .monospacedDigit()
                        .frame(width: 24)
                }
                .fixedSize()

                let effective = ruleset.effectiveAttribute(def.id, for: character)
                let racialMax = ruleset.racialMaximum(def.id, for: character)
                Text("= \(effective)")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                Text("max \(racialMax)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func baseBinding(for def: AttributeDefinition) -> Binding<Int> {
        Binding(
            get: { character.attributeBase[def.id] ?? def.minimum },
            set: { character.attributeBase[def.id] = $0 }
        )
    }

    private var attributePointsSpent: Int {
        ruleset.attributes
            .filter { !$0.isDerived }
            .reduce(0) { $0 + max(0, (character.attributeBase[$1.id] ?? $1.minimum) - $1.minimum) }
    }
}

// MARK: - Skills

struct SkillsSection: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        let budget = ruleset.creationBudget(for: character)
        let spent = character.skills.reduce(0) { $0 + max(0, $1.rating) }

        SectionCard(title: "Skills", systemImage: "figure.run", accessory: AnyView(addSkillMenu)) {
            VStack(alignment: .leading, spacing: 10) {
                BudgetBar(label: "Skill Points", spent: spent, total: budget.skillPoints)

                if character.skills.isEmpty {
                    Text("No skills yet. Use the + menu to add one.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach($character.skills) { $skill in
                        SkillRow(skill: $skill, ruleset: ruleset) {
                            character.skills.removeAll { $0.id == skill.id }
                        }
                    }
                }
            }
        }
    }

    private var addSkillMenu: some View {
        Menu {
            ForEach(ruleset.skillCategories) { category in
                let available = ruleset.skills(in: category.id)
                    .filter { def in !character.skills.contains { $0.skillID == def.id } }
                if !available.isEmpty {
                    Menu(category.name) {
                        ForEach(available) { def in
                            Button(def.name) {
                                character.skills.append(SkillEntry(skillID: def.id, rating: 1))
                            }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "plus")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}

private struct SkillRow: View {
    @Binding var skill: SkillEntry
    let ruleset: any Ruleset
    let onDelete: () -> Void

    var body: some View {
        let def = ruleset.skill(skill.skillID)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(def?.name ?? skill.skillID)
                    InfoButton(title: def?.name ?? skill.skillID, message: def?.summary ?? "")
                }
                HStack(spacing: 6) {
                    if let linked = def?.linkedAttributeID, let attr = ruleset.attribute(linked) {
                        Text("Linked: \(attr.abbreviation)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if let summary = def?.summary, !summary.isEmpty {
                        Text(summary)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }
            Spacer()
            if def?.allowsSpecialization == true {
                TextField("Specialization", text: Binding(
                    get: { skill.specialization ?? "" },
                    set: { skill.specialization = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(width: 150)
            }
            Stepper(value: $skill.rating, in: 1...12) {
                Text("\(skill.rating)").monospacedDigit().frame(width: 22)
            }
            .fixedSize()
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Resources (nuyen, gear, cyberware)

struct ResourcesSection: View {
    @Binding var character: Character
    let ruleset: any Ruleset

    var body: some View {
        let budget = ruleset.creationBudget(for: character)

        SectionCard(title: "Resources & Gear", systemImage: "dollarsign.circle") {
            VStack(alignment: .leading, spacing: 12) {
                BudgetBar(label: "Nuyen Spent", spent: character.totalGearCost, total: budget.resources, unit: "¥")

                HStack {
                    Text("Unspent Nuyen")
                    Spacer()
                    TextField("¥", value: $character.nuyen, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                }

                listEditor(
                    title: "Gear",
                    items: $character.gear,
                    addLabel: "Add Gear",
                    makeNew: { GearEntry(name: "New Item") }
                ) { $gear in
                    HStack {
                        TextField("Name", text: $gear.name).textFieldStyle(.roundedBorder)
                        Stepper(value: $gear.quantity, in: 1...999) {
                            Text("×\(gear.quantity)").monospacedDigit().frame(width: 36)
                        }.fixedSize()
                        TextField("Cost", value: $gear.cost, format: .number)
                            .textFieldStyle(.roundedBorder).frame(width: 90)
                    }
                }

                listEditor(
                    title: "Cyberware",
                    items: $character.cyberware,
                    addLabel: "Add Cyberware",
                    makeNew: { CyberwareEntry(name: "New Implant") }
                ) { $ware in
                    HStack {
                        TextField("Name", text: $ware.name).textFieldStyle(.roundedBorder)
                        HStack(spacing: 2) {
                            Text("ESS").font(.caption2).foregroundStyle(.secondary)
                            TextField("0", value: $ware.essenceCost, format: .number)
                                .textFieldStyle(.roundedBorder).frame(width: 56)
                        }
                        TextField("Cost", value: $ware.cost, format: .number)
                            .textFieldStyle(.roundedBorder).frame(width: 90)
                    }
                }
            }
        }
    }

    /// Generic add/remove list editor for a `Character` sub-collection.
    @ViewBuilder
    private func listEditor<Item: Identifiable>(
        title: String,
        items: Binding<[Item]>,
        addLabel: String,
        makeNew: @escaping () -> Item,
        @ViewBuilder row: @escaping (Binding<Item>) -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                Button {
                    items.wrappedValue.append(makeNew())
                } label: {
                    Label(addLabel, systemImage: "plus").font(.caption)
                }
                .buttonStyle(.borderless)
            }
            ForEach(items) { $item in
                HStack {
                    row($item)
                    Button(role: .destructive) {
                        items.wrappedValue.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }
}

// MARK: - Spells

struct SpellsSection: View {
    @Binding var character: Character

    var body: some View {
        SectionCard(title: "Spells", systemImage: "sparkles", accessory: AnyView(addButton)) {
            if character.spells.isEmpty {
                Text("No spells yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach($character.spells) { $spell in
                    HStack {
                        TextField("Name", text: $spell.name).textFieldStyle(.roundedBorder)
                        TextField("Category", text: Binding(
                            get: { spell.category ?? "" },
                            set: { spell.category = $0.isEmpty ? nil : $0 }
                        )).textFieldStyle(.roundedBorder).frame(width: 130)
                        Stepper(value: $spell.force, in: 1...12) {
                            Text("F\(spell.force)").monospacedDigit().frame(width: 34)
                        }.fixedSize()
                        Button(role: .destructive) {
                            character.spells.removeAll { $0.id == spell.id }
                        } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    private var addButton: some View {
        Button {
            character.spells.append(SpellEntry(name: "New Spell"))
        } label: { Image(systemName: "plus") }
        .buttonStyle(.borderless)
    }
}

// MARK: - Contacts

struct ContactsSection: View {
    @Binding var character: Character

    var body: some View {
        SectionCard(title: "Contacts", systemImage: "person.2", accessory: AnyView(addButton)) {
            if character.contacts.isEmpty {
                Text("No contacts yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach($character.contacts) { $contact in
                    HStack {
                        TextField("Name", text: $contact.name).textFieldStyle(.roundedBorder)
                        TextField("Archetype", text: Binding(
                            get: { contact.archetype ?? "" },
                            set: { contact.archetype = $0.isEmpty ? nil : $0 }
                        )).textFieldStyle(.roundedBorder).frame(width: 140)
                        Stepper(value: $contact.level, in: 1...3) {
                            Text("Lv \(contact.level)").monospacedDigit().frame(width: 40)
                        }.fixedSize()
                        Button(role: .destructive) {
                            character.contacts.removeAll { $0.id == contact.id }
                        } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    private var addButton: some View {
        Button {
            character.contacts.append(ContactEntry(name: "New Contact"))
        } label: { Image(systemName: "plus") }
        .buttonStyle(.borderless)
    }
}

// MARK: - Budget bar

/// A small spent/total bar used by attributes, skills, and resources.
struct BudgetBar: View {
    let label: String
    let spent: Int
    let total: Int
    var unit: String = ""

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(spent) / Double(total))
    }

    private var isOver: Bool { spent > total }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(spent)\(unit) / \(total)\(unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(isOver ? .red : .secondary)
            }
            ProgressView(value: fraction)
                .tint(isOver ? .red : .accentColor)
        }
    }
}
