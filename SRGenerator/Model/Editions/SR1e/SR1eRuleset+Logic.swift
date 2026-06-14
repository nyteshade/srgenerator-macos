import Foundation

/// Interpretation of a `Character` against the SR1e tables: effective/derived
/// attributes, condition monitors, the creation budget, and validation. Kept
/// separate from the data tables in `SR1eRuleset` for readability.
extension SR1eRuleset {

    // MARK: - Attribute resolution

    func racialMaximum(_ attributeID: String, for character: Character) -> Int {
        guard let def = attribute(attributeID) else { return 0 }
        let mod = metatype(character.metatypeID)?.attributeModifiers[attributeID] ?? 0
        return def.baseMaximum + max(0, mod)
    }

    func effectiveAttribute(_ attributeID: String, for character: Character) -> Int {
        switch attributeID {
        case Attr.reaction: return reaction(for: character)
        case Attr.essence:  return Int(essence(for: character).rounded(.down))
        case Attr.magic:    return magic(for: character)
        default:
            guard let def = attribute(attributeID) else { return 0 }
            let base = character.baseAttribute(attributeID)
            let mod = metatype(character.metatypeID)?.attributeModifiers[attributeID] ?? 0
            let racialMax = racialMaximum(attributeID, for: character)
            return min(max(def.minimum, base + mod), racialMax)
        }
    }

    // MARK: - Special / derived attributes

    /// Essence as a fraction (6.0 minus cyberware Essence cost).
    func essence(for character: Character) -> Double {
        let loss = character.cyberware.reduce(0.0) { $0 + $1.essenceCost }
        return max(0, 6.0 - loss)
    }

    /// Magic rating. Mundane characters have 0. Awakened characters lose Magic as
    /// Essence drops below 6 (one point of Magic per full point of Essence lost).
    func magic(for character: Character) -> Int {
        guard let type = magicType(character.magicTypeID), type.isAwakened else { return 0 }
        return max(0, Int(essence(for: character).rounded(.down)))
    }

    /// Reaction = (Quickness + Intelligence) / 2, rounded down.
    func reaction(for character: Character) -> Int {
        let quickness = effectiveAttribute(Attr.quickness, for: character)
        let intelligence = effectiveAttribute(Attr.intelligence, for: character)
        return (quickness + intelligence) / 2
    }

    /// Combat Pool = (Quickness + Intelligence + Willpower) / 2, rounded down.
    func combatPool(for character: Character) -> Int {
        let q = effectiveAttribute(Attr.quickness, for: character)
        let i = effectiveAttribute(Attr.intelligence, for: character)
        let w = effectiveAttribute(Attr.willpower, for: character)
        return (q + i + w) / 2
    }

    func derivedValues(for character: Character) -> [DerivedValue] {
        let reaction = self.reaction(for: character)
        var values: [DerivedValue] = [
            .init(id: "reaction", name: "Reaction", value: "\(reaction)",
                  detail: "(Quickness + Intelligence) ÷ 2"),
            .init(id: "initiative", name: "Initiative", value: "\(reaction) + 1D6",
                  detail: "Reaction + 1D6 per Combat Turn"),
            .init(id: "combat-pool", name: "Combat Pool", value: "\(combatPool(for: character))",
                  detail: "(Quickness + Intelligence + Willpower) ÷ 2"),
            .init(id: "essence", name: "Essence",
                  value: String(format: "%.2f", essence(for: character)),
                  detail: "6.00 − cyberware Essence cost"),
        ]
        if let type = magicType(character.magicTypeID), type.isAwakened {
            values.append(.init(id: "magic", name: "Magic", value: "\(magic(for: character))",
                                detail: "Drops with Essence loss"))
        }
        return values
    }

    // MARK: - Condition monitors

    func conditionMonitors(for character: Character) -> [ConditionMonitor] {
        // Shadowrun: 10-box tracks; Light/Moderate/Serious raise the target
        // number, Deadly incapacitates.
        let thresholds = [1: 1, 3: 2, 6: 3, 10: 99]
        let stageNames = [1: "Light", 3: "Moderate", 6: "Serious", 10: "Deadly"]
        return [
            ConditionMonitor(id: "physical", name: "Physical", totalBoxes: 10,
                             filledBoxes: character.damage.physicalFilled,
                             penaltyThresholds: thresholds, stageNames: stageNames),
            ConditionMonitor(id: "stun", name: "Stun", totalBoxes: 10,
                             filledBoxes: character.damage.stunFilled,
                             penaltyThresholds: thresholds, stageNames: stageNames),
        ]
    }

    // MARK: - Creation budget

