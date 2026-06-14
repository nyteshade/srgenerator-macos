import Foundation

/// Built-in rulebook seed for SR1e.
///
/// These passages are written in our own words and describe game *mechanics*
/// (which are facts/systems, not the rulebook's copyrightable expression). They
/// give the rulebook search useful answers out of the box; the user can import
/// the actual core rulebook text to add the full, authoritative content.
///
/// Several entries are generated directly from the ruleset's own data tables so
/// the seed always matches the engine.
extension SR1eRuleset {
    func rulebookSeed() -> [RulebookSeedEntry] {
        var entries: [RulebookSeedEntry] = []

        // Core concepts (authored summaries).
        entries.append(.init(
            title: "Attributes Overview",
            text: "Shadowrun characters have six primary attributes: Body, Quickness, Strength, Charisma, Intelligence, and Willpower. Physical attributes (Body, Quickness, Strength) govern the body; mental attributes (Charisma, Intelligence, Willpower) govern the mind. Starting characters typically buy these from 1 up to a racial maximum of 6 using attribute points determined by their Attributes priority.",
            category: "attributes"))

        entries.append(.init(
            title: "Special Attributes: Essence, Magic, Reaction",
            text: "Essence starts at 6 and is reduced by cyberware and bioware; it represents the integrity of body and soul. Magic measures magical power and equals the character's Essence for the Awakened; mundane characters have no Magic. Reaction is a derived attribute equal to the average of Quickness and Intelligence, rounded down, and sets the baseline for Initiative.",
            category: "attributes"))

        entries.append(.init(
            title: "Reaction and Initiative",
            text: "Reaction equals (Quickness + Intelligence) divided by 2, rounded down. Initiative each Combat Turn equals Reaction plus one six-sided die (1D6). Wired reflexes and other augmentations add additional Initiative dice. Higher Initiative acts earlier and may grant extra actions.",
            category: "combat"))

        entries.append(.init(
            title: "Combat Pool",
            text: "The Combat Pool is a set of dice you can allocate to attack and defense tests during a Combat Turn. It equals (Quickness + Intelligence + Willpower) divided by 2, rounded down. The pool refreshes each Combat Turn and is split among your offensive and defensive rolls.",
            category: "combat"))

        entries.append(.init(
            title: "Condition Monitor and Damage",
            text: "Each character tracks Physical and Stun damage on a 10-box Condition Monitor. Damage is staged into wound levels: Light, Moderate, Serious, and Deadly. Heavier wounds raise the target numbers for your actions. Stun damage that overflows becomes Physical damage; filling the Physical track means the character is down.",
            category: "combat"))

        entries.append(.init(
            title: "Character Creation: Priority System",
            text: "Build a starting character by assigning priorities A through E, one each, across five categories: Metatype, Magic, Attributes, Skills, and Resources. A higher priority (A is best) yields a better metatype selection, magical ability, more attribute points, more skill points, or more starting nuyen. Each rank may be used only once.",
            category: "creation"))

        entries.append(.init(
            title: "Skills",
            text: "Skills represent learned abilities and are rated from 1 upward. Active skills are tested by rolling a number of six-sided dice equal to the skill rating against a target number set by the gamemaster. Many skills support a specialization (concentration) that improves rolls in a narrow area. Skill points from the Skills priority are spent during creation.",
            category: "skills"))

        entries.append(.init(
            title: "Magic: Magicians and Adepts",
            text: "Awakened characters channel mana. Full Magicians cast spells using the Sorcery skill and summon spirits using Conjuring; their effectiveness scales with the Magic attribute and a spell's Force. Physical Adepts instead invest magic into enhanced physical capabilities rather than spellcasting. Mundane characters cannot use magic. Cyberware that lowers Essence also lowers Magic.",
            category: "magic"))

        entries.append(.init(
            title: "Cyberware and Essence Cost",
            text: "Cyberware enhances a character but costs Essence. As Essence drops below 6, an Awakened character's Magic drops with it. Track each implant's Essence cost and nuyen cost; total Essence lost is subtracted from the starting Essence of 6 to give current Essence.",
            category: "gear"))

        entries.append(.init(
            title: "Resources and Nuyen",
            text: "Starting nuyen comes from the Resources priority and pays for gear, weapons, armor, cyberware, vehicles, and lifestyle. Spend within your budget during creation; leftover nuyen becomes your character's starting cash.",
            category: "gear"))

        // Generated from data tables so the seed matches the engine.
        for metatype in metatypes {
            let mods = metatype.attributeModifiers
                .sorted { $0.key < $1.key }
                .map { key, value in "\(attribute(key)?.name ?? key) \(value >= 0 ? "+" : "")\(value)" }
            let modText = mods.isEmpty ? "no attribute modifiers" : mods.joined(separator: ", ")
            let qualities = metatype.qualities.isEmpty ? "" : " Special qualities: \(metatype.qualities.joined(separator: ", "))."
            entries.append(.init(
                title: "Metatype: \(metatype.name)",
                text: "\(metatype.name) characters in Shadowrun First Edition have \(modText).\(qualities)",
                category: "metatype"))
        }

        for rank in PriorityRank.allCases {
            let row = priorityTable.row(rank)
            let metas = row.metatypeChoices.compactMap { metatype($0.id)?.name }.joined(separator: ", ")
            let magics = row.magicChoices.compactMap { magicType($0.id)?.name }.joined(separator: ", ")
            entries.append(.init(
                title: "Priority \(rank.rawValue)",
                text: "At priority \(rank.rawValue): metatypes available — \(metas.isEmpty ? "—" : metas); magic — \(magics.isEmpty ? "—" : magics); \(row.attributePoints ?? 0) attribute points; \(row.skillPoints ?? 0) skill points; \((row.resources ?? 0).formatted())¥ resources.",
                category: "creation"))
        }

        return entries
    }
}
