import Foundation

/// Shadowrun, First Edition (1989) ruleset.
///
/// This is the first concrete `Ruleset`. It supplies the edition's definition
/// tables and the pure functions that interpret a `Character` against them.
///
/// Accuracy note: the *formulas* (Reaction, Combat Pool, condition monitor,
/// Essence/Magic interaction) match the published SR1e rules. The *tabular data*
/// marked `PROVISIONAL` below — metatype attribute modifiers, the priority
/// table, and skill links — are encoded as best-known values and are intended to
/// be reconciled against the embedded SR1e core rulebook via `RulebookStore`
/// once that layer is wired in. They live in one place precisely so a single
/// correction updates the whole engine.
struct SR1eRuleset: Ruleset {
    let editionID: EditionID = .shadowrun1e
    let displayName = "Shadowrun, First Edition"
    let shortName = "SR1e"

    // MARK: Attribute IDs (stable keys used everywhere)

    enum Attr {
        static let body = "body"
        static let quickness = "quickness"
        static let strength = "strength"
        static let charisma = "charisma"
        static let intelligence = "intelligence"
        static let willpower = "willpower"
        static let essence = "essence"
        static let magic = "magic"
        static let reaction = "reaction"
    }

    // MARK: Attributes

    let attributes: [AttributeDefinition] = [
        .init(id: Attr.body,         abbreviation: "BOD", name: "Body",         kind: .physical, minimum: 1, baseMaximum: 6, isDerived: false, order: 0,
              summary: "Physical toughness. Resists damage, disease, and toxins, and sets how much harm you can soak and heal."),
        .init(id: Attr.quickness,    abbreviation: "QUI", name: "Quickness",    kind: .physical, minimum: 1, baseMaximum: 6, isDerived: false, order: 1,
              summary: "Agility and speed. Feeds Reaction and Initiative, and underpins ranged attacks, dodging, and physical finesse."),
        .init(id: Attr.strength,     abbreviation: "STR", name: "Strength",     kind: .physical, minimum: 1, baseMaximum: 6, isDerived: false, order: 2,
              summary: "Raw muscle. Drives melee damage, lifting, climbing, and athletic feats."),
        .init(id: Attr.charisma,     abbreviation: "CHA", name: "Charisma",     kind: .mental,   minimum: 1, baseMaximum: 6, isDerived: false, order: 3,
              summary: "Force of personality and presence. Powers social skills and, for shamans, magical strength."),
        .init(id: Attr.intelligence, abbreviation: "INT", name: "Intelligence", kind: .mental,   minimum: 1, baseMaximum: 6, isDerived: false, order: 4,
              summary: "Wits and perception. Feeds Reaction and Initiative, and underpins perception and most technical skills."),
        .init(id: Attr.willpower,    abbreviation: "WIL", name: "Willpower",    kind: .mental,   minimum: 1, baseMaximum: 6, isDerived: false, order: 5,
              summary: "Mental resolve. Resists stun, fear, and hostile magic, and sustains spellcasting."),
        // Special attributes — not bought with attribute points.
        .init(id: Attr.essence,      abbreviation: "ESS", name: "Essence",      kind: .special,  minimum: 0, baseMaximum: 6, isDerived: true,  order: 6,
              summary: "Your wholeness of body and soul, starting at 6. Cyberware and bioware erode it; reaching 0 is fatal."),
        .init(id: Attr.magic,        abbreviation: "MAG", name: "Magic",        kind: .special,  minimum: 0, baseMaximum: 6, isDerived: true,  order: 7,
              summary: "Magical power, equal to Essence for the Awakened. Falls as Essence is lost; 0 means mundane."),
        .init(id: Attr.reaction,     abbreviation: "REA", name: "Reaction",     kind: .special,  minimum: 1, baseMaximum: 6, isDerived: true,  order: 8,
              summary: "How fast you act. Sets your Initiative; equals (Quickness + Intelligence) ÷ 2, rounded down."),
    ]

    // MARK: Metatypes — PROVISIONAL data, verify against SR1e corebook