    func creationBudget(for character: Character) -> CreationBudget {
        let table = priorityTable
        let metatypeRow = character.rank(for: .metatype).map { table.row($0) }
        let magicRow = character.rank(for: .magic).map { table.row($0) }
        let attributeRow = character.rank(for: .attributes).map { table.row($0) }
        let skillRow = character.rank(for: .skills).map { table.row($0) }
        let resourceRow = character.rank(for: .resources).map { table.row($0) }

        return CreationBudget(
            attributePoints: attributeRow?.attributePoints ?? 0,
            skillPoints: skillRow?.skillPoints ?? 0,
            resources: resourceRow?.resources ?? 0,
            availableMetatypes: metatypeRow?.metatypeChoices.map(\.id) ?? ["human"],
            availableMagicTypes: magicRow?.magicChoices.map(\.id) ?? ["mundane"]
        )
    }

    /// Attribute points already spent (sum of base values above the minimum).
    func attributePointsSpent(for character: Character) -> Int {
        attributes
            .filter { !$0.isDerived }
            .reduce(0) { total, def in
                total + max(0, character.baseAttribute(def.id) - def.minimum)
            }
    }

    /// Skill points already spent (sum of skill ratings).
    func skillPointsSpent(for character: Character) -> Int {
        character.skills.reduce(0) { $0 + max(0, $1.rating) }
    }

    // MARK: - Validation

    func validate(_ character: Character) -> [ValidationIssue] {
        var issues: [ValidationIssue] = []

        // Identity
        if character.name.trimmingCharacters(in: .whitespaces).isEmpty {
            issues.append(.init(severity: .error, message: "Character needs a name.", stepID: "identity"))
        }

        // Priorities: each category assigned exactly once, ranks A–E unique.
        let assignedCategories = Set(character.priorities.map(\.category))
        if assignedCategories.count < PriorityCategory.allCases.count {
            let missing = PriorityCategory.allCases.filter { !assignedCategories.contains($0) }
            issues.append(.init(severity: .error,
                                message: "Assign a priority to: \(missing.map(\.displayName).joined(separator: ", ")).",
                                stepID: "priorities"))
        }
        let ranks = character.priorities.map(\.rank)
        if Set(ranks).count != ranks.count {
            issues.append(.init(severity: .error,
                                message: "Each priority A–E may be used only once.",
                                stepID: "priorities"))
        }

        let budget = creationBudget(for: character)

        // Metatype availability
        if let metatypeID = character.metatypeID,
           !budget.availableMetatypes.contains(metatypeID),
           character.rank(for: .metatype) != nil {
            let name = metatype(metatypeID)?.name ?? metatypeID
            issues.append(.init(severity: .error,
                                message: "\(name) isn't available at your Metatype priority.",
                                stepID: "metatype"))
        }

        // Magic availability
        if let magicID = character.magicTypeID,
           !budget.availableMagicTypes.contains(magicID),
           character.rank(for: .magic) != nil {
            let name = magicType(magicID)?.name ?? magicID
            issues.append(.init(severity: .error,
                                message: "\(name) isn't available at your Magic priority.",
                                stepID: "magic"))
        }

        // Attribute points
        let attrSpent = attributePointsSpent(for: character)
        if attrSpent > budget.attributePoints {
            issues.append(.init(severity: .error,
                                message: "Over budget by \(attrSpent - budget.attributePoints) attribute point(s).",
                                stepID: "attributes"))
        } else if attrSpent < budget.attributePoints {
            issues.append(.init(severity: .warning,
                                message: "\(budget.attributePoints - attrSpent) attribute point(s) unspent.",
                                stepID: "attributes"))
        }

        // Attribute caps
        for def in attributes where !def.isDerived {
            let value = effectiveAttribute(def.id, for: character)
            let max = racialMaximum(def.id, for: character)
            if value > max {
                issues.append(.init(severity: .error,
                                    message: "\(def.name) exceeds its racial maximum of \(max).",
                                    stepID: "attributes"))
            }
        }

        // Skill points
        let skillSpent = skillPointsSpent(for: character)
        if skillSpent > budget.skillPoints {
            issues.append(.init(severity: .error,
                                message: "Over budget by \(skillSpent - budget.skillPoints) skill point(s).",
                                stepID: "skills"))
        } else if skillSpent < budget.skillPoints {
            issues.append(.init(severity: .warning,
                                message: "\(budget.skillPoints - skillSpent) skill point(s) unspent.",
                                stepID: "skills"))
        }

        // Resources
        if character.totalGearCost > budget.resources {
            issues.append(.init(severity: .error,
                                message: "Spent \(character.totalGearCost - budget.resources)¥ over your resources.",
                                stepID: "resources"))
        }

        return issues
    }
}
