import Foundation

/// Whether a character is a player character or a non-player character. Every
/// character carries this so a single store/sheet handles both.
enum CharacterRole: String, Codable, Hashable, CaseIterable, Identifiable {
    case pc
    case npc

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pc:  return "Player Character"
        case .npc: return "Non-Player Character"
        }
    }

    var shortLabel: String {
        switch self {
        case .pc:  return "PC"
        case .npc: return "NPC"
        }
    }
}

// MARK: - Sub-records

/// A skill a character actually has, with rating and optional specialization.
struct SkillEntry: Identifiable, Codable, Hashable, Weighted {
    var id: UUID = UUID()
    var skillID: String          // SkillDefinition.id
    var rating: Int
    var specialization: String?  // concentration name, if any
    var specializationRating: Int?
    /// Host-defined tunable weight for this chosen skill (see `Weighted`).
    var weight: Double = 1.0
}

/// One priority assignment made during creation (category ⇒ rank). Stored as a
/// list rather than a dictionary so the JSON stays clean and order is stable.
struct PriorityAssignment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var category: PriorityCategory
    var rank: PriorityRank
}

/// A piece of mundane gear / equipment.
struct GearEntry: Identifiable, Codable, Hashable, Weighted {
    var id: UUID = UUID()
    var name: String
    var quantity: Int = 1
    var cost: Int = 0
    var notes: String?
    /// Optional link back to the rulebook entry this came from (see RulebookStore).
    var rulebookRef: String?
    /// Host-defined tunable weight for this item (see `Weighted`).
    var weight: Double = 1.0
}

/// A piece of cyberware/bioware with an Essence cost.
struct CyberwareEntry: Identifiable, Codable, Hashable, Weighted {
    var id: UUID = UUID()
    var name: String
    var essenceCost: Double = 0
    var cost: Int = 0
    var rating: Int?
    var notes: String?
    var rulebookRef: String?
    /// Host-defined tunable weight for this implant (see `Weighted`).
    var weight: Double = 1.0
}

/// A spell known by an Awakened character.
struct SpellEntry: Identifiable, Codable, Hashable, Weighted {
    var id: UUID = UUID()
    var name: String
    var category: String?    // Combat, Detection, Health, Illusion, Manipulation
    var force: Int = 1
    var notes: String?
    var rulebookRef: String?
    /// Host-defined tunable weight for this spell (see `Weighted`).
    var weight: Double = 1.0
}

/// A contact in the character's network.
struct ContactEntry: Identifiable, Codable, Hashable, Weighted {
    var id: UUID = UUID()
    var name: String
    var archetype: String?   // "Fixer", "Street Doc", …
    var level: Int = 1       // 1 = contact, 2 = buddy, …
    var notes: String?
    /// Host-defined tunable weight for this contact (see `Weighted`).
    var weight: Double = 1.0
}

/// Current damage on the two tracks, as filled boxes.
struct DamageState: Codable, Hashable {
    var physicalFilled: Int = 0
    var stunFilled: Int = 0
}

/// Karma / good-karma pool tracking.
struct KarmaState: Codable, Hashable {
    var pool: Int = 0
    var goodKarma: Int = 0
    var totalEarned: Int = 0
}

/// Free-form identity/bookkeeping fields that aren't mechanical.
struct CharacterProfile: Codable, Hashable {
    var streetName: String?       // handle / alias
    var playerName: String?
    var gender: String?
    var age: String?
    var height: String?
    var weight: String?
    var description: String?
    var notes: String?
}

/// Tracks where a character is in the creation flow.
struct CreationState: Codable, Hashable {
    /// `false` once creation is finished and the character is "locked" to play.
    var isComplete: Bool = false
    /// Step IDs the user has visited/confirmed.
    var completedStepIDs: [String] = []
    /// The step the wizard should resume on.
    var currentStepID: String?
}

// MARK: - Character

/// A version-portable character document.
///
/// This type is deliberately edition-agnostic: mechanical values are stored in
/// string-keyed collections (keyed by the resolved `Ruleset`'s definition IDs)
/// rather than as fixed properties. The matching `Ruleset` interprets them. That
/// is what lets one model, one store, and one sheet serve every edition.
struct Character: Identifiable, Codable, Hashable {
    /// Bumped when the on-disk shape changes; lets the loader migrate old files.
    static let currentSchemaVersion = 1

    var id: UUID = UUID()
    var schemaVersion: Int = Character.currentSchemaVersion

    // Which ruleset interprets this character.
    var editionID: EditionID = .shadowrun1e

    // Campaign membership & role.
    var role: CharacterRole = .pc
    var campaignID: UUID?

    // Identity
    var name: String = ""
    var profile: CharacterProfile = CharacterProfile()

    // Selections
    var metatypeID: String?
    var magicTypeID: String?
    var priorities: [PriorityAssignment] = []

    // Mechanics (keys are Ruleset definition IDs)
    /// Base attribute values as bought, *before* racial modifiers.
    var attributeBase: [String: Int] = [:]
    var skills: [SkillEntry] = []
    var spells: [SpellEntry] = []
    var gear: [GearEntry] = []
    var cyberware: [CyberwareEntry] = []
    var contacts: [ContactEntry] = []

    // Pools & resources
    var nuyen: Int = 0
    var karma: KarmaState = KarmaState()
    var damage: DamageState = DamageState()

    // Flow
    var creation: CreationState = CreationState()

    // Bookkeeping
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

// MARK: - Convenience

extension Character {
    /// The ruleset that interprets this character.
    var ruleset: any Ruleset { RulesetRegistry.shared.ruleset(for: self) }

    /// Priority rank assigned to a category, if any.
    func rank(for category: PriorityCategory) -> PriorityRank? {
        priorities.first { $0.category == category }?.rank
    }

    /// Set/replace the priority assignment for a category.
    mutating func assignPriority(_ rank: PriorityRank, to category: PriorityCategory) {
        priorities.removeAll { $0.category == category }
        priorities.append(PriorityAssignment(category: category, rank: rank))
    }

    /// Base (pre-racial) value bought for an attribute.
    func baseAttribute(_ id: String) -> Int {
        attributeBase[id] ?? 0
    }

    var totalGearCost: Int {
        gear.reduce(0) { $0 + $1.cost * max(1, $1.quantity) }
            + cyberware.reduce(0) { $0 + $1.cost }
    }

    /// A short subtitle for lists: "Human Street Samurai · PC".
    func listSubtitle(using ruleset: any Ruleset) -> String {
        let metatype = ruleset.metatype(metatypeID)?.name
        let magic = ruleset.magicType(magicTypeID).flatMap { $0.isAwakened ? $0.name : nil }
        let bits = [metatype, magic, role.shortLabel].compactMap { $0 }
        return bits.joined(separator: " · ")
    }
}