    let metatypes: [MetatypeDefinition] = [
        .init(id: "human", name: "Human",
              attributeModifiers: [:],
              qualities: [],
              minimumRacePriority: nil,
              summary: "The unaltered baseline of the Sixth World.",
              ramifications: "No bonuses, but no penalties or prejudice either — and available at any Metatype priority, even E. That frees your other priorities for Magic, Attributes, Skills, or Resources, making humans the most flexible (and cheapest) choice."),
        .init(id: "dwarf", name: "Dwarf",
              attributeModifiers: [Attr.body: 1, Attr.strength: 2, Attr.willpower: 1],
              qualities: ["Thermographic vision", "+2 dice to resist disease & toxins", "Reduced movement"],
              minimumRacePriority: .c,
              summary: "Short, stocky, and remarkably hard to kill.",
              ramifications: "Extra Body, Strength, and Willpower plus toxin/disease resistance and thermographic vision make dwarves durable and dependable. The cost: they move more slowly and require a mid-tier Metatype priority, so you spend points to be one."),
        .init(id: "elf", name: "Elf",
              attributeModifiers: [Attr.quickness: 1, Attr.charisma: 2],
              qualities: ["Low-light vision"],
              minimumRacePriority: .c,
              summary: "Graceful, charismatic, and long-lived.",
              ramifications: "High Quickness and Charisma with low-light vision make elves superb faces and gunslingers. They pay a Metatype priority for it, and their social edge can read as aloof to some."),
        .init(id: "ork", name: "Ork",
              attributeModifiers: [Attr.body: 3, Attr.strength: 2, Attr.charisma: -1, Attr.intelligence: -1],
              qualities: ["Low-light vision"],
              minimumRacePriority: .c,
              summary: "Big, brawny, and quick to come of age.",
              ramifications: "A lot of cheap combat power — strong Body and Strength with low-light vision — at the price of reduced Charisma and Intelligence, plus the heavy social prejudice orks face across the Sixth World."),
        .init(id: "troll", name: "Troll",
              attributeModifiers: [Attr.body: 5, Attr.strength: 4, Attr.quickness: -1, Attr.intelligence: -2, Attr.charisma: -2],
              qualities: ["Thermographic vision", "+1 Reach", "+1 Dermal armor"],
              minimumRacePriority: .a,
              summary: "Towering, immensely strong, and armored in their own hide.",
              ramifications: "Unmatched Body and Strength, natural dermal armor, and +1 reach make trolls terrifying in melee and able to soak punishment. In exchange they take steep penalties to Quickness, Intelligence, and Charisma, demand the top Metatype priority, face the worst prejudice, and pay more for custom gear and clothing."),
    ]

    // MARK: Skill categories

    let skillCategories: [SkillCategory] = [
        .init(id: "combat",    name: "Combat",    order: 0, summary: "Fighting — melee, firearms, and heavy weapons."),
        .init(id: "magical",   name: "Magical",   order: 1, summary: "The Awakened arts: spellcasting and conjuring."),
        .init(id: "physical",  name: "Physical",  order: 2, summary: "Bodily prowess: athletics and stealth."),
        .init(id: "social",    name: "Social",    order: 3, summary: "Dealing with people: talking, charming, coercing."),
        .init(id: "technical", name: "Technical", order: 4, summary: "Tools and tech: medicine, computers, B&E."),
        .init(id: "vehicle",   name: "Vehicle",   order: 5, summary: "Piloting and driving ground, air, and water craft."),
    ]

    // MARK: Skills — representative SR1e active-skill list

