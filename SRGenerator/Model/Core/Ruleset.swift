import Foundation

/// A complete, self-contained description of one Shadowrun edition's rules.
///
/// Everything edition-specific lives behind this protocol. The model,
/// persistence, sheet, and wizard layers only ever talk to a `Ruleset` resolved
/// from a character's `EditionID` (see `RulesetRegistry`), which is what makes
/// the app portable across editions.
///
/// A ruleset is *data + interpretation*: it exposes definition tables
/// (attributes, metatypes, skills, magic, the priority table, creation steps)
/// and a handful of pure functions that interpret a `Character` against those
/// tables (derived stats, condition monitors, validation, creation budget).
protocol Ruleset {
    // Identity
    var editionID: EditionID { get }
    var displayName: String { get }      // "Shadowrun, First Edition"
    var shortName: String { get }        // "SR1e"

    // Definition tables
    var attributes: [AttributeDefinition] { get }
    var metatypes: [MetatypeDefinition] { get }
    var skillCategories: [SkillCategory] { get }
    var skills: [SkillDefinition] { get }
    var magicTypes: [MagicTypeDefinition] { get }
    var priorityTable: PriorityTable { get }
    var creationSteps: [CreationStepDescriptor] { get }

    // Construction
    /// A fresh, empty character for this edition with sensible defaults.
    func makeBlankCharacter(name: String, role: CharacterRole) -> Character

    // Interpretation (pure functions over a character)

    /// The effective value of an attribute including racial modifiers
    /// (`base + metatype modifier`), clamped to the racial range.
    func effectiveAttribute(_ attributeID: String, for character: Character) -> Int

    /// The racial maximum for an attribute given the character's metatype.
    func racialMaximum(_ attributeID: String, for character: Character) -> Int

    /// Read-only computed stats (Reaction, dice pools, …) for the sheet.
    func derivedValues(for character: Character) -> [DerivedValue]

    /// Damage tracks for the sheet, reflecting current damage.
    func conditionMonitors(for character: Character) -> [ConditionMonitor]

    /// The point/resource budget implied by the character's chosen priorities.
    func creationBudget(for character: Character) -> CreationBudget

    /// Problems and notes for a character (used by the wizard and the sheet).
    func validate(_ character: Character) -> [ValidationIssue]

    /// Built-in, non-copyrightable mechanics passages used to seed the rulebook
    /// index so search works before the user imports the actual corebook.
    func rulebookSeed() -> [RulebookSeedEntry]
}

// MARK: - Convenience lookups shared by all rulesets

extension Ruleset {
    func attribute(_ id: String) -> AttributeDefinition? {
        attributes.first { $0.id == id }
    }

    func metatype(_ id: String?) -> MetatypeDefinition? {
        guard let id else { return nil }
        return metatypes.first { $0.id == id }
    }

    func magicType(_ id: String?) -> MagicTypeDefinition? {
        guard let id else { return nil }
        return magicTypes.first { $0.id == id }
    }

    func skill(_ id: String) -> SkillDefinition? {
        skills.first { $0.id == id }
    }

    func skills(in categoryID: String) -> [SkillDefinition] {
        skills.filter { $0.categoryID == categoryID }
    }

    /// Attributes of a given kind, in display order.
    func attributes(of kind: AttributeKind) -> [AttributeDefinition] {
        attributes.filter { $0.kind == kind }.sorted { $0.order < $1.order }
    }

    /// Editions without an authored seed simply contribute nothing.
    func rulebookSeed() -> [RulebookSeedEntry] { [] }
}
