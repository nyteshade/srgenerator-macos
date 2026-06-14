import Foundation

// MARK: - Weighting

/// Anything carrying a tunable numeric weight.
///
/// Every choice the user makes and every bit of game data the app references
/// exposes a `weight`. Its *meaning* is intentionally host-defined — it can drive
/// build scoring, NPC auto-generation budgets, recommendation ranking, or
/// search relevance. It defaults to `1.0` (neutral) so it never changes behavior
/// until something assigns it meaning.
protocol Weighted {
    var weight: Double { get }
}

/// A reference to a definition by `id` plus a contextual weight. Used where the
/// same thing (e.g. a metatype) is offered as a *choice* whose importance may
/// differ from one context to another (e.g. per priority rank).
///
/// `ExpressibleByStringLiteral` lets data tables keep writing `"human"` and get a
/// neutral-weight reference for free, while still allowing `WeightedID(id:,weight:)`
/// where a non-neutral weight matters.
struct WeightedID: Codable, Hashable, Weighted, ExpressibleByStringLiteral {
    var id: String
    var weight: Double

    init(id: String, weight: Double = 1.0) {
        self.id = id
        self.weight = weight
    }

    init(stringLiteral value: String) {
        self.id = value
        self.weight = 1.0
    }
}

// MARK: - Attributes

/// What broad class an attribute belongs to. Drives sheet grouping and which
/// creation budget pays for it.
enum AttributeKind: String, Codable, Hashable, CaseIterable {
    case physical   // e.g. Body, Quickness, Strength
    case mental     // e.g. Charisma, Intelligence, Willpower
    case special    // e.g. Essence, Magic, Reaction — not bought with attribute points
}

/// Definition of a single attribute in an edition. Pure data: the value a
/// character stores is just an `Int` keyed by `id`.
struct AttributeDefinition: Identifiable, Codable, Hashable, Weighted {
    let id: String            // stable key, e.g. "body"
    let abbreviation: String  // e.g. "BOD"
    let name: String          // e.g. "Body"
    let kind: AttributeKind
    let minimum: Int          // natural floor before racial mods (usually 1)
    let baseMaximum: Int      // unmodified racial maximum for a baseline metatype
    let isDerived: Bool       // true → computed by the ruleset, not bought
    let order: Int            // display order within its group
    /// Plain-language explanation of what this attribute governs, so a player
    /// without the rulebook understands the choice.
    var summary: String = ""
    /// Host-defined tunable weight (see `Weighted`). Neutral by default.
    var weight: Double = 1.0
}

// MARK: - Metatypes (Race)

/// A playable metatype/race and its attribute effects.
struct MetatypeDefinition: Identifiable, Codable, Hashable, Weighted {
    let id: String                            // "human", "dwarf", …
    let name: String
    /// Modifier applied to both the starting value and the racial maximum of an
    /// attribute (keyed by `AttributeDefinition.id`).
    let attributeModifiers: [String: Int]
    /// Special qualities (vision, resistances, reach, …) shown on the sheet.
    let qualities: [String]
    /// Minimum creation priority rank required to play this metatype, if any.
    let minimumRacePriority: PriorityRank?
    /// One-line description of the metatype's flavor/role.
    var summary: String = ""
    /// What picking this metatype means in play — the trade-offs and costs, so a
    /// bookless player can weigh it.
    var ramifications: String = ""
    /// Host-defined tunable weight (see `Weighted`). Neutral by default.
    var weight: Double = 1.0
}

// MARK: - Skills

/// Grouping of skills (Combat, Magic, Physical, Social, Technical, Vehicle …).
struct SkillCategory: Identifiable, Codable, Hashable, Weighted {
    let id: String
    let name: String
    let order: Int
    /// What this family of skills covers, in plain language.
    var summary: String = ""
    /// Host-defined tunable weight (see `Weighted`). Neutral by default.
    var weight: Double = 1.0
}

/// The kind of attribute a skill is linked to / tested against.
enum SkillType: String, Codable, Hashable, CaseIterable {
    case active
    case knowledge
    case language
}

/// Definition of a skill available in an edition.
struct SkillDefinition: Identifiable, Codable, Hashable, Weighted {
    let id: String              // "firearms"
    let name: String            // "Firearms"
    let categoryID: String      // SkillCategory.id
    let linkedAttributeID: String?  // attribute the skill defaults to / tests with
    let type: SkillType
    /// Whether the skill commonly carries specializations (concentrations).
    let allowsSpecialization: Bool
    /// What the skill actually does — shown next to the choice so a player never
    /// needs the rulebook to know what they're buying.
    var summary: String = ""
    /// Host-defined tunable weight (see `Weighted`). Neutral by default.
    var weight: Double = 1.0
}

// MARK: - Magic

/// A way of being Awakened (or not) in an edition.
struct MagicTypeDefinition: Identifiable, Codable, Hashable, Weighted {
    let id: String              // "mundane", "full-magician", "physical-adept", …
    let name: String
    let isAwakened: Bool        // false for mundane
    let canCastSpells: Bool
    let minimumMagicPriority: PriorityRank?
    let notes: String?
    /// What choosing this path means in play — trade-offs and consequences.
    var ramifications: String = ""
    /// Host-defined tunable weight (see `Weighted`). Neutral by default.
    var weight: Double = 1.0
}