    let skills: [SkillDefinition] = [
        // Combat
        .init(id: "armed-combat",      name: "Armed Combat",      categoryID: "combat",    linkedAttributeID: Attr.strength,     type: .active, allowsSpecialization: true,
              summary: "Melee fighting with weapons — blades, clubs, staves, and the like."),
        .init(id: "unarmed-combat",    name: "Unarmed Combat",    categoryID: "combat",    linkedAttributeID: Attr.strength,     type: .active, allowsSpecialization: true,
              summary: "Hand-to-hand fighting: punches, kicks, grapples, and martial arts."),
        .init(id: "firearms",          name: "Firearms",          categoryID: "combat",    linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Pistols, rifles, and SMGs — the runner's everyday arsenal."),
        .init(id: "gunnery",           name: "Gunnery",           categoryID: "combat",    linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Firing vehicle- and turret-mounted weapons."),
        .init(id: "heavy-weapons",     name: "Heavy Weapons",     categoryID: "combat",    linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Machine guns, grenade and missile launchers, and other heavy ordnance."),
        .init(id: "projectile-weapons",name: "Projectile Weapons",categoryID: "combat",    linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Bows and crossbows — silent ranged attacks."),
        .init(id: "throwing-weapons",  name: "Throwing Weapons",  categoryID: "combat",    linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Thrown blades, shuriken, and grenades."),
        // Magical
        .init(id: "sorcery",           name: "Sorcery",           categoryID: "magical",   linkedAttributeID: nil,               type: .active, allowsSpecialization: true,
              summary: "Casting, sustaining, and resisting spells — the core magician skill."),
        .init(id: "conjuring",         name: "Conjuring",         categoryID: "magical",   linkedAttributeID: nil,               type: .active, allowsSpecialization: true,
              summary: "Summoning, binding, and banishing spirits and elementals."),
        // Physical
        .init(id: "athletics",         name: "Athletics",         categoryID: "physical",  linkedAttributeID: Attr.strength,     type: .active, allowsSpecialization: true,
              summary: "Running, climbing, jumping, and swimming."),
        .init(id: "stealth",           name: "Stealth",           categoryID: "physical",  linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Moving unseen and unheard — sneaking, hiding, and shadowing."),
        // Social
        .init(id: "etiquette",         name: "Etiquette",         categoryID: "social",    linkedAttributeID: Attr.charisma,     type: .active, allowsSpecialization: true,
              summary: "Knowing the right manners for a setting, from corp galas to gang turf."),
        .init(id: "negotiation",       name: "Negotiation",       categoryID: "social",    linkedAttributeID: Attr.charisma,     type: .active, allowsSpecialization: true,
              summary: "Bargaining, persuading, and haggling over pay and terms."),
        .init(id: "intimidation",      name: "Intimidation",      categoryID: "social",    linkedAttributeID: Attr.charisma,     type: .active, allowsSpecialization: true,
              summary: "Bending others to your will through threats or sheer presence."),
        .init(id: "leadership",        name: "Leadership",        categoryID: "social",    linkedAttributeID: Attr.charisma,     type: .active, allowsSpecialization: true,
              summary: "Directing and inspiring others to follow your lead."),
        // Technical
        .init(id: "biotech",           name: "Biotech",           categoryID: "technical", linkedAttributeID: Attr.intelligence, type: .active, allowsSpecialization: true,
              summary: "First aid and medicine — stabilizing, treating, and healing the wounded."),
        .init(id: "computer",          name: "Computer",          categoryID: "technical", linkedAttributeID: Attr.intelligence, type: .active, allowsSpecialization: true,
              summary: "Operating computers and running the Matrix as a decker."),
        .init(id: "electronics",       name: "Electronics",       categoryID: "technical", linkedAttributeID: Attr.intelligence, type: .active, allowsSpecialization: true,
              summary: "Building, repairing, and bypassing electronic devices and security."),
        .init(id: "demolitions",       name: "Demolitions",       categoryID: "technical", linkedAttributeID: Attr.intelligence, type: .active, allowsSpecialization: true,
              summary: "Placing and defusing explosives safely and to effect."),
        .init(id: "lockpicking",       name: "Lockpicking",       categoryID: "technical", linkedAttributeID: Attr.quickness,    type: .active, allowsSpecialization: true,
              summary: "Defeating mechanical locks and maglocks."),
        // Vehicle
        .init(id: "car",               name: "Car",               categoryID: "vehicle",   linkedAttributeID: Attr.reaction,     type: .active, allowsSpecialization: true,
              summary: "Driving cars and other ground vehicles, including in a chase."),
        .init(id: "bike",              name: "Bike",              categoryID: "vehicle",   linkedAttributeID: Attr.reaction,     type: .active, allowsSpecialization: true,
              summary: "Riding motorcycles and bikes."),
        .init(id: "rotorcraft",        name: "Rotorcraft",        categoryID: "vehicle",   linkedAttributeID: Attr.reaction,     type: .active, allowsSpecialization: true,
              summary: "Piloting helicopters and rotor-drones."),
    ]

    // MARK: Magic types

    let magicTypes: [MagicTypeDefinition] = [
        .init(id: "mundane",        name: "Mundane",         isAwakened: false, canCastSpells: false, minimumMagicPriority: nil, notes: "Not Awakened. No Magic attribute.",
              ramifications: "Cannot learn spells, summon spirits, or use adept powers — but every point of Essence is free for cyberware, so mundanes make the deadliest cyber-augmented street samurai. Costs the lowest Magic priority, freeing points elsewhere."),
        .init(id: "full-magician",  name: "Full Magician",   isAwakened: true,  canCastSpells: true,  minimumMagicPriority: .a,  notes: "Casts spells and conjures spirits. Magic = Essence.",
              ramifications: "The most versatile path: casts spells (Sorcery) and summons spirits (Conjuring), with power scaling on the Magic attribute and a spell's Force. It demands the top Magic priority, and every point of Essence lost to cyberware permanently lowers Magic — so magicians stay mostly un-augmented."),
        .init(id: "physical-adept", name: "Physical Adept",  isAwakened: true,  canCastSpells: false, minimumMagicPriority: .b,  notes: "Channels magic into physical abilities.",
              ramifications: "Turns magic inward for superhuman speed, strength, and reflexes instead of spellcasting. Cheaper Magic priority than a full magician, but no spells or spirits — and like all Awakened, an adept loses Magic as Essence drops, so cyberware is costly."),
    ]

    // MARK: Priority table — PROVISIONAL data, verify against SR1e corebook

    var priorityTable: PriorityTable {
        PriorityTable(rows: [
            .a: PriorityRow(metatypeChoices: ["human", "dwarf", "elf", "ork", "troll"],
                            magicChoices: ["full-magician", "physical-adept", "mundane"],
                            attributePoints: 30, skillPoints: 50, resources: 1_000_000),
            .b: PriorityRow(metatypeChoices: ["human", "dwarf", "elf", "ork", "troll"],
                            magicChoices: ["physical-adept", "mundane"],
                            attributePoints: 27, skillPoints: 40, resources: 400_000),
            .c: PriorityRow(metatypeChoices: ["human", "dwarf", "elf", "ork"],
                            magicChoices: ["mundane"],
                            attributePoints: 24, skillPoints: 34, resources: 90_000),
            .d: PriorityRow(metatypeChoices: ["human", "elf"],
                            magicChoices: ["mundane"],
                            attributePoints: 21, skillPoints: 30, resources: 20_000),
            .e: PriorityRow(metatypeChoices: ["human"],
                            magicChoices: ["mundane"],
                            attributePoints: 18, skillPoints: 27, resources: 5_000),
        ])
    }

    // MARK: Creation steps (drives the wizard)

    let creationSteps: [CreationStepDescriptor] = [
        .init(id: "priorities", title: "Priorities", subtitle: "Assign A–E across the five categories", systemImage: "list.number"),
        .init(id: "metatype",   title: "Metatype",   subtitle: "Choose your character's metatype",     systemImage: "person.fill"),
        .init(id: "magic",      title: "Magic",      subtitle: "Awakened or mundane",                   systemImage: "sparkles"),
        .init(id: "attributes", title: "Attributes", subtitle: "Spend your attribute points",           systemImage: "chart.bar.fill"),
        .init(id: "skills",     title: "Skills",     subtitle: "Spend your skill points",               systemImage: "figure.run"),
        .init(id: "resources",  title: "Resources",  subtitle: "Spend nuyen on gear & cyberware",       systemImage: "dollarsign.circle"),
        .init(id: "identity",   title: "Identity",   subtitle: "Name and personal details",             systemImage: "person.text.rectangle"),
        .init(id: "review",     title: "Review",     subtitle: "Confirm and finish",                    systemImage: "checkmark.seal"),
    ]

    // MARK: Construction

    func makeBlankCharacter(name: String, role: CharacterRole) -> Character {
        var character = Character()
        character.editionID = editionID
        character.name = name
        character.role = role
        character.metatypeID = "human"
        character.magicTypeID = "mundane"
        // Seed all primary attributes at their minimum.
        for attribute in attributes where !attribute.isDerived {
            character.attributeBase[attribute.id] = attribute.minimum
        }
        character.creation.currentStepID = creationSteps.first?.id
        return character
    }
}
