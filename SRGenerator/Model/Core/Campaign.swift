import Foundation

/// A campaign groups characters (PCs and NPCs) under a shared game.
///
/// A character references its campaign by `Character.campaignID`; the campaign
/// keeps a denormalized roster of member IDs so it can be browsed independently.
/// A campaign can mix editions in principle, but typically pins one.
struct Campaign: Identifiable, Codable, Hashable {
    static let currentSchemaVersion = 1

    var id: UUID = UUID()
    var schemaVersion: Int = Campaign.currentSchemaVersion

    var name: String = ""
    var gamemaster: String?
    var summary: String?
    var notes: String?

    /// The edition this campaign is run under (default for new characters).
    var editionID: EditionID = .shadowrun1e

    /// Character IDs belonging to this campaign (both PCs and NPCs).
    var memberIDs: [UUID] = []

    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

extension Campaign {
    mutating func add(_ character: Character) {
        if !memberIDs.contains(character.id) {
            memberIDs.append(character.id)
        }
    }

    mutating func remove(_ characterID: UUID) {
        memberIDs.removeAll { $0 == characterID }
    }

    func contains(_ characterID: UUID) -> Bool {
        memberIDs.contains(characterID)
    }
}