// MARK: - Priority system (creation)

/// The five categories of the classic Shadowrun priority table.
enum PriorityCategory: String, Codable, Hashable, CaseIterable, Identifiable {
    case metatype
    case magic
    case attributes
    case skills
    case resources

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .metatype:   return "Metatype"
        case .magic:      return "Magic"
        case .attributes: return "Attributes"
        case .skills:     return "Skills"
        case .resources:  return "Resources"
        }
    }
}

/// A priority rank A (best) … E (worst). Each may be assigned to exactly one
/// category during creation.
enum PriorityRank: String, Codable, Hashable, CaseIterable, Comparable, Identifiable {
    case a = "A", b = "B", c = "C", d = "D", e = "E"

    var id: String { rawValue }

    /// Rank order where A is the *highest* priority.
    private var weight: Int {
        switch self {
        case .a: return 5
        case .b: return 4
        case .c: return 3
        case .d: return 2
        case .e: return 1
        }
    }

    /// `<` means *lower priority* (E < A).
    static func < (lhs: PriorityRank, rhs: PriorityRank) -> Bool {
        lhs.weight < rhs.weight
    }

    /// True if `self` meets or exceeds `requirement` (A satisfies a B minimum).
    func satisfies(_ requirement: PriorityRank) -> Bool {
        weight >= requirement.weight
    }
}

/// The numbers a single priority rank yields in each category. A given edition's
/// table is `[PriorityRank: PriorityRow]`. Fields are optional because a rank
/// may grant nothing in a category (e.g. metatype availability is expressed as a
/// list of metatype IDs rather than a number).
struct PriorityRow: Codable, Hashable, Weighted {
    /// Metatypes unlocked at this rank for the Metatype category (each a weighted
    /// choice — string literals give a neutral weight).
    var metatypeChoices: [WeightedID] = []
    /// Magic types unlocked at this rank for the Magic category.
    var magicChoices: [WeightedID] = []
    /// Free attribute points granted when this rank is on Attributes.
    var attributePoints: Int? = nil
    /// Free skill points granted when this rank is on Skills.
    var skillPoints: Int? = nil
    /// Starting nuyen granted when this rank is on Resources.
    var resources: Int? = nil
    /// Host-defined tunable weight for this rank/row (see `Weighted`).
    var weight: Double = 1.0
}

/// The full priority table for an edition.
struct PriorityTable: Codable, Hashable {
    var rows: [PriorityRank: PriorityRow]

    func row(_ rank: PriorityRank) -> PriorityRow {
        rows[rank] ?? PriorityRow()
    }
}

// MARK: - Derived values & condition monitors

/// A read-only stat the ruleset computes from a character (Reaction, dice pools,
/// carrying capacity, …). Shown on the sheet but never stored.
struct DerivedValue: Identifiable, Hashable {
    let id: String
    let name: String
    let value: String   // formatted for display ("5", "6M", "1.2")
    let detail: String? // optional explanation/formula
}

/// A damage track (Physical / Stun in Shadowrun). The ruleset describes it; the
/// character stores how many boxes are currently filled.
struct ConditionMonitor: Identifiable, Hashable {
    let id: String
    let name: String        // "Physical", "Stun"
    let totalBoxes: Int
    let filledBoxes: Int
    /// Filled-box threshold → target-number modifier (Shadowrun wounds raise the
    /// TN). E.g. [1: 1, 3: 2, 6: 3] = Light/Moderate/Serious.
    let penaltyThresholds: [Int: Int]
    /// Optional names for the wound stages, keyed by the same thresholds.
    var stageNames: [Int: String] = [:]

    /// The modifier from the *deepest* wound stage currently reached.
    var currentPenalty: Int {
        penaltyThresholds
            .filter { filledBoxes >= $0.key }
            .max(by: { $0.key < $1.key })?
            .value ?? 0
    }

    /// The name of the deepest wound stage currently reached, if any.
    var currentStageName: String? {
        guard let deepest = penaltyThresholds
            .filter({ filledBoxes >= $0.key })
            .max(by: { $0.key < $1.key })?.key
        else { return nil }
        return stageNames[deepest]
    }
}

// MARK: - Validation

enum ValidationSeverity: String, Codable, Hashable {
    case error      // blocks completion
    case warning    // allowed, but flagged
    case info
}

/// A single problem (or note) found while validating a character.
struct ValidationIssue: Identifiable, Hashable {
    let id = UUID()
    let severity: ValidationSeverity
    let message: String
    /// Which creation step this issue belongs to, when known.
    let stepID: String?
}

// MARK: - Creation flow

/// One step in an edition's character-creation wizard. The wizard is generated
/// from this list so different editions can present different flows.
struct CreationStepDescriptor: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
}

/// The point budgets a character has to spend, derived from chosen priorities.
struct CreationBudget: Hashable {
    var attributePoints: Int
    var skillPoints: Int
    var resources: Int
    var availableMetatypes: [String]
    var availableMagicTypes: [String]
}
