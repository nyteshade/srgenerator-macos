import Foundation
import Observation

/// The app's in-memory, observable collection of characters and campaigns,
/// backed by JSON files in Application Support.
///
/// This is the single source of truth the UI binds to. Mutations write through
/// to disk immediately so nothing is lost, and the published arrays drive the
/// sidebar and lists. It is edition-agnostic: it stores `Character` documents and
/// lets each character's `Ruleset` interpret them.
@Observable
@MainActor
final class CharacterLibrary {
    private(set) var characters: [Character] = []
    private(set) var campaigns: [Campaign] = []

    /// Surfaced to the UI when a load/save fails.
    var lastError: String?

    private let characterStore: JSONFileStore<Character>
    private let campaignStore: JSONFileStore<Campaign>

    // MARK: Init

    /// - Parameter root: base directory; defaults to
    ///   `Application Support/SRGenerator`. Injectable for tests/previews.
    init(root: URL? = nil) {
        let base = root ?? CharacterLibrary.defaultRoot()
        characterStore = JSONFileStore(
            directory: base.appendingPathComponent("Characters", isDirectory: true),
            fileExtension: "srchar"
        )
        campaignStore = JSONFileStore(
            directory: base.appendingPathComponent("Campaigns", isDirectory: true),
            fileExtension: "srcamp"
        )
    }

    nonisolated static func defaultRoot() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("SRGenerator", isDirectory: true)
    }

    // MARK: Loading

    func load() {
        do {
            characters = try characterStore.loadAll()
                .sorted { $0.updatedAt > $1.updatedAt }
            campaigns = try campaignStore.loadAll()
                .sorted { $0.name < $1.name }
        } catch {
            lastError = "Failed to load library: \(error.localizedDescription)"
        }
    }

    // MARK: Characters

    /// Insert or replace a character, stamping `updatedAt`, and persist it.
    @discardableResult
    func upsert(_ character: Character) -> Character {
        var copy = character
        copy.updatedAt = Date()
        if let index = characters.firstIndex(where: { $0.id == copy.id }) {
            characters[index] = copy
        } else {
            characters.insert(copy, at: 0)
        }
        persist(copy)
        return copy
    }

    func deleteCharacter(_ id: UUID) {
        characters.removeAll { $0.id == id }
        // Detach from any campaign rosters.
        for index in campaigns.indices where campaigns[index].contains(id) {
            campaigns[index].remove(id)
            persist(campaigns[index])
        }
        do { try characterStore.delete(id) }
        catch { lastError = "Failed to delete character: \(error.localizedDescription)" }
    }

    func character(_ id: UUID?) -> Character? {
        guard let id else { return nil }
        return characters.first { $0.id == id }
    }

    func characters(in campaignID: UUID?) -> [Character] {
        guard let campaignID else { return [] }
        return characters.filter { $0.campaignID == campaignID }
    }

    /// Characters not assigned to any campaign.
    var unfiledCharacters: [Character] {
        characters.filter { $0.campaignID == nil }
    }

    // MARK: Campaigns

    @discardableResult
    func upsert(_ campaign: Campaign) -> Campaign {
        var copy = campaign
        copy.updatedAt = Date()
        if let index = campaigns.firstIndex(where: { $0.id == copy.id }) {
            campaigns[index] = copy
        } else {
            campaigns.append(copy)
        }
        campaigns.sort { $0.name < $1.name }
        persist(copy)
        return copy
    }

    func deleteCampaign(_ id: UUID, reassignMembersToUnfiled: Bool = true) {
        campaigns.removeAll { $0.id == id }
        if reassignMembersToUnfiled {
            for index in characters.indices where characters[index].campaignID == id {
                characters[index].campaignID = nil
                persist(characters[index])
            }
        }
        do { try campaignStore.delete(id) }
        catch { lastError = "Failed to delete campaign: \(error.localizedDescription)" }
    }

    func campaign(_ id: UUID?) -> Campaign? {
        guard let id else { return nil }
        return campaigns.first { $0.id == id }
    }

    /// Move a character into (or out of, when `campaignID` is nil) a campaign,
    /// keeping both the character and the campaign roster consistent.
    func assign(character characterID: UUID, toCampaign campaignID: UUID?) {
        guard let index = characters.firstIndex(where: { $0.id == characterID }) else { return }
        let previous = characters[index].campaignID
        characters[index].campaignID = campaignID
        persist(characters[index])

        if let previous, let prevIndex = campaigns.firstIndex(where: { $0.id == previous }) {
            campaigns[prevIndex].remove(characterID)
            persist(campaigns[prevIndex])
        }
        if let campaignID, let newIndex = campaigns.firstIndex(where: { $0.id == campaignID }) {
            campaigns[newIndex].add(characters[index])
            persist(campaigns[newIndex])
        }
    }

    // MARK: Export / import

    func exportCharacter(_ character: Character, to url: URL) {
        do { try characterStore.export(character, to: url) }
        catch { lastError = "Export failed: \(error.localizedDescription)" }
    }

    @discardableResult
    func importCharacter(from url: URL) -> Character? {
        do {
            var imported = try characterStore.importItem(from: url)
            // Avoid id collisions with an existing character.
            if characters.contains(where: { $0.id == imported.id }) {
                imported.id = UUID()
            }
            return upsert(imported)
        } catch {
            lastError = "Import failed: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: Private

    private func persist(_ character: Character) {
        do { try characterStore.save(character) }
        catch { lastError = "Failed to save character: \(error.localizedDescription)" }
    }

    private func persist(_ campaign: Campaign) {
        do { try campaignStore.save(campaign) }
        catch { lastError = "Failed to save campaign: \(error.localizedDescription)" }
    }
}
